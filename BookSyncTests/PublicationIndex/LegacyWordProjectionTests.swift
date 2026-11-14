import Foundation
import Testing
@testable import BookSyncPublication

struct LegacyWordProjectionTests {
    private func verify(html: String, range: NSRange, nativeValue: String, original: [String]) throws -> LegacyWordProjectionProof? {
        let blocks = try HTMLSentenceIndexer.collectBlocks(html: html)
        let block = try #require(blocks.first)
        let native = IndexedWord(value: nativeValue, source: try block.span(for: range))
        return try LegacyWordProjection.verify(sentenceID: "source-fixture", original: original,
            native: [native], registry: SourceRangeRegistry(blocks: blocks))
    }
    @Test("An old word subdivision proves both pieces and the real apostrophe", arguments: ["'", "’"])
    func apostrophePieces(quote: String) throws {
        let proof = try #require(try verify(html: "<p>🌙 James\(quote)s</p>", range: NSRange(location: 3, length: 7), nativeValue: "james's", original: ["james", "s"]))
        #expect(proof.nativeWords == ["james's"])
        #expect(proof.originalWords == ["james", "s"])
        #expect(proof.nativeWordsSHA256 == "45bc139b2cb99e3e0eb204411c7f8684f89c52f05db2f3b27678a1c9643e707c")
        #expect(proof.originalWordsSHA256 == "4dd618096a1c69c2229ce5657475984b247130e96f1980f1a1ea101f7d6d993d")
        let split = try #require(proof.subdivisions.first)
        #expect(split.nativeWordOrdinal == 0)
        #expect(split.originalWordOrdinal == 0)
        #expect(split.originalWords.map(\.value) == ["james", "s"])
        #expect(split.originalWords[0].source.start.utf16Offset == 3)
        #expect(split.originalWords[0].source.end.utf16Offset == 8)
        #expect(split.apostrophe.start.utf16Offset == 8)
        #expect(split.apostrophe.end.utf16Offset == 9)
        #expect(split.originalWords[1].source.start.utf16Offset == 9)
        #expect(split.originalWords[1].source.end.utf16Offset == 10)
    }
    @Test("A source apostrophe can cross inline nodes without normalized-offset guesses")
    func inlinePieces() throws {
        let proof = try #require(try verify(html: "<p>James<span>’</span><em>s</em></p>", range: NSRange(location: 0, length: 7), nativeValue: "james's", original: ["james", "s"]))
        let split = try #require(proof.subdivisions.first)
        #expect(split.apostrophe.start.cssSelector == "body > :nth-child(1) > :nth-child(1)")
        #expect(split.apostrophe.start.textNodeIndex == 0)
        #expect(split.apostrophe.start.utf16Offset == 0)
        #expect(split.apostrophe.end.utf16Offset == 1)
        #expect(split.originalWords[1].source.start.cssSelector == "body > :nth-child(1) > :nth-child(2)")
        #expect(split.originalWords[1].source.start.utf16Offset == 0)
    }
    @Test("Decomposed accents retain raw UTF-16 subdivision boundaries")
    func decomposedAccent() throws {
        let proof = try #require(try verify(html: "<p>Cafe\u{301}’s</p>", range: NSRange(location: 0, length: 7), nativeValue: "cafe's", original: ["cafe", "s"]))
        let split = try #require(proof.subdivisions.first)
        #expect(split.originalWords[0].source.end.utf16Offset == 5)
        #expect(split.apostrophe.start.utf16Offset == 5)
        #expect(split.apostrophe.end.utf16Offset == 6)
    }
    @Test("Only a complete internal apostrophe subdivision is supported", arguments: [
        ("James’s", "james's", ["jame", "s"]),
        ("James’s", "james's", ["james", "z"]),
        ("James’s", "james's", ["james", "s", "s"]),
        ("James", "james", ["ja", "mes"]),
        ("James-s", "james-s", ["james", "s"]),
        ("James’ s", "james' s", ["james", "s"]),
        ("James’ s", "james' s", ["james", " s"]),
        ("’Jamess", "'jamess", ["james", "s"]),
        ("James’s’", "james's'", ["james", "s"]),
        ("rock’n’roll", "rock'n'roll", ["rock", "n'roll"]),
        ("James’s", "jamess", ["james", "s"]),
        ("“James’s”", "“james's”", ["“james", "s”"]),
    ])
    func unsupported(text: String, native: String, original: [String]) throws {
        #expect(throws: (any Error).self) {
            try verify(html: "<p>\(text)</p>", range: NSRange(location: 0, length: text.utf16.count), nativeValue: native, original: original)
        }
    }
    @Test("Matching native words require no alternative projection")
    func exactNative() throws {
        #expect(try verify(html: "<p>James’s</p>", range: NSRange(location: 0, length: 7), nativeValue: "james's", original: ["james's"]) == nil)
    }
}
