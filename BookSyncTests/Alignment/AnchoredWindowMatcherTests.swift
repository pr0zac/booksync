import BookSyncCore
import Testing
@testable import BookSyncAlignment

struct AnchoredWindowMatcherTests {
    private let first = "amber birds cross quiet fields beneath pale morning skies while sleepy farmers open wooden gates"
    private let last = "silver rivers wind through distant valleys where wild horses gather beside ancient stone bridges tonight"
    private func units(_ words: String) throws -> [TranscriptUnit] {
        try words.split(separator: " ").enumerated().map { i, value in
            TranscriptUnit(text: String(value), range: try AudioTimeRange(start: 100 + Double(i), end: 100.8 + Double(i)))
        }
    }
    @Test("A late chapter uses source anchors without a duration ratio or whole-book matrix")
    func lateChapter() throws {
        let index = try BookAnchorIndex(sentences: [
            AlignmentSentence(id: "early", chapter: "one", words: ["unrelated old pages"]),
            AlignmentSentence(id: "late", chapter: "last", words: [first])])
        let result = try AnchoredWindowMatcher.match(index: index, units: units("spoken introduction " + first))
        #expect(!result.ambiguous)
        #expect(result.pairs.first == TokenPair(bookOffset: 3, audioOffset: 2))
        #expect(result.pairs.last == TokenPair(bookOffset: 17, audioOffset: 16))
        #expect(result.audio[2].range.start == 102)
    }
    @Test("Two-sided unique context retains exact words around a substitution without timing the error")
    func substitution() throws {
        let book = first + " the red cart rolled slowly " + last
        let audio = first + " the blue cart rolled slowly " + last
        let index = try BookAnchorIndex(sentences: [AlignmentSentence(id: "s", chapter: "one", words: [book])])
        let result = try AnchoredWindowMatcher.match(index: index, units: units(audio))
        #expect(result.pairs.count == 34)
        #expect(!result.pairs.contains { $0.bookOffset == 16 || $0.audioOffset == 16 })
        #expect(result.pairs.contains(TokenPair(bookOffset: 17, audioOffset: 17)))
    }
    @Test("A uniquely edited gap contributes exact interior words beyond the five-word anchors")
    func editedGap() throws {
        let book = first + " a b c d e f g h i j k l m n o p " + last
        let audio = first + " z b c d e y g h i j x l m n o w " + last
        let index = try BookAnchorIndex(sentences: [AlignmentSentence(id: "s", chapter: "one", words: [book])])
        let result = try AnchoredWindowMatcher.match(index: index, units: units(audio))
        #expect(result.pairs.count == 42)
        #expect(result.pairs.contains(TokenPair(bookOffset: 16, audioOffset: 16)))
        #expect(!result.pairs.contains { [15,20,25,30].contains($0.bookOffset) })
    }
    @Test("A duplicated ASR word withholds its timing while retaining the surrounding unique context")
    func duplicatedWord() throws {
        let index = try BookAnchorIndex(sentences:[AlignmentSentence(id:"a",chapter:"one",words:[first]),
                                                  AlignmentSentence(id:"b",chapter:"one",words:[last])])
        let result = try AnchoredWindowMatcher.match(index:index,units:units(first + " gates " + last))
        #expect(!result.ambiguous)
        #expect(result.pairs.count == 29)
        #expect(!result.pairs.contains { $0.bookOffset == 14 || (14...15).contains($0.audioOffset) })
        #expect(result.pairs.last == TokenPair(bookOffset:29,audioOffset:30))
    }
    @Test("A shared audio edge cannot hide a substantial competing distant chapter")
    func distantOverlap() throws {
        let distant = "shared " + last.split(separator:" ").prefix(14).joined(separator:" ")
        let filler = (0..<600).map { "filler\($0)" }.joined(separator:" ")
        let index = try BookAnchorIndex(sentences:[AlignmentSentence(id:"a",chapter:"one",words:[first + " shared"]),
            AlignmentSentence(id:"f",chapter:"middle",words:[filler]),AlignmentSentence(id:"b",chapter:"last",words:[distant])])
        let result = try AnchoredWindowMatcher.match(index:index,units:units(first + " " + distant))
        #expect(result.ambiguous)
        #expect(result.pairs.isEmpty)
    }
    @Test("Repeated chapters and an isolated five-word coincidence cannot become trusted context")
    func insufficientContext() throws {
        let repeated = try BookAnchorIndex(sentences: [AlignmentSentence(id: "a", chapter: "one", words: [first]),
                                                     AlignmentSentence(id: "b", chapter: "two", words: [first])])
        #expect(try AnchoredWindowMatcher.match(index: repeated, units: units(first)).pairs.isEmpty)
        let index = try BookAnchorIndex(sentences: [AlignmentSentence(id: "s", chapter: "one", words: [first])])
        #expect(try AnchoredWindowMatcher.match(index: index, units: units("unrelated words amber birds cross quiet fields entirely different afterward")).pairs.isEmpty)
    }
    @Test("Sparse shared phrases in mismatched books cannot publish trusted short sentences")
    func sparseWrongBook() throws {
        let phrases = ["amber birds cross quiet fields","silver rivers wind through valleys","ancient stone bridges cross water"]
        let bookGap = (0..<100).map { "bookgap\($0)" }.joined(separator:" ")
        let audioGap = (0..<100).map { "audiogap\($0)" }.joined(separator:" ")
        let index = try BookAnchorIndex(sentences:[
            AlignmentSentence(id:"p1",chapter:"one",words:[phrases[0]]),AlignmentSentence(id:"f1",chapter:"one",words:[bookGap]),
            AlignmentSentence(id:"p2",chapter:"two",words:[phrases[1]]),AlignmentSentence(id:"f2",chapter:"two",words:[bookGap]),
            AlignmentSentence(id:"p3",chapter:"three",words:[phrases[2]])])
        let match = try AnchoredWindowMatcher.match(index:index,units:units(phrases.joined(separator:" " + audioGap + " ")))
        #expect(match.pairs.isEmpty)
        let p = try AlignmentProvenance(bookSHA256:String(repeating:"a",count:64),audioSHA256:String(repeating:"b",count:64),
            sourceIndexSignature:"fixture",transcriptionSignature:"fixture",transcriptIdentity:String(repeating:"d",count:64),audioDuration:1000)
        var assembly = SentenceEvidenceAccumulator(index:index,provenance:p)
        try assembly.add(match,admitted:AudioTimeRange(start:0,end:1000))
        #expect(try assembly.build().sentences.isEmpty)
    }
    @Test("Audio-only introductions and text-only omissions do not receive fabricated correspondences")
    func gaps() throws {
        let index = try BookAnchorIndex(sentences: [AlignmentSentence(id: "s", chapter: "one", words: [first + " omitted prose " + last])])
        let result = try AnchoredWindowMatcher.match(index: index, units: units("narrated by someone " + first + " " + last))
        #expect(result.pairs.count == 30)
        #expect(!result.pairs.contains { $0.audioOffset < 3 || (15...16).contains($0.bookOffset) })
    }
    @Test("Audio-only chapter credits preserve both surrounding chapters without acquiring book timings")
    func chapterCredits() throws {
        let credits = (0..<32).map { "credit\($0)" }.joined(separator:" ")
        let index = try BookAnchorIndex(sentences:[AlignmentSentence(id:"a",chapter:"one",words:[first]),
                                                  AlignmentSentence(id:"b",chapter:"two",words:[last])])
        let result = try AnchoredWindowMatcher.match(index:index,units:units(first + " " + credits + " " + last))
        #expect(!result.ambiguous)
        #expect(result.pairs.count == 30)
        #expect(!result.pairs.contains { (15...46).contains($0.audioOffset) })
        #expect(result.pairs.last == TokenPair(bookOffset:29,audioOffset:61))
    }
    @Test("Reversed chapter order cannot be combined into one trusted monotonic region")
    func reversedChapters() throws {
        let index = try BookAnchorIndex(sentences: [AlignmentSentence(id: "a", chapter: "one", words: [first]),
                                                  AlignmentSentence(id: "b", chapter: "two", words: [last])])
        let result = try AnchoredWindowMatcher.match(index: index, units: units(last + " " + first))
        #expect(result.ambiguous)
        #expect(result.pairs.isEmpty)
    }
    @Test("Excessive isolated anchors fail explicitly before quadratic chain work")
    func resourceLimit() throws {
        let chunks = (0..<513).map { i in (0..<5).map { "token\(i)word\($0)" }.joined(separator: " ") }
        let index = try BookAnchorIndex(sentences: [AlignmentSentence(id: "s", chapter: "one", words: chunks)])
        #expect(throws: AlignmentError.resourceLimit) {
            try AnchoredWindowMatcher.match(index: index, units: units(chunks.joined(separator: " extra ")))
        }
    }
    @Test("Cancelled window matching stops before tokenization and indexing")
    func cancelled() async throws {
        let index = try BookAnchorIndex(sentences: [AlignmentSentence(id: "s", chapter: "one", words: [first])])
        let job = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try AnchoredWindowMatcher.match(index: index, units: units(first))
        }
        await #expect(throws: CancellationError.self) { try await job.value }
    }
}
