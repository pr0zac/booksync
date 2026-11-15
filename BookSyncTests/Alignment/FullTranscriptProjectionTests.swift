import BookSyncCore
import Foundation
import Testing
@testable import BookSyncAlignment

struct FullTranscriptProjectionTests {
    private func transcript(_ text: String, runs: [String], untimed: Int = 0) throws -> WindowTranscript {
        let window = try #require(TranscriptionWindows.plan(duration: 30).first)
        return WindowTranscript(window: window, inputRange: window.decoded,
            segments: [TranscriptSegment(text: text, range: try AudioTimeRange(start: 1, end: 20),
                runs: try runs.enumerated().map { i, value in
                    TranscriptUnit(text: value, range: try AudioTimeRange(start: Double(i + 2), end: Double(i + 3)))
                }, untimedCharacters: untimed)])
    }

    @Test("Complete ASR text keeps an untimed middle word and distinct native/decoder ordinals")
    func untimedMiddle() throws {
        let input = try transcript("First missing last.", runs: ["First", "last"], untimed: 7)
        let result = try FullTranscriptProjection.build(input)
        #expect(result.words.map(\.value) == ["first", "missing", "last"])
        #expect(result.words.map(\.decoderOrdinal) == [0, 1, 2])
        #expect(result.words[0].identity == .native(unitIndex: 0, audioOffset: 0, wordInUnit: 0))
        #expect(result.words[1].identity == .opaque(segmentIndex: 0, wordInSegment: 1, reason: .untimed))
        #expect(result.words[2].identity == .native(unitIndex: 1, audioOffset: 1, wordInUnit: 0))
        #expect(input.units.count == 2)
        #expect(result.nativeRuns.map(\.range) == input.units.map(\.range))
    }

    @Test("Whole multiword runs and typography preserve native lexical identity")
    func wholeRuns() throws {
        let input = try transcript("Ｃafé can't wait.", runs: ["Café can't", "wait"])
        let result = try FullTranscriptProjection.build(input)
        #expect(result.words.map(\.value) == (try MatchingTokens.audio(input.units)).map(\.value))
        #expect(result.words[0].identity == .native(unitIndex: 0, audioOffset: 0, wordInUnit: 0))
        #expect(result.words[1].identity == .native(unitIndex: 0, audioOffset: 1, wordInUnit: 1))
        #expect(result.words[2].identity == .native(unitIndex: 1, audioOffset: 2, wordInUnit: 0))
        #expect(result.segments[0].status == .unique)
    }

    @Test("Repeated untimed alternatives keep the entire segment opaque instead of choosing an occurrence")
    func ambiguousOccurrence() throws {
        let result = try FullTranscriptProjection.build(transcript("Echo echo end.", runs: ["echo", "end"], untimed: 4))
        #expect(result.segments[0].status == .ambiguous)
        #expect(result.nativeRuns.count == 2)
        for word in result.words {
            #expect(word.identity == .opaque(segmentIndex: 0, wordInSegment: word.wordInSegment, reason: .ambiguousRunPlacement))
        }
    }

    @Test("Repeated complete runs remain uniquely mapped when every occurrence is represented")
    func completeRepetition() throws {
        let result = try FullTranscriptProjection.build(transcript("Echo echo.", runs: ["echo", "echo"]))
        #expect(result.segments[0].status == .unique)
        #expect(result.words[1].identity == .native(unitIndex: 1, audioOffset: 1, wordInUnit: 0))
    }

    @Test("Nonrepresentable run order or missing untimed metadata withholds rather than dropping text")
    func nonrepresentable() throws {
        for input in [try transcript("alpha beta", runs: ["beta", "alpha"], untimed: 1),
                      try transcript("can't", runs: ["can", "t"], untimed: 1),
                      try transcript("alpha extra beta", runs: ["alpha", "beta"])] {
            #expect(throws: AlignmentError.incompleteTranscript) { try FullTranscriptProjection.build(input) }
        }
    }

    @Test("Opaque complete text does not invent a timed unit")
    func allUntimed() throws {
        let result = try FullTranscriptProjection.build(transcript("Unknown complete words.", runs: [], untimed: 21))
        #expect(result.nativeRuns.isEmpty)
        #expect(result.words.count == 3)
        #expect(result.words.allSatisfy { $0.identity == .opaque(segmentIndex: 0, wordInSegment: $0.wordInSegment, reason: .untimed) })
    }

    @Test("Native unit and audio offsets remain global across segments")
    func multipleSegments() throws {
        let first = try transcript("one extra two", runs: ["one", "two"], untimed: 5)
        let second = TranscriptSegment(text: "three four", range: try AudioTimeRange(start: 21, end: 28),
            runs: [TranscriptUnit(text: "three four", range: try AudioTimeRange(start: 22, end: 24))])
        let input = WindowTranscript(window: first.window, inputRange: first.inputRange, segments: first.segments + [second])
        let result = try FullTranscriptProjection.build(input)
        #expect(result.words[3].identity == .native(unitIndex: 2, audioOffset: 2, wordInUnit: 0))
        #expect(result.words[4].identity == .native(unitIndex: 2, audioOffset: 3, wordInUnit: 1))
        #expect(result.words[3].decoderOrdinal == 3)
        #expect(result.words[3].segmentIndex == 1)
    }

    @Test("Projection rejects exhausted comparison or text budgets before publishing output")
    func limits() throws {
        let input = try transcript("one extra two", runs: ["one", "two"], untimed: 5)
        #expect(throws: AlignmentError.resourceLimit) { try FullTranscriptProjection.build(input, workBudget: 1) }
        #expect(throws: AlignmentError.resourceLimit) {
            try FullTranscriptProjection.build(transcript(String(repeating: "a", count: 1_048_577), runs: [], untimed: 1_048_577))
        }
    }
    @Test("The complete untimed word sequence is bounded independently of timed tokens")
    func fullTokenCap() throws {
        let text = Array(repeating: "word", count: MatchingTokens.maximumAudioTokens + 1).joined(separator: " ")
        let input = try transcript(text, runs: [], untimed: text.count)
        #expect(throws: AlignmentError.resourceLimit) { try FullTranscriptProjection.build(input) }
    }

    @Test("A cancelled source projection does not publish a result")
    func cancellation() async throws {
        let input = try transcript("one two", runs: ["one", "two"])
        let operation = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try FullTranscriptProjection.build(input)
        }
        await #expect(throws: CancellationError.self) { try await operation.value }
    }

}
