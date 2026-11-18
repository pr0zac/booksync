import BookSyncCore
import Testing
@testable import BookSyncAlignment

func syncProgressFixtureMap() throws -> AlignmentMap {
    let provenance = try AlignmentProvenance(bookSHA256: String(repeating: "a", count: 64), audioSHA256: String(repeating: "b", count: 64), sourceIndexSignature: "test", transcriptionSignature: "test", transcriptIdentity: String(repeating: "c", count: 64), audioDuration: 30)
    let index = try BookAnchorIndex(sentences: [AlignmentSentence(id: "s1", chapter: "one", words: ["one two three four five"]), AlignmentSentence(id: "s2", chapter: "one", words: ["six seven eight nine ten"]), AlignmentSentence(id: "unmatched", chapter: "one", words: ["eleven twelve thirteen fourteen fifteen"])])
    let map = try AlignmentMap(provenance: provenance, index: index, sentences: [SentenceTiming(sentenceID: "s1", start: 2, matchedWords: 5, totalWords: 5), SentenceTiming(sentenceID: "s2", start: 12, matchedWords: 5, totalWords: 5)], spans: [AudioSentenceSpan(sentenceID: "s1", range: AudioTimeRange(start: 2, end: 5)), AudioSentenceSpan(sentenceID: "s2", range: AudioTimeRange(start: 12, end: 15))])
    return map
}

struct SyncProgressTests {
    private func coordinator() throws -> SyncProgress {
        SyncProgress(map: try syncProgressFixtureMap())
    }

    @Test(arguments: ["", "foreign", String(repeating: "a", count: 513)])
    func invalidReaderAnchorCannotReplaceTrustedSelection(_ invalid: String) throws {
        var progress = try coordinator()
        _ = progress.handle(.readerSelection("s2"))
        let accepted = progress.revision

        #expect(progress.handle(.readerSelection(invalid)) == [.unavailable])
        #expect(progress.readerSentence == "s2")
        #expect(progress.revision == accepted)
    }

    @Test func selectionSeeksThenPlaysOnlyOnSuccess() throws {
        var c = try coordinator()
        #expect(c.handle(.readerSelection("s2")) == [])
        let effects = c.handle(.listen)
        #expect(effects == [.seek(time: 12, revision: c.revision)])
        let revision = c.revision
        #expect(c.handle(.seekCompleted(revision: revision, success: true, actualTime: 12)) == [.highlight("s2"), .navigate("s2"), .play])
        #expect(c.authority == .listening)
    }

    @Test func exactPausedTimeAndLaterBackwardReading() throws {
        var c = try coordinator()
        _ = c.handle(.readerSelection("s2")); _ = c.handle(.listen)
        _ = c.handle(.seekCompleted(revision: c.revision, success: true, actualTime: 12))
        _ = c.handle(.audioPosition(12.5))
        #expect(c.handle(.read(pausedTime: 12.75)) == [.pause, .clearHighlight, .navigate("s2")])
        #expect(c.handle(.listen) == [.seek(time: 12.75, revision: c.revision)])
        _ = c.handle(.read(pausedTime: 12.75))
        _ = c.handle(.readerSelection("s1"))
        #expect(c.handle(.listen) == [.seek(time: 2, revision: c.revision)])
    }

    @Test func staleAndFailedSeeksCannotPlayOrAcceptTicks() throws {
        var c = try coordinator()
        _ = c.handle(.readerSelection("s1")); _ = c.handle(.listen)
        let old = c.revision
        #expect(c.handle(.audioPosition(12.5)) == [])
        _ = c.handle(.readerSelection("s2")); _ = c.handle(.listen)
        let current = c.revision
        #expect(c.handle(.seekCompleted(revision: old, success: true, actualTime: 2)) == [])
        #expect(c.handle(.seekCompleted(revision: current, success: false, actualTime: 12)) == [.seekFailed])
        #expect(c.handle(.seekCompleted(revision: current, success: true, actualTime: 12)) == [])
    }

    @Test func ticksCoalesceAndGapClearsWithoutJump() throws {
        var c = try coordinator()
        _ = c.handle(.readerSelection("s1")); _ = c.handle(.listen)
        _ = c.handle(.seekCompleted(revision: c.revision, success: true, actualTime: 2))
        #expect(c.handle(.audioPosition(3)) == [])
        #expect(c.handle(.audioPosition(8)) == [.clearHighlight])
        #expect(c.audioTime == 8)
        #expect(c.handle(.audioPosition(9)) == [])
        #expect(c.handle(.audioPosition(12.5)) == [.highlight("s2"), .navigate("s2")])
    }

    @Test func gapAndUnmatchedNeverFallBack() throws {
        var c = try coordinator()
        _ = c.handle(.readerSelection("s1")); _ = c.handle(.listen)
        _ = c.handle(.seekCompleted(revision: c.revision, success: true, actualTime: 2))
        #expect(c.handle(.read(pausedTime: 8)) == [.pause, .clearHighlight, .unavailable])
        #expect(c.handle(.listen) == [.unavailable])
        _ = c.handle(.readerSelection("unmatched"))
        #expect(c.handle(.listen) == [.unavailable])
    }

    @Test func browsingSuspendsFollowingWithoutStealingAudioAuthority() throws {
        var c = try coordinator()
        _ = c.handle(.readerSelection("s1")); _ = c.handle(.listen)
        _ = c.handle(.seekCompleted(revision: c.revision, success: true, actualTime: 2))
        #expect(c.handle(.browse) == [])
        #expect(c.handle(.audioPosition(12.5)) == [.highlight("s2")])
        #expect(c.authority == .listening)
        #expect(c.handle(.returnToNarration) == [.navigate("s2")])
        #expect(c.handle(.readerMovedProgrammatically) == [])
        #expect(c.handle(.layoutChanged) == [])
        #expect(c.authority == .listening)
    }
    @Test func backwardAudioSeekPreservesActualTimeAndPausedState() throws {
        var c = try coordinator()
        _ = c.handle(.readerSelection("s2")); _ = c.handle(.listen)
        _ = c.handle(.seekCompleted(revision: c.revision, success: true, actualTime: 12))
        _ = c.handle(.pause(actualTime: 12.75))
        #expect(c.handle(.audioSeek(time: 3, resumePlaying: false)) == [.seek(time: 3, revision: c.revision)])
        #expect(c.handle(.seekCompleted(revision: c.revision, success: true, actualTime: 3)) == [.highlight("s1"), .navigate("s1")])
        #expect(c.audioTime == 3)
        #expect(c.handle(.read(pausedTime: 3)) == [.pause, .clearHighlight, .navigate("s1")])
        #expect(c.handle(.listen) == [.seek(time: 3, revision: c.revision)])
    }

    @Test func returnDuringPendingSeekCannotNavigateToStaleSentence() throws {
        var c = try coordinator()
        _ = c.handle(.readerSelection("s1")); _ = c.handle(.listen)
        _ = c.handle(.seekCompleted(revision: c.revision, success: true, actualTime: 2))
        _ = c.handle(.browse)
        _ = c.handle(.audioSeek(time: 12, resumePlaying: true))
        #expect(c.handle(.returnToNarration) == [.unavailable])
        #expect(c.handle(.seekCompleted(revision: c.revision, success: true, actualTime: 12)) == [.highlight("s2"), .play])
        #expect(c.handle(.returnToNarration) == [.navigate("s2")])
    }

    @Test func unresolvedUserPageInvalidatesRetainedResumeTarget() throws {
        var c = try coordinator()
        _ = c.handle(.readerSelection("s1")); _ = c.handle(.listen)
        _ = c.handle(.seekCompleted(revision: c.revision, success: true, actualTime: 2))
        _ = c.handle(.read(pausedTime: 3))
        _ = c.handle(.readerUnresolved)
        #expect(c.readerSentence == nil)
        #expect(c.audioTime == 3)
        #expect(c.handle(.listen) == [.unavailable])
    }

    @Test func listenWhilePausedInAudioGapDoesNotSeekToOldReaderAnchor() throws {
        var c = try coordinator()
        _ = c.handle(.readerSelection("s1")); _ = c.handle(.listen)
        _ = c.handle(.seekCompleted(revision: c.revision, success: true, actualTime: 2))
        _ = c.handle(.pause(actualTime: 8))
        #expect(c.handle(.listen) == [.play])
        #expect(c.audioTime == 8)
    }

    @Test func returnDuringSameSentenceSeekKeepsFollowingSuspendedUntilSuccessfulReturn() throws {
        var c = try coordinator()
        _ = c.handle(.readerSelection("s1")); _ = c.handle(.listen)
        _ = c.handle(.seekCompleted(revision: c.revision, success: true, actualTime: 2))
        _ = c.handle(.browse)
        _ = c.handle(.audioSeek(time: 3, resumePlaying: true))
        #expect(c.handle(.returnToNarration) == [.unavailable])
        #expect(!c.following)
        #expect(c.handle(.seekCompleted(revision: c.revision, success: true, actualTime: 3)) == [.play])
        #expect(!c.following)
        #expect(c.handle(.audioPosition(3.5)) == [])
        #expect(c.handle(.returnToNarration) == [.navigate("s1")])
        #expect(c.following)
    }

    @Test func failedSeekAfterUnavailableReturnDoesNotRestoreFollowing() throws {
        var c = try coordinator()
        _ = c.handle(.readerSelection("s1")); _ = c.handle(.listen)
        _ = c.handle(.seekCompleted(revision: c.revision, success: true, actualTime: 2))
        _ = c.handle(.browse)
        _ = c.handle(.audioSeek(time: 3, resumePlaying: true))
        #expect(c.handle(.returnToNarration) == [.unavailable])
        #expect(c.handle(.seekCompleted(revision: c.revision, success: false, actualTime: 2)) == [.seekFailed])
        #expect(!c.following)
        #expect(c.handle(.audioPosition(3)) == [])
    }

}
