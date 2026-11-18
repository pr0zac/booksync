import BookSyncAlignment
import BookSyncStorage
import Foundation
import ReadiumNavigator

extension IndependentUseModel {
    func invalidateSwitch() {
        if switchingReader && session?.hasPendingUserMove == false { session?.cancelNavigation() }
        switchIntent = UUID()
        pendingListen = false
        switchingReader = false
    }

    func readerInputBegan() {
        guard coordinator?.adopted == true else { return }
        if pendingListen || switchingReader { pause() }
        else { invalidateSwitch() }
        if coordinator?.progress.authority == .listening { coordinator?.handle(.browse) }
    }

    func persistProgress() {
        guard let coordinator, coordinator.adopted else { return }
        writer?.enqueue { coordinator.write(to: &$0) }
    }

    func storeReaderPosition(_ data: Data, chapter: String?, progression: Double?, anchor: String?) {
        guard coordinator?.adopted == true else {
            if coordinator == nil { writer?.readingPosition(data, chapter: chapter, progression: progression, sourceAnchor: anchor) }
            return
        }
        if let anchor {
            if coordinator?.progress.authority == .listening {
                stopTransport()
                if let actual = confirmedTime { coordinator?.handle(.audioPosition(actual)) }
            }
            let effects = coordinator?.handle(.readerSelection(anchor)) ?? []
            if effects.contains(.pause) { stopTransport() }
        }
        guard let coordinator else { return }
        writer?.enqueue {
            $0.readerLocator = data
            $0.readerChapter = chapter
            $0.readerProgression = progression
            coordinator.write(to: &$0)
        }
    }

    private func current(_ intent: UUID) -> Bool {
        switchIntent == intent && closingTask == nil && !writingFailed && !Task.isCancelled
    }

    private func waitForReader(_ intent: UUID, joinMoves: Bool) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(5)
        while !readerMounted || (joinMoves && (queuedPage != nil || session?.hasPendingUserMove == true ||
                                                readerSavePending || explicitReaderCommand != nil)) {
            guard current(intent), ContinuousClock.now < deadline else { return false }
            try? await Task.sleep(for: .milliseconds(35))
        }
        return current(intent)
    }

    func enterFromDetails() async {
        guard !entered, !loading, coordinator?.adopted == true, closingTask == nil else { return }
        entered = true
        writer?.enqueue { $0.lastUsedAt = Date() }
        guard current(detailsEntryIntent) else { return }
        await applyDetailsEntry()
    }

    private func applyDetailsEntry() async {
        if mode == .listening {
            await requestListen(expand: true).value
        } else if coordinator?.progress.authority == .listening {
            await requestRead().value
        }
    }

    func adopt(_ choice: IndependentUseMode) async {
        guard !loading, let writer, coordinator?.adopted == false, closingTask == nil, !writingFailed else { return }
        let shouldApplyDetailsEntry = !entered && current(detailsEntryIntent)
        invalidateSwitch()
        let intent = switchIntent
        guard await waitForReader(intent, joinMoves: true), let candidate = coordinator else { return }
        guard !candidate.adopted else { return }
        if candidate.clearBeforeAdoption {
            // A malformed same-generation snapshot may have a higher revision. Explicitly clear it before adoption.
            writer.opened(choice)
            guard await writer.flush(), current(intent) else { return }
        }
        switch choice {
        case .reading:
            coordinator?.adoptReading(readerCaptureFailed ? nil : readerAnchor)
        case .listening:
            guard let actual = confirmedTime else { message = "The listening position is unavailable."; return }
            coordinator?.adoptListening(actual)
        }
        fullPlayer = choice == .listening
        entered = true
        guard let adopted = coordinator else { return }
        writer.enqueue {
            adopted.write(to: &$0)
            $0.lastUsedAt = Date()
        }
        guard await writer.flush(), current(intent) else { return }
        if adopted.progress.mappedSentence == nil {
            unavailableSwitch = choice == .reading ? .listening : .reading
        } else if shouldApplyDetailsEntry { await applyDetailsEntry() }
    }

    @discardableResult func requestListen(expand: Bool) -> Task<Void, Never> {
        guard coordinator?.adopted == true, closingTask == nil, audioReady, !writingFailed else { return Task {} }
        invalidateSwitch()
        let intent = switchIntent
        pendingListen = true
        return Task { [self] in
            defer { if intent == switchIntent { pendingListen = false } }
            let resumingAudio = coordinator?.progress.authority == .listening
            if !resumingAudio {
                guard await waitForReader(intent, joinMoves: true) else {
                    if current(intent) { unavailableSwitch = .listening }
                    return
                }
            }
            guard current(intent), var state = coordinator, let writer else { return }
            if state.progress.authority == .reading && (readerCaptureFailed || state.progress.snapshot.resumeTime == nil) {
                unavailableSwitch = .listening
                return
            }
            // Playback can resume in an unmapped audio gap. At the end, replay
            // uses a confirmed seek and never replaces a pending retry target.
            let replay = resumingAudio && state.progress.snapshot.pendingSeekTarget == nil &&
                confirmedTime.map { $0 >= duration - 0.05 } == true
            let effects = state.handle(replay ? .audioSeek(time: 0, resumePlaying: true) : .listen)
            coordinator = state
            guard !effects.contains(.unavailable) else { unavailableSwitch = .listening; return }
            persistProgress()
            guard await writer.flush(), current(intent) else { return }
            if expand { fullPlayer = true }
            for effect in effects {
                switch effect {
                case let .seek(time, revision):
                    stopTransport()
                    _ = await beginNativeSeek(to: time, revision: revision).value
                case .play: startTransport()
                default: break
                }
            }
        }
    }

    @discardableResult func requestRead() -> Task<Void, Never> {
        guard coordinator?.adopted == true, closingTask == nil, !writingFailed else { return Task {} }
        invalidateSwitch()
        let intent = switchIntent
        stopTransport()
        switchingReader = true
        return Task { [self] in
            defer { if intent == switchIntent { switchingReader = false } }
            let deadline = ContinuousClock.now + .seconds(3)
            while seeking && ContinuousClock.now < deadline && current(intent) {
                try? await Task.sleep(for: .milliseconds(30))
            }
            guard current(intent) else { return }
            if coordinator?.progress.authority == .reading { fullPlayer = false; return }
            guard !seeking, seekSucceeded, canSampleAudio, let actual = player.position else {
                // Disarm an outstanding completion while keeping the last confirmed time.
                if let actual = confirmedTime { coordinator?.handle(.pause(actualTime: actual)); persistProgress() }
                unavailableSwitch = .reading
                return
            }
            coordinator?.handle(.pause(actualTime: actual))
            persistProgress()
            guard await writer?.flush() == true, current(intent) else { return }
            guard let target = coordinator?.map.sentence(at: actual),
                  await waitForReader(intent, joinMoves: true), let navigator, let session else {
                if current(intent) { unavailableSwitch = .reading }
                return
            }
            guard let revision = coordinator?.progress.revision,
                  let href = session.sentences.first(where: { $0.id == target })?.href else { return }
            // Let the mounted reader use its final compact-transport layout before verifying the source.
            fullPlayer = false
            do {
                try await session.restoreReaderAnchor(target, in: navigator, origin: .programmatic, whileCurrent: {
                    self.current(intent) && self.coordinator?.progress.revision == revision
                })
                guard current(intent), coordinator?.progress.revision == revision else { return }
                let locator = await mappedReadLocator(navigator)
                guard current(intent), coordinator?.progress.revision == revision else { return }
                storeMappedRead(target, at: actual, locator: locator, href: href)
                guard await writer?.flush() == true, current(intent) else { return }
                fullPlayer = false
            } catch {
                if current(intent) { unavailableSwitch = .reading }
            }
        }
    }

    func requestAudioSeek(to target: Double) -> Task<Bool, Never>? {
        guard coordinator?.adopted == true, !writingFailed else { return nil }
        let resume = playing || pendingListen || startingPlayback
        invalidateSwitch()
        stopTransport()
        if coordinator?.progress.authority == .reading {
            // The user selected an explicit original-media position in the transport.
            guard let actual = confirmedTime else { return nil }
            coordinator?.adoptListening(actual)
        }
        let effects = coordinator?.handle(.audioSeek(time: target, resumePlaying: resume)) ?? []
        guard case let .seek(time, revision) = effects.first else { return nil }
        supersedeReaderWorkForAudioSeek()
        pendingListen = resume
        persistProgress()
        return beginNativeSeek(to: time, revision: revision)
    }

    func useIndependentPosition(_ target: IndependentUseMode) {
        guard unavailableSwitch == target, !writingFailed else { return }
        invalidateSwitch()
        stopTransport()
        session?.cancelNavigation()
        let intent = switchIntent
        coordinator = nil
        unavailableSwitch = nil
        independentMode = target
        writer?.opened(target)
        fullPlayer = target == .listening
        guard target == .reading, let session, let navigator else { return }
        let user = readerIntent
        Task {
            @MainActor func stillCurrent() -> Bool { current(intent) && readerIntent == user }
            guard stillCurrent() else { return }
            do {
                if let readerAnchor {
                    try await session.restoreReaderAnchor(readerAnchor, in: navigator, origin: .restoration, whileCurrent: stillCurrent)
                } else if let rawContentsAnchor {
                    try await session.openChapter(rawContentsAnchor, in: navigator)
                } else if let savedRawLocator, savedRawLocator.locations.fragments.isEmpty {
                    guard await navigator.go(to: savedRawLocator, options: .none) else { throw PublicationSessionError.unknownSentence }
                } else if let opening = session.publication.readingOrder.first {
                    try await session.openChapter(opening, in: navigator)
                }
            } catch {
                if stillCurrent() { message = "Unable to restore the saved reading position." }
            }
        }
    }
}
