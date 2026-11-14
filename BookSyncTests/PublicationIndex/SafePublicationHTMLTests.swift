import BookSyncPublication
import Foundation
import SwiftSoup
import Testing

struct SafePublicationHTMLTests {
    @Test("Drop-cap annotation retains the actual image, text nodes and child order")
    func preservesDropCapDOM() throws {
        let original = "<p>“<span>\n<img alt='W' src='letter.svg' style='width:2em'/>\n</span>HEN it glowed.”</p>"
        let document = try SwiftSoup.parse(SafePublicationHTML.sanitize(original))
        let image = try #require(document.select("img").first())
        #expect(try image.attr("src") == "letter.svg")
        #expect(try image.attr("style") == "width:2em")
        #expect(!image.hasAttr("data-booksync-image-letter")) // newline AFTER image prevents joining
        #expect(image.parent()?.getChildNodes().count == 3)
        let adjacent = original.replacingOccurrences(of: "/>\n</span>", with: "/></span>")
        let marked = try SwiftSoup.parse(SafePublicationHTML.sanitize(adjacent))
        #expect(try marked.select("img").first()?.attr("data-booksync-image-letter") == "W")
        #expect(marked.body()?.getChildNodes().count == 1)
        #expect(try HTMLSentenceIndexer.index(html: adjacent, href: "one.xhtml", fingerprint: "fixture") ==
            HTMLSentenceIndexer.index(html: SafePublicationHTML.sanitize(adjacent), href: "one.xhtml", fingerprint: "fixture"))
    }
    @Test("Publication scripts, redirects, frames, and event handlers are removed")
    func removesActiveContent() throws {
        let output = try SafePublicationHTML.sanitize("""
        <html><head><base href="https://example.invalid"/><meta http-equiv="refresh" content="0;url=https://example.invalid"/></head>
        <body onload="bad()"><script>bad()</script><iframe src="https://example.invalid"></iframe><p onclick="bad()">A <em>quiet</em> passage.</p></body></html>
        """)
        let document = try SwiftSoup.parse(output)
        #expect(try document.select("script, iframe, base, meta[http-equiv=refresh]").first() == nil)
        #expect(document.body()?.hasAttr("onload") == false)
        #expect(try document.select("p").first()?.hasAttr("onclick") == false)
        #expect(try document.select("p").first()?.text() == "A quiet passage.")
        #expect(try document.select("meta[http-equiv=Content-Security-Policy]").first() != nil)
    }

    @Test("Sanitization preserves source text and DOM text-node addresses across serialization")
    func preservesAddresses() throws {
        let original = "<html><body><p>A 🌙 café. The <em>lantern</em> glowed. Repeat. Repeat.</p></body></html>"
        let sanitized = try SafePublicationHTML.sanitize(original)
        let before = try HTMLSentenceIndexer.index(html: original, href: "one.xhtml", fingerprint: "fixture")
        let after = try HTMLSentenceIndexer.index(html: sanitized, href: "one.xhtml", fingerprint: "fixture")
        #expect(before.count == 4)
        #expect(before == after)
    }

    @Test("Transformed XHTML remains valid XML with nonbreaking spaces and accents")
    func validXHTML() throws {
        let output = try SafePublicationHTML.sanitize("<html xmlns=\"http://www.w3.org/1999/xhtml\"><head></head><body><p>A&#160;café &amp; light.</p></body></html>")
        let parser = XMLParser(data: Data(output.utf8))
        parser.shouldResolveExternalEntities = false
        #expect(parser.parse())
        let sentences = try HTMLSentenceIndexer.index(html: output, href: "one.xhtml", fingerprint: "fixture")
        #expect(sentences.first?.originalText == "A\u{a0}café & light.")
    }

    @Test("Canonical line endings match XML renderer character offsets", arguments: [
        "<p>First.\r\nSecond.</p>", "<p>First.&#13;&#10;Second.</p>",
    ])
    func canonicalLineEndings(input: String) throws {
        let output = try SafePublicationHTML.sanitize(input)
        let sentences = try HTMLSentenceIndexer.index(html: output, href: "one.xhtml", fingerprint: "fixture")
        #expect(sentences.last?.originalText == "Second.")
        #expect(sentences.last?.source.start.utf16Offset == 7)
    }
}
