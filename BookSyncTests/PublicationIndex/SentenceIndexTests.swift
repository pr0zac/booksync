import BookSyncPublication
import Foundation
import Testing

struct SentenceIndexTests {
    private let html = "<html><body><p>A 🌙 café. The <em>lantern</em> glowed. Repeat. Repeat.</p></body></html>"

    @Test("Sentences cross inline markup while original text and Unicode offsets survive")
    func inlineMarkup() throws {
        let sentences = try HTMLSentenceIndexer.index(html: html, href: "one.xhtml", fingerprint: "fixture")
        #expect(sentences.map(\.originalText) == ["A 🌙 café.", "The lantern glowed.", "Repeat.", "Repeat."])
        let first = try #require(sentences.first)
        #expect(first.words.map(\.value) == ["a", "cafe"])
        #expect(first.words.last?.source.start.utf16Offset == 5)
        #expect(first.words.last?.source.end.utf16Offset == 9)
        let second = try #require(sentences.dropFirst().first)
        #expect(second.source.start.cssSelector == "body > :nth-child(1)")
        #expect(second.source.start.utf16Offset == 11)
        // childNodes[1] is <em>; the trailing Text node is childNodes[2].
        #expect(second.source.end.textNodeIndex == 2)
        #expect(second.source.end.utf16Offset == 8)
        #expect(second.words[1].source.start.cssSelector == "body > :nth-child(1) > :nth-child(1)")
    }

    @Test("Repeated text gets distinct stable source identities scoped to the file")
    func stableIdentity() throws {
        let original = try HTMLSentenceIndexer.index(html: html, href: "one.xhtml", fingerprint: "fixture")
        let reopened = try HTMLSentenceIndexer.index(html: html, href: "one.xhtml", fingerprint: "fixture")
        #expect(original.count == 4)
        #expect(Set(original.map(\.id)).count == 4)
        #expect(original == reopened)
        let otherChapter = try HTMLSentenceIndexer.index(html: html, href: "two.xhtml", fingerprint: "fixture")
        let otherFile = try HTMLSentenceIndexer.index(html: html, href: "one.xhtml", fingerprint: "changed")
        #expect(Set(original.map(\.id)).isDisjoint(with: otherChapter.map(\.id)))
        #expect(Set(original.map(\.id)).isDisjoint(with: otherFile.map(\.id)))
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode([IndexedSentence].self, from: data) == original)
    }

    @Test("Matching normalization leaves source whitespace and decomposed accents intact")
    func originalWhitespace() throws {
        let sentences = try HTMLSentenceIndexer.index(
            html: "<p>  Cafe\u{301}\n  RETURNS. </p>", href: "one.xhtml", fingerprint: "fixture"
        )
        #expect(sentences.count == 1)
        let sentence = try #require(sentences.first)
        #expect(sentence.originalText == "Cafe\u{301}\n  RETURNS.")
        #expect(sentence.words.map(\.value) == ["cafe", "returns"])
        #expect(sentence.source.start.utf16Offset == 2)
        #expect(sentence.words.first?.source.end.utf16Offset == 7)
    }

    @Test("Nested blocks are indexed once and non-prose executable content is skipped")
    func orderedProse() throws {
        let sentences = try HTMLSentenceIndexer.index(
            html: "<body><script>Bad prose.</script><style>Bad styles.</style><div>Before.<p>Inside.</p>After.</div><p hidden=\"hidden\">Hidden.</p><p>Last.</p></body>",
            href: "one.xhtml", fingerprint: "fixture"
        )
        #expect(sentences.map(\.originalText) == ["Before.", "Inside.", "After.", "Last."])
    }
}
