import BookSyncCore
import BookSyncPublication
import Foundation
import Testing
@testable import BookSyncAlignment

struct BookAnchorIndexTests {
    private func audio(_ text: String) throws -> [MatchingAudioToken] {
        try MatchingTokens.audio([TranscriptUnit(text: text, range: AudioTimeRange(start: 100, end: 110))])
    }
    @Test("Unique five-word source context is found inside unrelated narration")
    func anchors() throws {
        let book = try BookAnchorIndex(sentences: [AlignmentSentence(id: "s1", chapter: "one", words: ["chapter one blue meadow clouds gathered quickly"])])
        let found = try book.uniqueAnchors(in: audio("filler blue meadow clouds gathered quickly afterward"))
        #expect(found.contains(TextAnchor(bookOffset: 2, audioOffset: 1, length: 5)))
        #expect(book.sentenceID(atToken: 2) == "s1")
        #expect(book.sentenceID(atToken: 100) == nil)
    }
    @Test("Identical prose in two chapters is not a unique anchor")
    func repeated() throws {
        let words = ["the same phrase appears again"]
        let book = try BookAnchorIndex(sentences: [AlignmentSentence(id: "a", chapter: "one", words: words),
                                                  AlignmentSentence(id: "b", chapter: "two", words: words)])
        #expect(try book.uniqueAnchors(in: audio(words[0])).isEmpty)
    }
    @Test("Token boundaries cannot collapse into a false text anchor")
    func boundaries() throws {
        let book = try BookAnchorIndex(sentences: [AlignmentSentence(id: "a", chapter: "one", words: ["ab c d e f"])])
        #expect(try book.uniqueAnchors(in: audio("a bc d e f")).isEmpty)
    }
    @Test("Book indexing retains actual EPUB sentence identity")
    func sourceID() throws {
        let source = try HTMLSentenceIndexer.index(html: "<p>Café clouds drift across the blue meadow.</p>", href: "chapter.xhtml", fingerprint: "fixture")
        let book = try BookAnchorIndex(sentences: source.map(AlignmentSentence.init))
        #expect(book.tokens == ["cafe", "clouds", "drift", "across", "the", "blue", "meadow"])
        #expect(book.sentenceID(atToken: 0) == source.first?.id)
    }
    @Test("Duplicate source IDs and excessive book regions fail explicitly")
    func invalid() throws {
        let s = AlignmentSentence(id: "same", chapter: "one", words: ["one two three four five"])
        #expect(throws: AlignmentError.invalidInput) { try BookAnchorIndex(sentences: [s, s]) }
        #expect(throws: AlignmentError.resourceLimit) { try BookAnchorIndex(sentences: [s], maximumTokens: 4) }
    }
}
