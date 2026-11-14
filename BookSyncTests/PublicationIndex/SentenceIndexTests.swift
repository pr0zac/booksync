import BookSyncPublication
import Foundation
import Testing

struct SentenceIndexTests {
    private let html = "<html><body><p>A 🌙 café. The <em>lantern</em> glowed. Repeat. Repeat.</p></body></html>"

    @Test("An inline image letter remains part of the first prose word")
    func imageDropCap() throws {
        let input = "<p><span><img alt=\"W\" src=\"letter.svg\"/></span>HEN the lamp glowed.</p>"
        let sentence = try #require(HTMLSentenceIndexer.index(html: input, href: "one.xhtml", fingerprint: "fixture").first)
        #expect(sentence.words.first?.value == "when")
        #expect(sentence.originalText == "WHEN the lamp glowed.")
        // Captured from v1 before changing the index: the real text-node anchor
        // identifies the same sentence even though its semantic text gains W.
        #expect(sentence.id == "8be6243e46574674bc26edaa08d5d6618e81913f15c5ed75d17a6ad79973a0e2")
        #expect(sentence.source.start.kind == .beforeNode)
        #expect(sentence.source.start.cssSelector == "body > :nth-child(1) > :nth-child(1)")
        #expect(sentence.source.start.textNodeIndex == 0)
        #expect(sentence.words.first?.source.start == sentence.source.start)
        #expect(sentence.identityAnchor.source.start.kind == .text)
        #expect(sentence.identityAnchor.source.start.cssSelector == "body > :nth-child(1)")
        #expect(sentence.identityAnchor.source.start.textNodeIndex == 1)
        #expect(sentence.imageLetters.map(\.character) == ["W"])
        #expect(sentence.imageLetters.map(\.utf16Offset) == [0])
        #expect(sentence.imageLetters.first?.source.end.kind == .afterNode)
    }

    @Test("Element boundaries survive serialization and reject fabricated offsets")
    func boundaryEncoding() throws {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let legacy = #"{"cssSelector":"body","textNodeIndex":0,"utf16Offset":3}"#.data(using: .utf8)!
        let point = try JSONDecoder().decode(DOMTextPoint.self, from: legacy)
        #expect(try encoder.encode(point) == legacy)
        let node = #"{"cssSelector":"body","kind":"beforeNode","textNodeIndex":0,"utf16Offset":0}"#.data(using: .utf8)!
        #expect(try encoder.encode(JSONDecoder().decode(DOMTextPoint.self, from: node)) == node)
        for json in [
            #"{"cssSelector":"body","kind":"beforeNode","textNodeIndex":0,"utf16Offset":1}"#,
            #"{"cssSelector":"body","textNodeIndex":-1,"utf16Offset":0}"#,
            #"{"cssSelector":"body","textNodeIndex":0,"utf16Offset":-1}"#,
        ] {
            #expect(throws: (any Error).self) { try JSONDecoder().decode(DOMTextPoint.self, from: Data(json.utf8)) }
        }
    }

    @Test("The v1 identity recipe retains Swift slash, Unicode and quote escaping")
    func identityEscaping() throws {
        let first = try HTMLSentenceIndexer.index(html: "<p>“A café 🌙.”</p>", href: "Text/café/\"one\".xhtml", fingerprint: "fixture/📕")
        #expect(first.map(\.id) == ["e944cc5a5c312246786095521ebd78d998b62cad2877a6653930e80879af05c1"])
        let second = try HTMLSentenceIndexer.index(html: "<p>Before. The <em>lantern</em> glowed.</p>", href: "Text/a\\b/quoted.xhtml", fingerprint: "fixture")
        #expect(second.map(\.id) == ["8a032d6867e097edcd6f0e89d0d7106eeb7922b9adc1c3ec5c8c4a3bf60b7a26", "b39aed4db24516d3a655f41e22082e350b4e428e7cbc9c2a0949a59c4357f9d8"])
    }

    @Test("Source proof rejects invented image letters, ranges and semantic text")
    func sourceProof() throws {
        let input = "<p>“<span>\n<img alt='W'/></span><!-- gap --><em>HEN</em> a café 🌙 glowed.” Repeat. Repeat.</p>"
        let sentences = try HTMLSentenceIndexer.index(html: input, href: "one.xhtml", fingerprint: "fixture")
        try HTMLSentenceIndexer.verifySourceProof(sentences: sentences, html: input, href: "one.xhtml", fingerprint: "fixture")
        let data = try JSONEncoder().encode(sentences)
        let original = try #require(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        for mutation in 0..<8 {
            var rows = original, row = rows[0]
            switch mutation {
            case 0: row["imageLetters"] = []
            case 1: row["originalText"] = "Invented text."
            case 2:
                var anchor = row["identityAnchor"] as! [String: Any]
                anchor["textSHA256"] = String(repeating: "a", count: 64); row["identityAnchor"] = anchor
            case 3:
                var letters = row["imageLetters"] as! [[String: Any]]
                letters[0]["utf16Offset"] = 0; row["imageLetters"] = letters
            case 4:
                var letters = row["imageLetters"] as! [[String: Any]]
                letters.append(letters[0]); row["imageLetters"] = letters
            case 5:
                var words = row["words"] as! [[String: Any]]
                words.removeFirst(); row["words"] = words
            case 6:
                var words = row["words"] as! [[String: Any]]
                var source = words[0]["source"] as! [String: Any]
                // Real HEN text node, omitting only the image's W.
                source["start"] = ["cssSelector": "body > :nth-child(1) > :nth-child(2)", "textNodeIndex": 0, "utf16Offset": 0]
                words[0]["source"] = source; words[0]["value"] = "hen"; row["words"] = words
            default:
                rows.swapAt(1, 2)
            }
            rows[0] = row
            let changed = try JSONDecoder().decode([IndexedSentence].self, from: JSONSerialization.data(withJSONObject: rows))
            #expect(throws: (any Error).self) {
                try HTMLSentenceIndexer.verifySourceProof(sentences: changed, html: input, href: "one.xhtml", fingerprint: "fixture")
            }
        }
        #expect(throws: (any Error).self) {
            try HTMLSentenceIndexer.verifySourceProof(sentences: sentences, html: input.replacingOccurrences(of: "alt='W'", with: "alt='X'"), href: "one.xhtml", fingerprint: "fixture")
        }
    }

    @Test("Only an adjacent initial image letter joins prose", arguments: [
        ("<p>“ <span>\n<img alt='W'/></span><!-- gap --><em>HEN</em> it glowed.”</p>", "“ \nWHEN it glowed.”"),
        ("<p><img alt='W'/> HEN it glowed.</p>", "HEN it glowed."),
        ("<p><img alt='W'/><br/>HEN it glowed.</p>", "HEN it glowed."),
        ("<p>A <img alt='W'/>HEN it glowed.</p>", "A HEN it glowed."),
        ("<p><img alt='Wonderful'/>HEN it glowed.</p>", "HEN it glowed."),
        ("<p><span hidden><img alt='W'/></span>HEN it glowed.</p>", "HEN it glowed."),
        ("<p><span aria-hidden='true'><img alt='W'/></span>HEN it glowed.</p>", "HEN it glowed."),
        ("<p><img alt='W'/><img alt='X'/>HEN it glowed.</p>", "HEN it glowed."),
        ("<p><img alt='W' data-booksync-image-letter='X'/>HEN it glowed.</p>", "WHEN it glowed."),
        ("<p><img alt='illustration' data-booksync-image-letter='W'/>HEN it glowed.</p>", "HEN it glowed."),
    ])
    func conservativeImageLetters(input: String, expected: String) throws {
        let values = try HTMLSentenceIndexer.index(html: input, href: "one.xhtml", fingerprint: "fixture")
        #expect(values.map(\.originalText) == [expected])
    }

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
