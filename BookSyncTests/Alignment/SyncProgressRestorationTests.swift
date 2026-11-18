import Foundation
import Testing
import BookSyncAlignment

struct SyncProgressRestorationTests {
    private func reopen(_ progress: SyncProgress, map: AlignmentMap) throws -> SyncProgress {
        let encoded = try JSONEncoder().encode(progress.snapshot)
        let restored = try JSONDecoder().decode(SyncProgressSnapshot.self, from: encoded)
        return try SyncProgress(map: map, restoring: restored)
    }

    @Test func readingRoundtripUsesExactPauseUntilUserMoves() throws {
        let map = try syncProgressFixtureMap()
        var original = SyncProgress(map: map)
        _ = original.handle(.readerSelection("s2"))
        _ = original.handle(.listen)
        _ = original.handle(.seekCompleted(revision: original.revision, success: true, actualTime: 12))
        _ = original.handle(.read(pausedTime: 12.75))

        var stationary = try reopen(original, map: map)
        #expect(stationary.snapshot == original.snapshot)
        #expect(stationary.handle(.readerMovedProgrammatically).isEmpty)
        #expect(stationary.handle(.layoutChanged).isEmpty)
        #expect(stationary.snapshot == original.snapshot)
        #expect(stationary.handle(.listen) == [.seek(time: 12.75, revision: stationary.revision)])

        var moved = try reopen(original, map: map)
        #expect(moved.handle(.readerSelection("s1")).isEmpty)
        #expect(moved.handle(.listen) == [.seek(time: 2, revision: moved.revision)])
    }

    @Test func reopenedPendingSeekRequiresExplicitRetryAndCurrentCompletion() throws {
        let map = try syncProgressFixtureMap()
        var original = SyncProgress(map: map)
        _ = original.handle(.readerSelection("s1"))
        _ = original.handle(.listen)
        _ = original.handle(.seekCompleted(revision: original.revision, success: true, actualTime: 3))
        _ = original.handle(.audioSeek(time: 12.75, resumePlaying: false))
        let expired = original.revision

        var reopened = try reopen(original, map: map)
        #expect(reopened.snapshot == original.snapshot)
        #expect(reopened.snapshot.audioTime == 3)
        #expect(reopened.snapshot.pendingSeekTarget == 12.75)
        #expect(reopened.handle(.seekCompleted(revision: expired, success: true, actualTime: 12.75)).isEmpty)
        #expect(reopened.handle(.audioPosition(12.75)).isEmpty)
        #expect(reopened.snapshot.audioTime == 3)
        #expect(reopened.handle(.listen) == [.seek(time: 12.75, revision: expired + 1)])
        #expect(reopened.handle(.listen).isEmpty)
        #expect(reopened.handle(.seekCompleted(revision: expired, success: true, actualTime: 12.75)).isEmpty)
        #expect(reopened.handle(.seekCompleted(revision: expired + 1, success: true, actualTime: 12.5)) == [.highlight("s2"), .navigate("s2"), .play])
        #expect(reopened.snapshot.audioTime == 12.5)
        #expect(reopened.snapshot.pendingSeekTarget == nil)
    }

    @Test func failedHandoffRemainsRetryableAfterReopen() throws {
        let map = try syncProgressFixtureMap()
        var progress = SyncProgress(map: map)
        _ = progress.adoptAudio(3)
        _ = progress.handle(.readerSelection("s2"))
        #expect(progress.handle(.listen) == [.seek(time: 12, revision: progress.revision)])
        let failed = progress.revision

        #expect(progress.handle(.seekCompleted(revision: failed, success: false, actualTime: 3)) == [.seekFailed])
        #expect(progress.snapshot.audioTime == 3)
        #expect(progress.snapshot.pendingSeekTarget == 12)
        #expect(progress.handle(.seekCompleted(revision: failed, success: true, actualTime: 12)).isEmpty)
        var immediate = progress
        #expect(immediate.handle(.listen) == [.seek(time: 12, revision: failed + 1)])

        var reopened = try reopen(progress, map: map)
        #expect(reopened.snapshot.audioTime == 3)
        #expect(reopened.handle(.listen) == [.seek(time: 12, revision: failed + 1)])
        let firstRetry = reopened.revision
        #expect(reopened.handle(.seekCompleted(revision: failed, success: true, actualTime: 12)).isEmpty)
        #expect(reopened.handle(.seekCompleted(revision: firstRetry, success: false, actualTime: 3)) == [.seekFailed])
        #expect(reopened.snapshot.pendingSeekTarget == 12)
        #expect(reopened.snapshot.audioTime == 3)
        #expect(reopened.handle(.listen) == [.seek(time: 12, revision: firstRetry + 1)])
        #expect(reopened.handle(.seekCompleted(revision: firstRetry, success: true, actualTime: 12)).isEmpty)
        #expect(reopened.handle(.seekCompleted(revision: reopened.revision, success: true, actualTime: 12.25)) == [.highlight("s2"), .navigate("s2"), .play])
        #expect(reopened.snapshot.pendingSeekTarget == nil)
        #expect(reopened.snapshot.resumeTime == nil)
        #expect(reopened.snapshot.audioTime == 12.25)
    }

    @Test func readAndPauseSupersedeUnconfirmedSeekAndKeepActualTime() throws {
        let map = try syncProgressFixtureMap()
        var original = SyncProgress(map: map)
        _ = original.handle(.readerSelection("s2"))
        _ = original.handle(.listen)
        let expired = original.revision
        #expect(original.snapshot.audioTime == nil)
        #expect(original.snapshot.pendingSeekTarget == 12)

        var read = try reopen(original, map: map)
        #expect(read.handle(.read(pausedTime: 3)) == [.pause, .navigate("s1")])
        #expect(read.snapshot.pendingSeekTarget == nil)
        #expect(read.handle(.seekCompleted(revision: expired, success: true, actualTime: 12)).isEmpty)
        #expect(read.snapshot.audioTime == 3)

        var paused = try reopen(original, map: map)
        #expect(paused.handle(.pause(actualTime: 3)) == [.highlight("s1"), .navigate("s1")])
        #expect(paused.snapshot.pendingSeekTarget == nil)
        #expect(paused.handle(.seekCompleted(revision: expired, success: true, actualTime: 12)).isEmpty)
        #expect(paused.handle(.listen) == [.play])
        #expect(paused.snapshot.audioTime == 3)
    }

    @Test func restoredAudioGapKeepsLastTrustedCounterpartWithoutFallback() throws {
        let map = try syncProgressFixtureMap()
        var listening = SyncProgress(map: map)
        _ = listening.handle(.readerSelection("s1"))
        _ = listening.handle(.listen)
        _ = listening.handle(.seekCompleted(revision: listening.revision, success: true, actualTime: 3))
        #expect(listening.handle(.audioPosition(8)) == [.clearHighlight])
        var reopened = try reopen(listening, map: map)
        #expect(reopened.snapshot.audioTime == 8)
        #expect(reopened.snapshot.mappedSentence == nil)
        #expect(reopened.snapshot.lastTrustedSentence == "s1")
        #expect(reopened.handle(.read(pausedTime: 8)) == [.pause, .unavailable])
        #expect(reopened.handle(.listen) == [.unavailable])
        #expect(reopened.snapshot.lastTrustedSentence == "s1")
        #expect(reopened.snapshot.audioTime == 8)
    }

    @Test func adoptionPreservesOtherRawPositionAndRequiresExplicitPlay() throws {
        let map = try syncProgressFixtureMap()
        let independent = try SyncProgress(map: map, independentReaderSentence: "s2", independentAudioTime: 3)
        #expect(independent.snapshot.audioTime == 3)
        #expect(independent.snapshot.readerSentence == "s2")
        #expect(independent.snapshot.mappedSentence == nil)
        #expect(independent.snapshot.lastTrustedSentence == nil)
        var reading = independent
        #expect(reading.adoptReading("s2").isEmpty)
        #expect(reading.snapshot.audioTime == 3)
        #expect(reading.snapshot.lastTrustedSentence == "s2")
        #expect(reading.handle(.listen) == [.seek(time: 12, revision: reading.revision)])

        var audio = independent
        #expect(audio.adoptAudio(3) == [.highlight("s1")])
        #expect(audio.snapshot.authority == .listening)
        #expect(audio.snapshot.readerSentence == "s2")
        #expect(audio.snapshot.mappedSentence == "s1")
        #expect(audio.handle(.listen) == [.play])
    }

    @Test func adoptingUnmatchedPositionsRetainsRawAndTrustedHistory() throws {
        let map = try syncProgressFixtureMap()
        var progress = SyncProgress(map: map)
        _ = progress.adoptReading("s2")
        #expect(progress.adoptAudio(8) == [.unavailable])
        #expect(progress.snapshot.audioTime == 8)
        #expect(progress.snapshot.readerSentence == "s2")
        #expect(progress.snapshot.mappedSentence == nil)
        #expect(progress.snapshot.lastTrustedSentence == "s2")

        #expect(progress.adoptReading("unmatched") == [.pause, .unavailable])
        let reopened = try reopen(progress, map: map)
        #expect(reopened.snapshot.readerSentence == "unmatched")
        #expect(reopened.snapshot.mappedSentence == nil)
        #expect(reopened.snapshot.lastTrustedSentence == "s2")
        #expect(reopened.snapshot.audioTime == 8)
    }

    @Test(arguments: [-0.01, 30.01, .infinity, .nan] as [Double])
    func rejectsOutOfRangeTimesWithoutInvalidatingPendingSeek(_ invalid: Double) throws {
        let map = try syncProgressFixtureMap()
        #expect(throws: SyncProgressSnapshotError.invalidState) {
            try SyncProgress(map: map, independentReaderSentence: "s2", independentAudioTime: invalid)
        }
        let invalidAudio = SyncProgressSnapshot(authority: .listening, revision: 1, audioTime: invalid)
        let invalidResume = SyncProgressSnapshot(authority: .reading, revision: 1, readerSentence: "s1", mappedSentence: "s1", lastTrustedSentence: "s1", resumeTime: invalid)
        let invalidPending = SyncProgressSnapshot(authority: .listening, revision: 1, pendingSeekTarget: invalid)
        for snapshot in [invalidAudio, invalidResume, invalidPending] {
            #expect(throws: SyncProgressSnapshotError.invalidState) {
                try SyncProgress(map: map, restoring: snapshot)
            }
        }

        var progress = SyncProgress(map: map)
        _ = progress.handle(.readerSelection("s2"))
        _ = progress.handle(.listen)
        let valid = progress.snapshot
        #expect(progress.handle(.audioSeek(time: invalid, resumePlaying: true)) == [.unavailable])
        #expect(progress.handle(.read(pausedTime: invalid)) == [.unavailable])
        #expect(progress.handle(.pause(actualTime: invalid)).isEmpty)
        #expect(progress.adoptAudio(invalid) == [.unavailable])
        #expect(progress.snapshot == valid)
    }

    @Test func rejectsIdentifierAndMappingInconsistencyOnRestore() throws {
        let map = try syncProgressFixtureMap()
        #expect(throws: SyncProgressSnapshotError.invalidState) {
            try SyncProgress(map: map, independentReaderSentence: "foreign", independentAudioTime: 3)
        }
        let snapshots: [SyncProgressSnapshot] = [
            .init(authority: .reading, revision: 1, readerSentence: "foreign"),
            .init(authority: .reading, revision: 1, lastTrustedSentence: "unmatched"),
            .init(authority: .reading, revision: 1, readerSentence: "s1", mappedSentence: "s1", lastTrustedSentence: "s2", resumeTime: 2),
            .init(authority: .reading, revision: 1, readerSentence: "s1", mappedSentence: "s1", lastTrustedSentence: "s1", resumeTime: 12),
            .init(authority: .reading, revision: 1, readerSentence: "s1", mappedSentence: "s1", lastTrustedSentence: "s1", resumeTime: 3),
            .init(authority: .reading, revision: 1, readerSentence: "s1", resumeTime: 2),
            .init(authority: .listening, revision: 1, audioTime: 8, mappedSentence: "s1", lastTrustedSentence: "s1"),
            .init(authority: .reading, revision: 1, pendingSeekTarget: 12),
        ]
        for snapshot in snapshots {
            #expect(throws: SyncProgressSnapshotError.invalidState) {
                try SyncProgress(map: map, restoring: snapshot)
            }
        }
    }

    @Test func establishedListeningRestoreRequiresCurrentCanonical() throws {
        let map = try syncProgressFixtureMap()
        let missing = SyncProgressSnapshot(authority: .listening, revision: 2, audioTime: 12.75, lastTrustedSentence: "s1")
        let wrong = SyncProgressSnapshot(authority: .listening, revision: 2, audioTime: 12.75, mappedSentence: "s1", lastTrustedSentence: "s1")
        let readerDerived = SyncProgressSnapshot(authority: .listening, revision: 2, readerSentence: "s1", audioTime: 12.75, mappedSentence: "s1", lastTrustedSentence: "s1", resumeTime: 2)
        for invalid in [missing, wrong, readerDerived] {
            #expect(throws: SyncProgressSnapshotError.invalidState) {
                try SyncProgress(map: map, restoring: invalid)
            }
        }
        let valid = SyncProgressSnapshot(authority: .listening, revision: 2, audioTime: 12.75, mappedSentence: "s2", lastTrustedSentence: "s2")
        var restored = try SyncProgress(map: map, restoring: valid)
        #expect(restored.handle(.returnToNarration) == [.navigate("s2")])
    }

    @Test func exhaustedRevisionRejectsNewOrderingWithoutWrapping() throws {
        let map = try syncProgressFixtureMap()
        let saved = SyncProgressSnapshot(authority: .reading, revision: UInt64.max - 1, readerSentence: "s1", mappedSentence: "s1", lastTrustedSentence: "s1", resumeTime: 2)
        var progress = try SyncProgress(map: map, restoring: saved)
        #expect(progress.handle(.listen) == [.seek(time: 2, revision: UInt64.max)])
        let pending = progress.snapshot
        #expect(progress.handle(.audioSeek(time: 3, resumePlaying: true)) == [.unavailable])
        #expect(progress.snapshot == pending)
        #expect(progress.handle(.seekCompleted(revision: 0, success: true, actualTime: 3)).isEmpty)
        #expect(progress.revision == UInt64.max)
    }

    @Test func exhaustedRevisionStillAllowsPauseAndReadToPreventStalePlay() throws {
        let map = try syncProgressFixtureMap()
        let saved = SyncProgressSnapshot(authority: .reading, revision: UInt64.max - 1, readerSentence: "s2", mappedSentence: "s2", lastTrustedSentence: "s2", resumeTime: 12)
        var issued = try SyncProgress(map: map, restoring: saved)
        #expect(issued.handle(.listen) == [.seek(time: 12, revision: UInt64.max)])
        let completion = SyncEvent.seekCompleted(revision: UInt64.max, success: true, actualTime: 12)

        var paused = issued
        #expect(paused.handle(.pause(actualTime: 3)) == [.highlight("s1"), .navigate("s1")])
        #expect(paused.handle(completion).isEmpty)
        #expect(paused.snapshot.audioTime == 3)
        #expect(paused.snapshot.pendingSeekTarget == nil)
        #expect(paused.handle(.listen) == [.unavailable])
        #expect(paused.revision == UInt64.max)

        var reading = issued
        #expect(reading.handle(.read(pausedTime: 3)) == [.pause, .navigate("s1")])
        #expect(reading.handle(completion).isEmpty)
        #expect(reading.snapshot.authority == .reading)
        #expect(reading.snapshot.resumeTime == 3)
        #expect(reading.snapshot.pendingSeekTarget == nil)
        #expect(reading.adoptReading("s2") == [.unavailable])
        #expect(reading.handle(.listen) == [.unavailable])
        #expect(reading.revision == UInt64.max)

        var selected = issued
        #expect(selected.handle(.readerSelection("s1")) == [.pause])
        #expect(selected.handle(completion).isEmpty)
        #expect(selected.snapshot.authority == .reading)
        #expect(selected.snapshot.readerSentence == "s1")
        #expect(selected.snapshot.pendingSeekTarget == nil)
        #expect(selected.revision == UInt64.max)
    }
}
