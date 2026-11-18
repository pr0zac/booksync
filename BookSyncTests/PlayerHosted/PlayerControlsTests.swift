import AVFoundation
import BookSyncAlignment
import BookSyncAudio
import BookSyncStorage
import Foundation
import MediaPlayer
import Testing
@testable import BookSync

private final class PlayerFixtureToken {}
@MainActor private final class SeekGate {
    var waiting: [CheckedContinuation<Void, Never>] = []
    func hold() async { await withCheckedContinuation { waiting.append($0) } }
    func waitForCount(_ count: Int) async throws {
        for _ in 0..<150 where waiting.count < count { try await Task.sleep(for: .milliseconds(10)) }
        try #require(waiting.count == count)
    }
}

@Suite(.serialized) @MainActor struct PlayerControlsTests {
    private func withPlayer(_ body: (LibraryRepository, LibraryRecord, IndependentUseModel, SeekGate) async throws -> Void,
                            hold: Bool = false, session: ForegroundAudioSession = .shared) async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let name = "BookSync.T10." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { try? FileManager.default.removeItem(at: root); defaults.removePersistentDomain(forName: name) }
        let repository = try LibraryRepository(root: root)
        let stage = try await repository.beginImport()
        let bundle = Bundle(for: PlayerFixtureToken.self)
        try FileManager.default.copyItem(at: #require(bundle.url(forResource: "SourceMapping3", withExtension: "epub")), to: stage.bookURL)
        try FileManager.default.copyItem(at: #require(bundle.url(forResource: "PlayerTimeline", withExtension: "mp3")), to: stage.audioURL)
        let record = try await repository.commitImport(stage.id, title: "Timeline", author: nil, format: .mp3, duration: 60,
            session: SessionSnapshot(mode: "reading", readerLocator: Data("locator".utf8), audioTime: 20),
            job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let gate = SeekGate()
        let model = IndependentUseModel(id: record.id, mode: .listening, repository: repository,
            playerPreferences: PlayerPreferencesStore(defaults: defaults), audioSession: session)
        if hold { model.beforeSeekDelivery = { await gate.hold() } }
        await model.open()
        try #require(model.audioReady)
        do { try await body(repository, record, model, gate) }
        catch { await model.close(); await session.waitForTransitions(); throw error }
        await model.close(); await session.waitForTransitions()
    }

    @Test(arguments: [false, true]) func delayedSessionAcquisitionCannotPlayAfterPauseOrClose(close: Bool) async throws {
        let nativeGate = SeekGate()
        var transitions: [Bool] = []
        let session = ForegroundAudioSession { active in
            transitions.append(active)
            // Delay visibility of an actual system transition result.
            let result = try await ForegroundAudioSession.apply(active: active)
            if active { await nativeGate.hold() }
            return result
        }
        try await withPlayer({ _, _, model, _ in
            model.togglePlayback()
            try await nativeGate.waitForCount(1)
            #expect(model.startingPlayback && !model.playing)
            if close { #expect(await model.beginClose().value) } else { model.pause() }
            nativeGate.waiting.removeLast().resume()
            for _ in 0..<100 where transitions.count < 2 { try await Task.sleep(for: .milliseconds(20)) }
            #expect(transitions == [true, false])
            #expect(!model.playing && !model.startingPlayback)
            #expect(abs(model.time - 20) < 0.1)
        }, session: session)
    }

    @Test func newerOwnerWaitsForInFlightRelease() async throws {
        let gate = SeekGate()
        var transitions: [Bool] = []
        let session = ForegroundAudioSession { active in
            transitions.append(active)
            if !active && transitions.count == 2 { await gate.hold() }
            return try await ForegroundAudioSession.apply(active: active)
        }
        try await withPlayer({ _, _, old, _ in
            old.togglePlayback()
            for _ in 0..<150 where !old.playing { try await Task.sleep(for: .milliseconds(10)) }
            try #require(old.playing)
            _ = old.beginClose()
            try await gate.waitForCount(1)
            try await withPlayer({ _, _, new, _ in
                new.togglePlayback()
                #expect(new.startingPlayback && !new.playing)
                await Task.yield()
                #expect(transitions == [true, false])
                gate.waiting.removeLast().resume()
                for _ in 0..<150 where !new.playing { try await Task.sleep(for: .milliseconds(10)) }
                try #require(new.playing)
                old.pause()
                #expect(new.playing && transitions == [true, false, true])
            }, session: session)
            #expect(transitions == [true, false, true, false])
        }, session: session)
    }

    @Test func failedReleaseIsReportedAndNextAcquireReassertsNativeState() async throws {
        var transitions: [Bool] = []
        let session = ForegroundAudioSession { active in
            transitions.append(active)
            return transitions.count != 2
        }
        try await withPlayer({ _, _, model, _ in
            model.togglePlayback()
            for _ in 0..<100 where !model.playing { try await Task.sleep(for: .milliseconds(10)) }
            model.pause()
            for _ in 0..<100 where model.message == nil { try await Task.sleep(for: .milliseconds(10)) }
            #expect(model.message?.contains("released") == true && !model.playing)
            model.togglePlayback()
            for _ in 0..<100 where !model.playing { try await Task.sleep(for: .milliseconds(10)) }
            #expect(transitions == [true, false, true] && model.playing && model.message == nil)
        }, session: session)
    }

    @Test(arguments: [false, true]) func rejectedSessionTransitionOffersRecovery(throwsError: Bool) async throws {
        enum Rejection: Error { case native }
        let session = ForegroundAudioSession { active in
            if active && throwsError { throw Rejection.native }
            return !active
        }
        try await withPlayer({ _, _, model, _ in
            model.togglePlayback()
            for _ in 0..<100 where model.startingPlayback { try await Task.sleep(for: .milliseconds(10)) }
            #expect(!model.playing && model.message != nil && abs(model.time - 20) < 0.1)
        }, session: session)
    }

    @Test func remoteCommandsPublishConfirmedTimeAndRespectHandoff() async throws {
        let controls = NowPlayingController.shared
        let info = MPNowPlayingInfoCenter.default()
        try await withPlayer { _, _, old, gate in
            old.togglePlayback()
            try await waitForPlayback(old)
            let previousOwner = try #require(controls.owner)
            #expect(info.nowPlayingInfo?[MPMediaItemPropertyTitle] as? String == "Timeline")
            #expect(info.nowPlayingInfo?[MPMediaItemPropertyPlaybackDuration] as? Double == 60)
            #expect(controls.perform(.pause, for: previousOwner))
            #expect(!old.playing)
            #expect(info.nowPlayingInfo?[MPNowPlayingInfoPropertyPlaybackRate] as? Double == 0)
            try #require(abs((info.nowPlayingInfo?[MPNowPlayingInfoPropertyElapsedPlaybackTime] as? Double ?? -1) - old.time) < 0.1)

            old.beforeSeekDelivery = { await gate.hold() }
            #expect(controls.perform(.seek(42), for: previousOwner))
            try await gate.waitForCount(1)
            #expect(!controls.perform(.play, for: previousOwner))
            #expect(!controls.perform(.toggle, for: previousOwner))
            #expect((info.nowPlayingInfo?[MPNowPlayingInfoPropertyElapsedPlaybackTime] as? Double ?? 100) < 25)
            gate.waiting.removeLast().resume()
            for _ in 0..<100 where old.seeking { try await Task.sleep(for: .milliseconds(10)) }
            #expect(abs((info.nowPlayingInfo?[MPNowPlayingInfoPropertyElapsedPlaybackTime] as? Double ?? -1) - 42) < 0.1)
            #expect(controls.perform(.skip(-15), for: previousOwner))
            try await gate.waitForCount(1)
            gate.waiting.removeLast().resume()
            for _ in 0..<100 where old.seeking { try await Task.sleep(for: .milliseconds(10)) }
            #expect(abs(old.time - 27) < 0.1)

            try await withPlayer { _, _, new, _ in
                new.togglePlayback()
                try await waitForPlayback(new)
                let currentOwner = try #require(controls.owner)
                #expect(currentOwner != previousOwner)
                #expect(!controls.perform(.play, for: previousOwner))
                await old.close()
                #expect(controls.owner == currentOwner && new.playing && !old.playing)
            }
            #expect(controls.owner == nil && info.nowPlayingInfo == nil)
        }
    }

    @Test func routeRemovalInvalidatesAlreadyAdmittedRemotePlay() async throws {
        try await withPlayer { _, _, model, _ in
            model.togglePlayback()
            try await waitForPlayback(model)
            model.pause()
            let controls = NowPlayingController.shared
            let owner = try #require(controls.owner)
            let queued = try #require(await Task.detached { controls.admit(.play, for: owner) }.value)
            let session = AVAudioSession.sharedInstance()
            NotificationCenter.default.post(name: AVAudioSession.routeChangeNotification, object: session,
                userInfo: [AVAudioSessionRouteChangeReasonKey: AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue])
            let accepted = queued()
            #expect(!accepted)
            #expect(!model.startingPlayback && !model.playing)
            #expect(controls.perform(.play, for: owner))
            try await waitForPlayback(model)
        }
    }

    @Test func routeRemovalInvalidatesToggleAdmittedDuringNativePause() async throws {
        try await withPlayer { _, _, model, _ in
            model.togglePlayback()
            try await waitForPlayback(model)
            let controls = NowPlayingController.shared
            let owner = try #require(controls.owner)
            let previousCallback = model.player.onChange
            var admittedDuringPause: (@MainActor @Sendable () -> Bool)?
            model.player.onChange = {
                previousCallback?()
                if !model.player.playing { admittedDuringPause = controls.admit(.toggle, for: owner) }
            }
            let session = AVAudioSession.sharedInstance()
            NotificationCenter.default.post(name: AVAudioSession.routeChangeNotification, object: session,
                userInfo: [AVAudioSessionRouteChangeReasonKey: AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue])
            model.player.onChange = previousCallback
            let queued = try #require(admittedDuringPause)
            let accepted = queued()
            #expect(!accepted)
            #expect(!model.playing && !model.startingPlayback)
            #expect(controls.perform(.play, for: owner))
            try await waitForPlayback(model)
        }
    }

    @Test func routeRemovalWhileStartingDisarmsPlayAndRequiresExplicitRestart() async throws {
        let gate = SeekGate()
        let session = ForegroundAudioSession { active in
            let result = try await ForegroundAudioSession.apply(active: active)
            if active { await gate.hold() }
            return result
        }
        try await withPlayer({ repository, record, model, _ in
            model.togglePlayback()
            try await gate.waitForCount(1)
            let center = NotificationCenter.default
            let object = AVAudioSession.sharedInstance()
            func postRoute(_ reason: AVAudioSession.RouteChangeReason) {
                center.post(name: AVAudioSession.routeChangeNotification, object: object,
                            userInfo: [AVAudioSessionRouteChangeReasonKey: reason.rawValue])
            }
            postRoute(.oldDeviceUnavailable)
            postRoute(.newDeviceAvailable)
            gate.waiting.removeLast().resume()
            await session.waitForTransitions()
            #expect(!model.playing && !model.startingPlayback)
            #expect(abs((try await repository.load(record.id).session.audioTime ?? -1) - 20) < 0.1)
            model.togglePlayback()
            try await gate.waitForCount(1)
            gate.waiting.removeLast().resume()
            try await waitForPlayback(model)
        }, session: session)
    }

    private func waitForPlayback(_ model: IndependentUseModel) async throws {
        for _ in 0..<150 where !model.playing { try await Task.sleep(for: .milliseconds(10)) }
        try #require(model.playing)
    }

    @Test func legacyBackgroundFallbackActivatesAndDeactivatesRealSession() async throws {
        #expect(try await ForegroundAudioSession.apply(active: true, forceLegacy: true))
        #expect(try await ForegroundAudioSession.apply(active: false, forceLegacy: true))
    }

    @Test(arguments: ["playing", "seeking", "closing", "reopened"])
    func deletionStopsPlayerAndRejectsLateSeek(state: String) async throws {
        try await withPlayer({ repository, record, model, gate in
            defer {
                for continuation in gate.waiting { continuation.resume() }
                gate.waiting.removeAll()
            }
            model.togglePlayback()
            try await waitForPlayback(model)
            var seek = state == "playing" ? nil : model.seekAudio(to: 43)
            if state != "playing" {
                try #require(seek != nil)
                try await gate.waitForCount(1)
            }
            if state == "closing" || state == "reopened" { model.beginClose() }
            if state == "reopened" {
                let (entered, signal) = AsyncStream<Void>.makeStream()
                let reopening = Task {
                    signal.yield(())
                    signal.finish()
                    await model.open()
                }
                for await _ in entered { break }
                // The same model has begun reopening and is waiting for its
                // previous close to seal the held seek and drain accepted writes.
                gate.waiting.removeLast().resume()
                _ = await seek?.value
                seek = nil
                await reopening.value
                try #require(model.audioReady)
                model.togglePlayback()
                try await waitForPlayback(model)
            }

            try await PreparationModel(repository: repository).delete(record.id)

            #expect(!model.playing && !model.seeking && !model.audioReady)
            #expect(model.player.position == nil)
            #expect(model.seekAudio(to: 35) == nil)
            if let seek {
                gate.waiting.removeLast().resume()
                #expect(await seek.value == false)
            }
            #expect(try await repository.list().books.isEmpty)
        }, hold: true)
    }

    @Test func terminalFailureSurvivesPendingSeekDelivery() async throws {
        try await withPlayer({ repository, record, model, gate in
            let index = try BookAnchorIndex(sentences: [AlignmentSentence(id: "s", chapter: "c", words: ["tone"])])
            let provenance = try AlignmentProvenance(bookSHA256: record.book.sha256, audioSHA256: record.audio.sha256,
                sourceIndexSignature: "generated", transcriptionSignature: "generated",
                transcriptIdentity: String(repeating: "a", count: 64), audioDuration: record.duration)
            let map = try AlignmentMap(provenance: provenance, index: index, sentences: [], spans: [])
            let prepared = try await repository.publishMap(map.encoded(), id: record.id, expected: provenance, index: index,
                terminalJob: JobSnapshot(status: "readyWithGaps", stage: "validating"))
            try #require(prepared.map != nil)
            let seek = try #require(model.seekAudio(to: 43))
            try await gate.waitForCount(1)
            // Deliver the model callback that the package's real-item
            // notification test independently exercises during restoration.
            model.playbackFailed()
            let recovery = model.message
            gate.waiting.removeLast().resume()
            #expect(await seek.value == false)
            #expect(!model.audioReady && !model.playing && !model.seeking)
            #expect(recovery?.contains("Reopen") == true && model.message == recovery)
            #expect(await model.beginClose().value == false)
            let saved = try await repository.load(record.id)
            #expect(abs((saved.session.audioTime ?? 0) - 20) < 0.1)
            #expect(saved.session.readerLocator == record.session.readerLocator && saved.job == prepared.job && saved.map == prepared.map)
        }, hold: true)
    }

    @Test func preferenceRecreationAndInvalidValues() throws {
        let name = "BookSync.T10." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = PlayerPreferencesStore(defaults: defaults)
        #expect(store.loadRate() == 1)
        for rate in [0.75, 1, 1.25, 1.5, 2] {
            store.save(rate: rate)
            #expect(PlayerPreferencesStore(defaults: defaults).loadRate() == rate)
        }
        defaults.set("1.5", forKey: "BookSync.PlaybackRate")
        #expect(store.loadRate() == 1)
        defaults.set(7, forKey: "BookSync.PlaybackRate")
        #expect(store.loadRate() == 1)
    }

    @Test func skipsAndSlowPlaybackSaveOriginalTime() async throws {
        try await withPlayer { repository, record, model, _ in
            #expect(await model.skipAudio(15)?.value == true)
            #expect(abs(model.time - 35) < 0.1)
            #expect(await model.skipAudio(-15)?.value == true)
            #expect(abs(model.time - 20) < 0.1)
            model.setPlaybackRate(0.75)
            try #require(model.playbackRate == 0.75 && !model.playing)
            let deadline = ContinuousClock.now + .seconds(5)
            model.togglePlayback()
            var saved = try await repository.load(record.id)
            while (saved.session.audioTime ?? 0) < 20.25 && ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(40))
                saved = try await repository.load(record.id)
            }
            #expect(ContinuousClock.now < deadline)
            #expect((20.25..<24).contains(saved.session.audioTime ?? 0))
            model.pause()
            #expect(!model.playing)
            await model.close()
            saved = try await repository.load(record.id)
            #expect(abs((saved.session.audioTime ?? 0) - model.time) < 0.1)
            #expect(saved.session.readerLocator == record.session.readerLocator)
            #expect(saved.job == record.job)
            let next = IndependentUseModel(id: record.id, mode: .listening, repository: repository)
            await next.open()
            #expect(abs(next.time - model.time) < 0.1 && !next.playing)
            await next.close()
        }
    }

    @Test func newerSeekWinsAndPauseSurvivesLateDelivery() async throws {
        try await withPlayer({ repository, record, model, gate in
            model.togglePlayback()
            let a = try #require(model.seekAudio(to: 42))
            try await gate.waitForCount(1)
            let b = try #require(model.seekAudio(to: 12))
            try await gate.waitForCount(2)
            model.pause()
            #expect(model.time < 25 && !model.playing)
            gate.waiting.removeLast().resume()
            #expect(await b.value)
            gate.waiting.removeLast().resume()
            #expect(await a.value == false)
            #expect(!model.playing && abs(model.time - 12) < 0.2)
            #expect(abs((try await repository.load(record.id).session.audioTime ?? 0) - 12) < 0.2)
        }, hold: true)
    }

    @Test func skipReplacingEndRewindHonorsExplicitPlay() async throws {
        try await withPlayer { _, _, model, gate in
            #expect(await model.seekAudio(to: 60)?.value == true)
            model.beforeSeekDelivery = { await gate.hold() }
            model.togglePlayback()
            try await gate.waitForCount(1)
            let skip = try #require(model.skipAudio(15))
            try await gate.waitForCount(2)
            gate.waiting.removeLast().resume()
            #expect(await skip.value)
            gate.waiting.removeLast().resume()
            try await Task.sleep(for: .milliseconds(500))
            #expect(model.playing && model.time > 15)
            model.pause()
        }
    }

    @Test func cancelledDeliveryKeepsLastConfirmedTimeUntilRecovery() async throws {
        try await withPlayer({ repository, record, model, gate in
            let pending = try #require(model.seekAudio(to: 47))
            try await gate.waitForCount(1)
            pending.cancel()
            gate.waiting.removeLast().resume()
            #expect(await pending.value == false)
            model.pause()
            try await Task.sleep(for: .milliseconds(350))
            #expect(abs(model.time - 20) < 0.1)
            #expect(abs((try await repository.load(record.id).session.audioTime ?? 0) - 20) < 0.1)
            #expect(model.message != nil)
            model.beforeSeekDelivery = nil
            #expect(await model.skipAudio(15)?.value == true)
            #expect(abs(model.time - 35) < 0.1 && model.message == nil)
        }, hold: true)
    }

    @Test func delayedAcceptedWriteAndPreviousHandoffRespectCloseDeadline() async throws {
        try await withPlayer { repository, record, model, gate in
            model.beforeNextSessionWrite { await gate.hold() }
            let seek = try #require(model.seekAudio(to: 38))
            try await gate.waitForCount(1)
            try #require(!model.seeking && abs(model.time - 38) < 0.1)
            let start = ContinuousClock.now
            let first = model.beginClose()
            let middle = IndependentUseModel(id: record.id, mode: .listening, repository: repository)
            let second = middle.beginClose()
            let next = IndependentUseModel(id: record.id, mode: .listening, repository: repository)
            let opening = Task { await next.open() }
            // A failing baseline still terminates, leaving the repo available.
            let safety = Task {
                try? await Task.sleep(for: .milliseconds(4500))
                if !Task.isCancelled { gate.waiting.popLast()?.resume() }
            }
            #expect(await first.value == false)
            #expect(await second.value == false)
            #expect(start.duration(to: .now) < .milliseconds(3700))
            #expect(next.loading)
            safety.cancel()
            gate.waiting.popLast()?.resume()
            #expect(await seek.value)
            await opening.value
            #expect(next.message != nil && abs(next.time - 38) < 0.1)
            #expect(await next.seekAudio(to: 9)?.value == true)
            await next.close()
            #expect(abs((try await repository.load(record.id).session.audioTime ?? 0) - 9) < 0.1)
        }
    }

    @Test(arguments: [false, true]) func closeJoinsOrTimesOutStalledSeek(timeout: Bool) async throws {
        try await withPlayer({ repository, record, model, gate in
            let pending = try #require(model.seekAudio(to: 45))
            try await gate.waitForCount(1)
            let start = ContinuousClock.now
            let close = model.beginClose()
            if !timeout { gate.waiting.removeLast().resume() }
            let next = IndependentUseModel(id: record.id, mode: .listening, repository: repository)
            await next.open()
            #expect(await close.value == !timeout)
            if timeout {
                #expect(start.duration(to: .now) < .seconds(4))
                gate.waiting.removeLast().resume()
                #expect(next.message != nil)
            }
            #expect(await pending.value == !timeout)
            #expect(abs(next.time - (timeout ? 20 : 45)) < 0.1 && !next.playing)
            await next.close()
        }, hold: true)
    }
}
