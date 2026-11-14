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

    static func collectBlocks(html: String) throws -> [SourceBlock] {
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
        let registry = try SourceRangeRegistry(blocks: blocks)
        var previousBlock = -1, previousEnd = 0
        for sentence in sentences {
            try Task.checkCancellation()
            let (index, sourceRange) = try registry.range(sentence.source), block = blocks[index]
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
                let (wordBlock, wordRange) = try registry.range(word.source)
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

    static func sentences(in block: SourceBlock, href: String, fingerprint: String) throws -> [IndexedSentence] {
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
    static func normalizedWord(_ value: String) -> String {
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
