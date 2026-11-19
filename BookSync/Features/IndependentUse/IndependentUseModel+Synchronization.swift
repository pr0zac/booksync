import BookSyncAlignment
import BookSyncStorage
import Foundation
import ReadiumNavigator
import ReadiumShared

struct UnavailableSwitch: Equatable {
    let target: IndependentUseMode
    let intent: UUID
    let generation: UUID
    let revision: UInt64
    let readerIntent: UUID
    let layout: UUID
    let position: RecoveryPosition?
    let nearby: RecoveryPassage?
    let hasSavedPosition: Bool
    let context: [String]
}

extension IndependentUseModel {
    func invalidateSwitch() {
        if switchingReader && session?.hasPendingUserMove == false { session?.cancelNavigation() }
        switchIntent = UUID()
        unavailableSwitch = nil
        pendingListen = false
        switchingReader = false
    }

    func readerInputBegan() {
        guard coordinator?.adopted == true else { return }
        if pendingListen || switchingReader { pause() }
        else { invalidateSwitch() }
        if coordinator?.progress.authority == .listening {
            coordinator?.handle(.browse)
            reconcileNarration()
        }
    }

    func persistProgress() {
        guard let coordinator, coordinator.adopted else { return }
        writer?.enqueue {
            // A newer transport update uses the last accepted reader metadata
            // while a recovery location is waiting to be written.
            if let baseline = recoveryReadBaseline?.session {
                $0.readerLocator = baseline.readerLocator
                $0.readerChapter = baseline.readerChapter
                $0.readerProgression = baseline.readerProgression
            }
            coordinator.write(to: &$0)
        }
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
            reconcileNarration()
        }
        guard let coordinator else { return }
        recoveryReadBaseline = nil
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
        while !readerMounted || refreshingReaderLayout || (joinMoves && hasPendingReaderMove) {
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
        guard adopted.progress.mappedSentence != nil else {
            if shouldApplyDetailsEntry, choice != mode { showUnavailableSwitch(to: mode, allowNearby: true) }
            return
        }
        if shouldApplyDetailsEntry { await applyDetailsEntry() }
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
                    if current(intent) { showUnavailableSwitch(to: .listening) }
                    return
                }
            }
            guard current(intent), var state = coordinator, let writer else { return }
            if state.progress.authority == .reading && (readerCaptureFailed || state.progress.snapshot.resumeTime == nil) {
                showUnavailableSwitch(to: .listening, allowNearby: !readerCaptureFailed)
                return
            }
            // Playback can resume in an unmapped audio gap. At the end, replay
            // uses a confirmed seek and never replaces a pending retry target.
            let replay = resumingAudio && state.progress.snapshot.pendingSeekTarget == nil &&
                confirmedTime.map { $0 >= duration - 0.05 } == true
            let effects = state.handle(replay ? .audioSeek(time: 0, resumePlaying: true) : .listen)
            coordinator = state
            guard !effects.contains(.unavailable) else { showUnavailableSwitch(to: .listening); return }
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
                showUnavailableSwitch(to: .reading)
                return
            }
            coordinator?.handle(.pause(actualTime: actual))
            persistProgress()
            guard await writer?.flush() == true, current(intent) else { return }
            guard let target = coordinator?.map.sentence(at: actual) else {
                showUnavailableSwitch(to: .reading, allowNearby: true)
                return
            }
            guard await waitForReader(intent, joinMoves: true), let revision = coordinator?.progress.revision else {
                if current(intent) { showUnavailableSwitch(to: .reading) }
                return
            }
            let opened = await openVerifiedReader(target, retaining: actual, intent: intent) {
                self.current(intent) && self.coordinator?.progress.revision == revision
            }
            if !opened && current(intent) { showUnavailableSwitch(to: .reading) }
        }
    }

    private func openVerifiedReader(_ anchor: String, retaining time: Double?, intent: UUID,
                                    recovery: UnavailableSwitch? = nil, whileCurrent: @escaping () -> Bool) async -> Bool {
        guard let navigator, let session, let href = session.sentences.first(where: { $0.id == anchor })?.href,
              whileCurrent() else { return false }
        let previousFullPlayer = fullPlayer
        let previousLocation = recovery == nil ? nil : navigator.currentLocation
        fullPlayer = false
        var opened = false
        func ownsRecoveryReader() -> Bool {
            guard let recovery else { return false }
            return closingTask == nil && !Task.isCancelled && readerIntent == recovery.readerIntent &&
                (switchIntent == intent || failedSwitchIntent == intent) &&
                coordinator?.generation == recovery.generation && coordinator?.progress.revision == recovery.revision
        }
        defer {
            if !opened && (current(intent) || ownsRecoveryReader()) { fullPlayer = previousFullPlayer }
        }
        var alignmentCurrent = true
        do {
            // Verify the exact source after the compact reader layout is in place.
            try await session.restoreReaderAnchor(anchor, in: navigator, origin: .programmatic, whileCurrent: whileCurrent)
            if whileCurrent() {
                let locator = await mappedReadLocator(navigator)
                if let recovery, whileCurrent() { alignmentCurrent = await isCurrentAlignment(recovery.generation) }
                if alignmentCurrent && whileCurrent() {
                    opened = await storeVerifiedRead(anchor, retaining: time, locator: locator, href: href,
                        recovering: recovery.map { _ in intent }, ownsReader: ownsRecoveryReader)
                    if opened { return true }
                }
            }
        } catch {
            // A native failure may still have moved the viewport before returning.
        }
        if let previousLocation {
            let deadline = ContinuousClock.now + .seconds(3)
            while refreshingReaderLayout && ownsRecoveryReader() && ContinuousClock.now < deadline {
                try? await Task.sleep(for: .milliseconds(35))
            }
            if !refreshingReaderLayout && ownsRecoveryReader() { _ = await navigator.go(to: previousLocation, options: .none) }
        }
        if !alignmentCurrent && whileCurrent() { showUnavailableSwitch(to: .reading, includeLastMatch: false) }
        return false
    }

    private func recoveryPosition(for target: IndependentUseMode, state: ProgressCoordinator) -> RecoveryPosition? {
        switch (target, state.progress.authority) {
        case (.reading, .listening):
            guard audioReady, !seeking, seekSucceeded, canSampleAudio,
                  let actual = player.position, state.progress.audioTime == actual else { return nil }
            return .audio(actual)
        case (.listening, .reading):
            guard !readerCaptureFailed, let anchor = readerAnchor, state.progress.readerSentence == anchor else { return nil }
            return .reading(anchor)
        default:
            return nil
        }
    }

    private func showUnavailableSwitch(to target: IndependentUseMode, allowNearby: Bool = false, includeLastMatch: Bool = true) {
        guard let state = coordinator, state.adopted, let session else { return }
        let position = recoveryPosition(for: target, state: state)
        let nearby = allowNearby && !refreshingReaderLayout && !seeking && seekSucceeded && canSampleAudio &&
            state.progress.snapshot.pendingSeekTarget == nil ? position.flatMap { state.nearbyPassage(at: $0, in: session.sentences) } : nil
        func chapter(for anchor: String?) -> String? {
            guard let anchor, let source = session.sentences.first(where: { $0.id == anchor }) else { return nil }
            return chapterTitle(for: source.href)
        }
        func matchLocation(_ anchor: String, at time: Double) -> String {
            let elapsed = formatAudioTime(time)
            return chapter(for: anchor).map { "in \($0) at \(elapsed)" } ?? "at \(elapsed)"
        }
        let snapshot = state.progress.snapshot
        let saved = writer?.session
        let savedChapter = saved?.readerChapter ?? chapter(for: snapshot.readerSentence)
        let hasSavedPosition: Bool
        var context: [String] = []
        switch target {
        case .reading:
            hasSavedPosition = (readerAnchor != nil && readerAnchor == saved?.sourceAnchor) ||
                (saved?.readerLocator != nil && (savedRawLocator != nil || rawContentsAnchor != nil))
            if case .audio(let actual) = position { context.append("Current listening position at \(formatAudioTime(actual)).") }
            if hasSavedPosition, let savedChapter { context.append("Saved reading position in \(savedChapter).") }
        case .listening:
            hasSavedPosition = saved?.audioTime != nil
            if case .reading = position, let savedChapter { context.append("Current reading position in \(savedChapter).") }
            if let time = saved?.audioTime { context.append("Saved listening position at \(formatAudioTime(time)).") }
        }
        if includeLastMatch, let trusted = snapshot.lastTrustedSentence, let time = state.map.time(for: trusted) {
            if target == .reading { context.append("Last matched reading passage \(matchLocation(trusted, at: time)).") }
            else { context.append("Last matched listening position at \(formatAudioTime(time)).") }
        }
        if let nearby { context.append("Nearby match \(matchLocation(nearby.sentence, at: nearby.time)).") }
        unavailableSwitch = UnavailableSwitch(target: target, intent: switchIntent, generation: state.generation, revision: state.progress.revision,
            readerIntent: readerIntent, layout: layoutRequest, position: position, nearby: nearby,
            hasSavedPosition: hasSavedPosition, context: context)
    }

    func dismissUnavailableSwitch(_ request: UnavailableSwitch) {
        if unavailableSwitch == request { unavailableSwitch = nil }
    }

    private func isCurrent(_ request: UnavailableSwitch, intent: UUID) -> Bool {
        current(intent) && readerIntent == request.readerIntent && layoutRequest == request.layout &&
            coordinator?.generation == request.generation && coordinator?.progress.revision == request.revision
    }

    @discardableResult func useMatchedPassage(_ request: UnavailableSwitch) -> Task<Void, Never>? {
        guard unavailableSwitch == request, isCurrent(request, intent: request.intent),
              let passage = request.nearby, let position = request.position else { return nil }
        invalidateSwitch()
        let intent = switchIntent
        switchingReader = request.target == .reading
        pendingListen = request.target == .listening
        return Task { [self] in
            defer {
                if current(intent) { switchingReader = false; pendingListen = false }
            }
            if request.target == .reading {
                guard await waitForReader(intent, joinMoves: true), await waitForNarrationSettlement() else {
                    if isCurrent(request, intent: intent) { showUnavailableSwitch(to: .reading) }
                    return
                }
            }
            guard await isCurrentAlignment(request.generation) else {
                if isCurrent(request, intent: intent) {
                    message = "The saved position or alignment changed. Reopen this book to try synchronization again."
                }
                return
            }
            guard isCurrent(request, intent: intent), let state = coordinator, let session,
                  recoveryPosition(for: request.target, state: state) == position,
                  state.nearbyPassage(at: position, in: session.sentences) == passage,
                  !seeking, seekSucceeded, canSampleAudio else { return }
            switch request.target {
            case .reading:
                let opened = await openVerifiedReader(passage.sentence, retaining: nil, intent: intent, recovery: request) {
                    guard self.isCurrent(request, intent: intent), let state = self.coordinator else { return false }
                    return self.recoveryPosition(for: .reading, state: state) == position
                }
                if !opened && unavailableSwitch == nil && isCurrent(request, intent: intent) { showUnavailableSwitch(to: .reading) }
            case .listening:
                guard let actual = confirmedTime else { return }
                var seekingState = state
                seekingState.adoptListening(actual)
                guard case let .seek(target, revision) = seekingState.handle(.audioSeek(time: passage.time, resumePlaying: true)).first else { return }
                coordinator = seekingState
                // Revalidation above joins existing writes. Arm and dispatch this seek together,
                // then use native confirmation and the ordered writer before playback.
                persistProgress()
                guard current(intent) else { return }
                fullPlayer = true
                stopTransport()
                _ = await beginNativeSeek(to: target, revision: revision).value
            }
        }
    }

    func requestAudioSeek(to target: Double) -> Task<Bool, Never>? {
        guard coordinator?.adopted == true, !writingFailed else { return nil }
        let resume = playing || pendingListen || startingPlayback
        invalidateSwitch()
        if coordinator?.progress.authority == .reading {
            // The user selected an explicit original-media position in the transport.
            guard let actual = confirmedTime else { return nil }
            coordinator?.adoptListening(actual)
        }
        let effects = coordinator?.handle(.audioSeek(time: target, resumePlaying: resume)) ?? []
        guard case let .seek(time, revision) = effects.first else { return nil }
        // The player stays paused until the native seek and its ordered save
        // complete. An existing audio-session lease spans the short seek.
        player.pause()
        supersedeReaderWorkForAudioSeek()
        pendingListen = resume
        persistProgress()
        return beginNativeSeek(to: time, revision: revision)
    }

    func useIndependentPosition(_ request: UnavailableSwitch) {
        guard unavailableSwitch == request, isCurrent(request, intent: request.intent) else { return }
        let target = request.target
        invalidateSwitch()
        stopTransport()
        session?.cancelNavigation()
        let intent = switchIntent
        coordinator = nil
        reconcileNarration()
        independentMode = target
        writer?.opened(target)
        fullPlayer = target == .listening
        guard target == .reading, let session, let navigator else { return }
        let user = readerIntent
        Task {
            @MainActor func stillCurrent() -> Bool { current(intent) && readerIntent == user }
            guard stillCurrent() else { return }
            do {
                if request.hasSavedPosition, let readerAnchor, readerAnchor == writer?.session.sourceAnchor {
                    try await session.restoreReaderAnchor(readerAnchor, in: navigator, origin: .restoration, whileCurrent: stillCurrent)
                } else if request.hasSavedPosition, let rawContentsAnchor {
                    try await session.openChapter(rawContentsAnchor, in: navigator)
                } else if request.hasSavedPosition, let savedRawLocator, savedRawLocator.locations.fragments.isEmpty {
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
