import Foundation

public struct LegacyWordSubdivision: Codable, Equatable, Sendable {
    public let nativeWordOrdinal: Int
    public let originalWordOrdinal: Int
    public let nativeWord: IndexedWord
    public let originalWords: [IndexedWord]
    public let apostrophe: DOMTextSpan
}

public struct LegacyWordProjectionProof: Codable, Equatable, Sendable {
    public let sentenceID: String
    public let nativeWords: [String]
    public let originalWords: [String]
    public let nativeWordsSHA256: String
    public let originalWordsSHA256: String
    public let subdivisions: [LegacyWordSubdivision]
}

enum SourceWordSequence {
    /// UInt64BE count, followed by UInt64BE UTF-8 length + bytes for every word.
    static func digest(_ words: [String]) -> String {
        var data = Data()
        func append(_ value: Int) {
            var big = UInt64(value).bigEndian
            withUnsafeBytes(of: &big) { data.append(contentsOf: $0) }
        }
        append(words.count)
        for word in words { append(word.utf8.count); data.append(contentsOf: word.utf8) }
        return HTMLSentenceIndexer.digest(data)
    }
}

enum LegacyWordProjection {
    static func verify(sentenceID: String, original: [String], native: [IndexedWord],
                       registry: SourceRangeRegistry) throws -> LegacyWordProjectionProof? {
        guard !original.isEmpty, !native.isEmpty else { throw SourceLineageError.wordProjectionMismatch }
        var cursor = 0, splits: [LegacyWordSubdivision] = []
        for (ordinal, word) in native.enumerated() {
            try Task.checkCancellation()
            let (block, range) = try registry.range(word.source)
            let source = registry.blocks[block]
            let raw = source.semantic.utf16Text.substring(with: range)
            guard HTMLSentenceIndexer.normalizedWord(raw) == word.value, cursor < original.count,
                  !raw.contains(where: \.isWhitespace), raw.unicodeScalars.contains(where: CharacterSet.alphanumerics.contains) else {
                throw SourceLineageError.wordProjectionMismatch
            }
            if original[cursor] == word.value { cursor += 1; continue }
            let quotes = raw.indices.filter { raw[$0] == "'" || raw[$0] == "’" }
            guard quotes.count == 1, let quote = quotes.first, quote > raw.startIndex,
                  raw.index(after: quote) < raw.endIndex, cursor + 1 < original.count else {
                throw SourceLineageError.wordProjectionMismatch
            }
            let left = raw.startIndex..<quote, right = raw.index(after: quote)..<raw.endIndex
            let pieces = [raw[left], raw[right]]
            guard pieces.allSatisfy({ piece in
                piece.unicodeScalars.contains(where: CharacterSet.alphanumerics.contains) &&
                piece.unicodeScalars.allSatisfy { CharacterSet.alphanumerics.contains($0) || CharacterSet.nonBaseCharacters.contains($0) }
            }) else { throw SourceLineageError.wordProjectionMismatch }
            let values = [HTMLSentenceIndexer.normalizedWord(String(raw[left])), HTMLSentenceIndexer.normalizedWord(String(raw[right]))]
            guard values == Array(original[cursor...cursor + 1]) else { throw SourceLineageError.wordProjectionMismatch }
            func span(_ local: Range<String.Index>) throws -> DOMTextSpan {
                var mapped = NSRange(local, in: raw); mapped.location += range.location
                return try source.span(for: mapped)
            }
            splits.append(LegacyWordSubdivision(nativeWordOrdinal: ordinal, originalWordOrdinal: cursor, nativeWord: word,
                originalWords: [IndexedWord(value: values[0], source: try span(left)), IndexedWord(value: values[1], source: try span(right))],
                apostrophe: try span(quote..<raw.index(after: quote))))
            cursor += 2
        }
        guard cursor == original.count else { throw SourceLineageError.wordProjectionMismatch }
        guard !splits.isEmpty else { return nil }
        let values = native.map(\.value)
        return LegacyWordProjectionProof(sentenceID: sentenceID, nativeWords: values, originalWords: original,
            nativeWordsSHA256: SourceWordSequence.digest(values), originalWordsSHA256: SourceWordSequence.digest(original), subdivisions: splits)
    }
}
