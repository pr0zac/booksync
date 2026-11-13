import BookSyncCore
import Foundation
import Testing
@testable import BookSyncAlignment

struct MatchingTokensTests {
    @Test("Matching folds typography while preserving contractions and word boundaries")
    func normalization() {
        #expect(MatchingTokens.words("Ｃafé, CAN’T — rock’n’roll!  Twenty-one.") == ["cafe", "can't", "rock'n'roll", "twenty", "one"])
        #expect(MatchingTokens.words("the rapist") != MatchingTokens.words("therapist"))
        #expect(MatchingTokens.words("… — !!!").isEmpty)
    }

    @Test("Multiple words in one timed run keep that run's original interval")
    func runs() throws {
        let range = try AudioTimeRange(start: 12.4, end: 13.9)
        let tokens = try MatchingTokens.audio([TranscriptUnit(text: "One full run.", range: range)])
        #expect(tokens.map(\.value) == ["one", "full", "run"])
        #expect(tokens.map(\.range) == [range, range, range])
        #expect(tokens.map(\.unitIndex) == [0, 0, 0])
    }

    @Test("Matching refuses reversed original-time input")
    func invalidOrder() throws {
        let units = try [TranscriptUnit(text: "later", range: AudioTimeRange(start: 2, end: 3)),
                         TranscriptUnit(text: "earlier", range: AudioTimeRange(start: 1, end: 2))]
        #expect(throws: (any Error).self) { try MatchingTokens.audio(units) }
    }
    @Test("Oversized malformed text is rejected by the resource budget before normalization")
    func oversizedRun() throws {
        let unit = TranscriptUnit(text: String(repeating: "!", count: 20_000), range: try AudioTimeRange(start: 0, end: 1))
        #expect(throws: AlignmentError.resourceLimit) { try MatchingTokens.audio([unit]) }
    }

}
