import CryptoKit
import Foundation
import NaturalLanguage
import SwiftSoup

public enum PublicationIndexError: Error {
    case resourceTooLarge
    case tooComplex
    case missingIdentity
    case invalidSourceRange
}

public enum HTMLSentenceIndexer {
    public static let schemaVersion = 1
    static let maximumHTMLBytes = 4 * 1024 * 1024

    public static func index(html: String, href: String, fingerprint: String) throws -> [IndexedSentence] {
        guard !href.isEmpty, !fingerprint.isEmpty else { throw PublicationIndexError.missingIdentity }
        guard html.utf8.count <= maximumHTMLBytes else { throw PublicationIndexError.resourceTooLarge }
        let document = try SwiftSoup.parse(html)
        guard let body = document.body() else { return [] }
        let collector = BlockCollector()
        try collector.walk(body, selector: "body", childIndex: 0, depth: 0)
        collector.flush()
        return try collector.blocks.flatMap { block in
            try sentences(in: block, href: href, fingerprint: fingerprint)
        }
    }

    private static func sentences(in block: SourceBlock, href: String, fingerprint: String) throws -> [IndexedSentence] {
        // NLTokenizer treats newlines as sentence boundaries. EPUB source line
        // wrapping is formatting, so segment coalesced whitespace and map its
        // UTF-16 boundaries back to the untouched source text.
        let segmentation = SegmentationText(original: block.text)
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.setLanguage(.english)
        tokenizer.string = segmentation.text
        return try tokenizer.tokens(for: segmentation.text.startIndex..<segmentation.text.endIndex).compactMap { rawRange in
            let untrimmed = segmentation.text[rawRange]
            guard let first = untrimmed.firstIndex(where: { !$0.isWhitespace }),
                  let last = untrimmed.lastIndex(where: { !$0.isWhitespace }) else { return nil }
            let normalizedRange = NSRange(first..<segmentation.text.index(after: last), in: segmentation.text)
            let start = segmentation.originalOffsets[normalizedRange.location]
            let end = segmentation.originalOffsets[normalizedRange.location + normalizedRange.length]
            let nsRange = NSRange(location: start, length: end - start)
            guard let range = Range(nsRange, in: block.text) else { throw PublicationIndexError.invalidSourceRange }
            let text = String(block.text[range])
            let source = try block.span(for: nsRange)
            let words = try words(in: text, sourceOffset: nsRange.location, block: block)
            guard !words.isEmpty else { return nil }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let identity = ["v\(schemaVersion)", fingerprint, href,
                            String(decoding: try encoder.encode(source), as: UTF8.self)]
            let digest = SHA256.hash(data: try encoder.encode(identity))
            let id = digest.map { String(format: "%02x", $0) }.joined()
            return IndexedSentence(id: id, href: href, originalText: text, source: source, words: words)
        }
    }

    private static func words(in text: String, sourceOffset: Int, block: SourceBlock) throws -> [IndexedWord] {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.setLanguage(.english)
        tokenizer.string = text
        return try tokenizer.tokens(for: text.startIndex..<text.endIndex).compactMap { range in
            let original = String(text[range])
            guard original.unicodeScalars.contains(where: CharacterSet.alphanumerics.contains) else { return nil }
            let value = original.folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                locale: Locale(identifier: "en_US_POSIX")
            ).replacingOccurrences(of: "’", with: "'")
            var nsRange = NSRange(range, in: text)
            nsRange.location += sourceOffset
            return IndexedWord(value: value, source: try block.span(for: nsRange))
        }
    }
}

private struct SegmentationText {
    var text = ""
    var originalOffsets = [0]

    init(original: String) {
        var offset = 0
        var previousWasSpace = false
        for character in original {
            let length = character.utf16.count
            if character.isWhitespace {
                if previousWasSpace {
                    originalOffsets[originalOffsets.count - 1] = offset + length
                } else {
                    text.append(" ")
                    originalOffsets.append(offset + length)
                }
                previousWasSpace = true
            } else {
                text.append(character)
                originalOffsets.append(contentsOf: (1...length).map { offset + $0 })
                previousWasSpace = false
            }
            offset += length
        }
    }
}

private struct SourceRun {
    let lower: Int
    let length: Int
    let parentSelector: String
    let childIndex: Int
    let isVirtual: Bool
}

private struct SourceBlock {
    var text = ""
    var runs: [SourceRun] = []
    private var length = 0

    mutating func append(_ text: String, selector: String, childIndex: Int, virtual: Bool = false) {
        let start = length
        self.text += text
        let added = text.utf16.count
        length += added
        runs.append(SourceRun(lower: start, length: added,
                              parentSelector: selector, childIndex: childIndex, isVirtual: virtual))
    }

    func span(for range: NSRange) throws -> DOMTextSpan {
        let upper = range.location + range.length
        // Start boundaries prefer the following node; end boundaries prefer the
        // preceding node. <br> separators have no text node and are skipped.
        guard range.location >= 0, range.length > 0, upper <= length else {
            throw PublicationIndexError.invalidSourceRange
        }
        var lo = 0, hi = runs.count
        while lo < hi {
            let middle = (lo + hi) / 2
            if runs[middle].lower + runs[middle].length <= range.location { lo = middle + 1 } else { hi = middle }
        }
        var first = lo
        while first < runs.count, runs[first].isVirtual { first += 1 }
        lo = 0; hi = runs.count
        while lo < hi {
            let middle = (lo + hi) / 2
            if runs[middle].lower < upper { lo = middle + 1 } else { hi = middle }
        }
        var last = lo - 1
        while last >= 0, runs[last].isVirtual { last -= 1 }
        guard first <= last, first < runs.count, last >= 0 else { throw PublicationIndexError.invalidSourceRange }
        let start = runs[first], end = runs[last]
        return DOMTextSpan(
            start: DOMTextPoint(cssSelector: start.parentSelector, textNodeIndex: start.childIndex,
                                utf16Offset: max(0, range.location - start.lower)),
            end: DOMTextPoint(cssSelector: end.parentSelector, textNodeIndex: end.childIndex,
                              utf16Offset: min(end.length, upper - end.lower))
        )
    }
}

private final class BlockCollector {
    private static let skipped = Set(PublicationTextPolicy.excludedTags)
    private static let blockTags: Set<String> = [
        "body", "p", "div", "section", "article", "h1", "h2", "h3", "h4", "h5", "h6",
        "li", "blockquote", "pre", "dt", "dd", "figcaption", "td", "th",
    ]
    var blocks: [SourceBlock] = []
    private var current = SourceBlock()
    private var nodeCount = 0

    func flush() {
        if current.text.contains(where: { !$0.isWhitespace }) { blocks.append(current) }
        current = SourceBlock()
    }

    func walk(_ node: Node, selector: String, childIndex: Int, depth: Int) throws {
        nodeCount += 1
        guard depth < 128, nodeCount <= 100_000 else { throw PublicationIndexError.tooComplex }
        if let text = node as? TextNode {
            current.append(text.getWholeText(), selector: selector, childIndex: childIndex)
            return
        }
        guard let element = node as? Element else { return }
        let tag = element.tagNameNormal()
        guard !Self.skipped.contains(tag), !element.hasAttr("hidden"),
              try element.attr("aria-hidden").lowercased() != "true" else { return }
        let types = try element.attr("epub:type").split(whereSeparator: \.isWhitespace)
        guard !types.contains(where: { PublicationTextPolicy.excludedEPUBTypes.contains(String($0)) }) else { return }
        let block = Self.blockTags.contains(tag)
        if block { flush() }
        if tag == "br" {
            current.append("\n", selector: selector, childIndex: childIndex, virtual: true)
        }
        var elementIndex = 0
        for (index, child) in element.getChildNodes().enumerated() {
            if child is Element {
                elementIndex += 1
                try walk(child, selector: "\(selector) > :nth-child(\(elementIndex))", childIndex: index, depth: depth + 1)
            } else {
                try walk(child, selector: selector, childIndex: index, depth: depth + 1)
            }
        }
        if block { flush() }
    }
}
