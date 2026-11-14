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
    public static let schemaVersion = 2
    public static let identityVersion = 1
    static let maximumHTMLBytes = 4 * 1024 * 1024

    public static func index(html: String, href: String, fingerprint: String) throws -> [IndexedSentence] {
        guard !href.isEmpty, !fingerprint.isEmpty else { throw PublicationIndexError.missingIdentity }
        let blocks = try collectBlocks(html: html)
        let result = try blocks.flatMap { block in
            try sentences(in: block, href: href, fingerprint: fingerprint)
        }
        guard Set(result.map(\.id)).count == result.count else { throw PublicationIndexError.invalidSourceRange }
        return result
    }

    private static func collectBlocks(html: String) throws -> [SourceBlock] {
        guard html.utf8.count <= maximumHTMLBytes else { throw PublicationIndexError.resourceTooLarge }
        let document = try SwiftSoup.parse(html)
        try DropCapImagePolicy.prepare(document)
        guard let body = document.body() else { return [] }
        let collector = BlockCollector()
        try collector.walk(body, selector: "body", parentSelector: "html", childIndex: 0, depth: 0)
        collector.flush()
        return collector.blocks
    }

    /// Reconstructs semantic/identity projections from actual canonical resource
    /// nodes without rerunning sentence segmentation on a different OS version.
    public static func verifySourceProof(sentences: [IndexedSentence], html: String, href: String, fingerprint: String) throws {
        guard !href.isEmpty, !fingerprint.isEmpty else { throw PublicationIndexError.missingIdentity }
        guard sentences.count <= 100_000, Set(sentences.map(\.id)).count == sentences.count else {
            throw PublicationIndexError.invalidSourceRange
        }
        let blocks = try collectBlocks(html: html)
        var nodes: [NodeAddress: (Int, SourceRun)] = [:]
        for (index, block) in blocks.enumerated() {
            for run in block.semantic.runs where !run.isVirtual {
                guard nodes.updateValue((index, run), forKey: NodeAddress(run.parentSelector, run.childIndex)) == nil else {
                    throw PublicationIndexError.invalidSourceRange
                }
            }
        }
        func range(_ span: DOMTextSpan) throws -> (Int, NSRange) {
            guard let (a, first) = nodes[NodeAddress(span.start.cssSelector, span.start.textNodeIndex)],
                  let (b, last) = nodes[NodeAddress(span.end.cssSelector, span.end.textNodeIndex)], a == b else {
                throw PublicationIndexError.invalidSourceRange
            }
            let lower = try first.offset(for: span.start), upper = try last.offset(for: span.end)
            guard upper > lower else { throw PublicationIndexError.invalidSourceRange }
            let range = NSRange(location: lower, length: upper - lower)
            guard Range(range, in: blocks[a].text) != nil,
                  try blocks[a].span(for: range) == span else { throw PublicationIndexError.invalidSourceRange }
            return (a, range)
        }
        var previousBlock = -1, previousEnd = 0
        for sentence in sentences {
            try Task.checkCancellation()
            let (index, sourceRange) = try range(sentence.source), block = blocks[index]
            guard index > previousBlock || (index == previousBlock && sourceRange.location >= previousEnd),
                  sentence.href == href,
                  block.semantic.utf16Text.substring(with: sourceRange) == sentence.originalText,
                  try block.identityAnchor(for: sourceRange) == sentence.identityAnchor,
                  try block.imageLetters(in: sourceRange) == sentence.imageLetters,
                  try identity(fingerprint: fingerprint, href: href, source: sentence.identityAnchor.source) == sentence.id,
                  !sentence.words.isEmpty else { throw PublicationIndexError.invalidSourceRange }
            previousBlock = index; previousEnd = NSMaxRange(sourceRange)
            func hasLexicalText(_ lower: Int, _ upper: Int) -> Bool {
                block.semantic.utf16Text.substring(with: NSRange(location: lower, length: upper - lower))
                    .unicodeScalars.contains(where: CharacterSet.alphanumerics.contains)
            }
            var end = sourceRange.location
            for word in sentence.words {
                let (wordBlock, wordRange) = try range(word.source)
                guard wordBlock == index, wordRange.location >= end, NSMaxRange(wordRange) <= NSMaxRange(sourceRange),
                      !hasLexicalText(end, wordRange.location),
                      normalizedWord(block.semantic.utf16Text.substring(with: wordRange)) == word.value else {
                    throw PublicationIndexError.invalidSourceRange
                }
                end = NSMaxRange(wordRange)
            }
            guard !hasLexicalText(end, NSMaxRange(sourceRange)) else { throw PublicationIndexError.invalidSourceRange }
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
            let anchor = try block.identityAnchor(for: nsRange)
            return IndexedSentence(id: try identity(fingerprint: fingerprint, href: href, source: anchor.source),
                href: href, originalText: text, source: source, words: words, identityAnchor: anchor,
                imageLetters: try block.imageLetters(in: nsRange))
        }
    }

    private static func words(in text: String, sourceOffset: Int, block: SourceBlock) throws -> [IndexedWord] {
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.setLanguage(.english)
        tokenizer.string = text
        return try tokenizer.tokens(for: text.startIndex..<text.endIndex).compactMap { range in
            let original = String(text[range])
            guard original.unicodeScalars.contains(where: CharacterSet.alphanumerics.contains) else { return nil }
            let value = normalizedWord(original)
            var nsRange = NSRange(range, in: text)
            nsRange.location += sourceOffset
            return IndexedWord(value: value, source: try block.span(for: nsRange))
        }
    }

    /// Exact v1 Swift JSON recipe, including its nested source JSON string.
    public static func identity(fingerprint: String, href: String, source: DOMTextSpan) throws -> String {
        guard source.start.kind == .text, source.end.kind == .text else { throw PublicationIndexError.invalidSourceRange }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let parts = ["v\(identityVersion)", fingerprint, href, String(decoding: try encoder.encode(source), as: UTF8.self)]
        return digest(try encoder.encode(parts))
    }

    static func digest(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
    private static func normalizedWord(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
            locale: Locale(identifier: "en_US_POSIX")).replacingOccurrences(of: "’", with: "'")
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
    let isImage: Bool

    func offset(for point: DOMTextPoint) throws -> Int {
        guard point.utf16Offset >= 0 else { throw PublicationIndexError.invalidSourceRange }
        if isImage {
            guard point.utf16Offset == 0, point.kind != .text else { throw PublicationIndexError.invalidSourceRange }
            return lower + (point.kind == .afterNode ? length : 0)
        }
        guard point.kind == .text, point.utf16Offset <= length else { throw PublicationIndexError.invalidSourceRange }
        return lower + point.utf16Offset
    }
}

private struct NodeAddress: Hashable {
    let selector: String
    let index: Int
    init(_ selector: String, _ index: Int) { self.selector = selector; self.index = index }
}

private struct SourceProjection {
    var text = ""
    var runs: [SourceRun] = []
    // Bridge once after collection, rather than once per sentence/word.
    var utf16Text: NSString = ""
    private var length = 0

    mutating func append(_ text: String, selector: String, childIndex: Int, virtual: Bool = false, image: Bool = false) {
        let start = length
        self.text += text
        let added = text.utf16.count
        length += added
        runs.append(SourceRun(lower: start, length: added,
                              parentSelector: selector, childIndex: childIndex, isVirtual: virtual, isImage: image))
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
                                utf16Offset: start.isImage ? 0 : max(0, range.location - start.lower),
                                kind: start.isImage ? .beforeNode : .text),
            end: DOMTextPoint(cssSelector: end.parentSelector, textNodeIndex: end.childIndex,
                              utf16Offset: end.isImage ? 0 : min(end.length, upper - end.lower),
                              kind: end.isImage ? .afterNode : .text)
        )
    }
}

private struct SourceBlock {
    var semantic = SourceProjection()
    var legacy = SourceProjection()
    var text: String { semantic.text }
    private var images: [SourceRun] = []

    mutating func finish() {
        semantic.utf16Text = semantic.text as NSString
        legacy.utf16Text = legacy.text as NSString
    }

    mutating func append(_ text: String, selector: String, childIndex: Int, virtual: Bool = false, image: Bool = false) {
        semantic.append(text, selector: selector, childIndex: childIndex, virtual: virtual, image: image)
        if image, let run = semantic.runs.last { images.append(run) }
        if !image { legacy.append(text, selector: selector, childIndex: childIndex, virtual: virtual) }
    }
    func span(for range: NSRange) throws -> DOMTextSpan { try semantic.span(for: range) }
    func imageLetters(in range: NSRange) throws -> [ImageLetterContribution] {
        try images[imageCount(before: range.location)..<imageCount(before: NSMaxRange(range))].map {
            let piece = NSRange(location: $0.lower, length: $0.length)
            return ImageLetterContribution(character: semantic.utf16Text.substring(with: piece),
                utf16Offset: $0.lower - range.location, source: try semantic.span(for: piece))
        }
    }
    private func imageCount(before offset: Int) -> Int {
        var low = 0, high = images.count
        while low < high {
            let mid = (low + high) / 2
            if images[mid].lower < offset { low = mid + 1 } else { high = mid }
        }
        return low
    }
    func identityAnchor(for range: NSRange) throws -> SentenceIdentityAnchor {
        func legacyOffset(_ offset: Int) -> Int {
            // Qualified alternatives are exactly one ASCII UTF-16 code unit.
            offset - imageCount(before: offset)
        }
        let lower = legacyOffset(range.location), upper = legacyOffset(NSMaxRange(range))
        let slice = legacy.utf16Text.substring(with: NSRange(location: lower, length: upper - lower))
        guard let first = slice.firstIndex(where: { !$0.isWhitespace }),
              let last = slice.lastIndex(where: { !$0.isWhitespace }) else { throw PublicationIndexError.invalidSourceRange }
        var trimmed = NSRange(first..<slice.index(after: last), in: slice)
        let text = (slice as NSString).substring(with: trimmed)
        trimmed.location += lower
        return SentenceIdentityAnchor(version: HTMLSentenceIndexer.identityVersion, source: try legacy.span(for: trimmed),
            textSHA256: HTMLSentenceIndexer.digest(Data(text.utf8)))
    }
}

private final class BlockCollector {
    var blocks: [SourceBlock] = []
    private var current = SourceBlock()
    private var nodeCount = 0

    func flush() {
        if current.text.contains(where: { !$0.isWhitespace }) { current.finish(); blocks.append(current) }
        current = SourceBlock()
    }

    func walk(_ node: Node, selector: String, parentSelector: String, childIndex: Int, depth: Int) throws {
        nodeCount += 1
        guard depth < 128, nodeCount <= 100_000 else { throw PublicationIndexError.tooComplex }
        if let text = node as? TextNode {
            current.append(text.getWholeText(), selector: selector, childIndex: childIndex)
            return
        }
        guard let element = node as? Element else { return }
        let tag = element.tagNameNormal()
        guard try !DropCapImagePolicy.excluded(element) else { return }
        let block = PublicationTextPolicy.blockTags.contains(tag)
        if block { flush() }
        if tag == "br" {
            current.append("\n", selector: selector, childIndex: childIndex, virtual: true)
        }
        if tag == "img", element.hasAttr(DropCapImagePolicy.attribute) {
            current.append(try element.attr(DropCapImagePolicy.attribute), selector: parentSelector, childIndex: childIndex, image: true)
        }
        var elementIndex = 0
        for (index, child) in element.getChildNodes().enumerated() {
            if child is Element {
                elementIndex += 1
                try walk(child, selector: "\(selector) > :nth-child(\(elementIndex))", parentSelector: selector, childIndex: index, depth: depth + 1)
            } else {
                try walk(child, selector: selector, parentSelector: selector, childIndex: index, depth: depth + 1)
            }
        }
        if block { flush() }
    }
}
