import BookSyncCore
import Foundation
import Testing
@testable import BookSyncAlignment

struct BoundedSequenceMatcherTests {
    private func match(_ book: String, _ spoken: String, cells: Int = 250_000) throws -> SequenceMatch {
        let units = try MatchingTokens.audio([TranscriptUnit(text: spoken, range: AudioTimeRange(start: 20, end: 25))])
        return try BoundedSequenceMatcher.match(book: MatchingTokens.words(book), audio: units, maximumCells: cells)
    }
    @Test("An omitted word does not shift later source/run correspondences")
    func omission() throws {
        let result = try match("we saw the red bird", "we saw red bird")
        #expect(result.editDistance == 1)
        #expect(!result.ambiguous)
        #expect(result.pairs == [TokenPair(bookOffset: 0, audioOffset: 0), TokenPair(bookOffset: 1, audioOffset: 1),
                                 TokenPair(bookOffset: 3, audioOffset: 2), TokenPair(bookOffset: 4, audioOffset: 3)])
    }
    @Test("Substitution is not reported as an evidenced word match")
    func substitution() throws {
        let result = try match("we saw a blue bird", "we saw the blue bird")
        #expect(result.editDistance == 1)
        #expect(result.pairs.map(\.bookOffset) == [0, 1, 3, 4])
    }
    @Test("Repeated equal-cost paths stay ambiguous instead of choosing a convenient occurrence")
    func repeated() throws {
        let result = try match("again again", "again")
        #expect(result.ambiguous)
        #expect(result.pairs.isEmpty)
    }
    @Test("Dynamic work is rejected before exceeding its cell budget")
    func budget() throws {
        #expect(throws: AlignmentError.resourceLimit) { try match("one two three", "one two three", cells: 10) }
    }
    @Test("Cancelled sequence work fails before allocating its matrix")
    func cancellation() async throws {
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try match("one two three", "one two three")
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
