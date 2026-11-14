import Foundation

public enum SourceLineageError: Int, Error, CustomNSError {
    case legacyIndexMismatch = 7101
    case semanticIndexMismatch = 7102
    case wordProjectionMismatch = 7103
    public static var errorDomain: String { "BookSync.SourceLineage" }
    public var errorCode: Int { rawValue }
}

/// Original compact v1 exports have no locators. Reconstruct their complete
/// partition and exact ID/text/word sequence before using any derived locator.
public struct LegacySourceSentence: Codable, Equatable, Sendable {
    public let id: String
    public let href: String
    public let text: String
    public let words: [String]
    init(_ value: IndexedSentence) {
        id = value.id; href = value.href; text = value.originalText; words = value.words.map(\.value)
    }
}

public struct SourcePartitionLineage: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case unchangedPartition, mergedPartition }
    public let kind: Kind
    public let href: String
    public let blockOrdinal: Int
    public let legacyLower: Int
    public let legacyUpper: Int
    public let originalSentenceIDs: [String]
    public let originalSources: [DOMTextSpan]
    public let originalTextSHA256: [String]
    public let originalWordsSHA256: [String]
    public let nativeWordsSHA256: [String]
    public let wordProjectionChanges: [LegacyWordProjectionProof]
    public let currentSentenceID: String
    public let currentIdentitySource: DOMTextSpan
    public let currentActualSource: DOMTextSpan
    public let currentTextSHA256: String
}

public enum SourceLineageVerifier {
    public static func verify(original: [LegacySourceSentence], current: [IndexedSentence],
                              html: String, href: String, fingerprint: String) throws -> [SourcePartitionLineage] {
        guard !href.isEmpty, !fingerprint.isEmpty else { throw PublicationIndexError.missingIdentity }
        guard original.count <= 100_000, current.count <= 100_000,
              original.reduce(0, { $0 + $1.words.count }) <= 1_000_000,
              current.reduce(0, { $0 + $1.words.count }) <= 1_000_000,
              Set(original.map(\.id)).count == original.count,
              Set(current.map(\.id)).count == current.count else { throw PublicationIndexError.tooComplex }
        let blocks = try HTMLSentenceIndexer.collectBlocks(html: html)
        let legacyBlocks = blocks.map(\.textOnly)
        var reconstructed: [IndexedSentence] = [], semantic: [IndexedSentence] = []
        for (block, legacy) in zip(blocks, legacyBlocks) {
            try Task.checkCancellation()
            reconstructed += try HTMLSentenceIndexer.sentences(in: legacy, href: href, fingerprint: fingerprint)
            semantic += try HTMLSentenceIndexer.sentences(in: block, href: href, fingerprint: fingerprint)
        }
        guard original.count == reconstructed.count,
              zip(original, reconstructed).allSatisfy({ $0.id == $1.id && $0.href == $1.href && $0.text == $1.originalText }) else {
            throw SourceLineageError.legacyIndexMismatch
        }
        guard current == semantic else { throw SourceLineageError.semanticIndexMismatch }
        let registry = try SourceRangeRegistry(blocks: legacyBlocks)
        let wordProofs = try zip(original, reconstructed).map {
            try LegacyWordProjection.verify(sentenceID: $0.id, original: $0.words, native: $1.words, registry: registry)
        }
        let oldRanges = try reconstructed.map { try registry.range($0.source) }
        var cursor = 0, result: [SourcePartitionLineage] = []
        for sentence in current {
            try Task.checkCancellation()
            let (block, range) = try registry.range(sentence.identityAnchor.source)
            let first = cursor
            var end = range.location
            while cursor < oldRanges.count, oldRanges[cursor].0 == block,
                  oldRanges[cursor].1.location < NSMaxRange(range) {
                let old = oldRanges[cursor].1
                guard old.location >= end, NSMaxRange(old) <= NSMaxRange(range),
                      legacyBlocks[block].semantic.utf16Text.substring(with: NSRange(location: end, length: old.location - end))
                        .allSatisfy(\.isWhitespace) else { throw PublicationIndexError.invalidSourceRange }
                end = NSMaxRange(old); cursor += 1
            }
            guard cursor > first, oldRanges[first].1.location == range.location, end == NSMaxRange(range) else {
                throw PublicationIndexError.invalidSourceRange
            }
            let parts = reconstructed[first..<cursor], merged = cursor - first > 1
            if merged {
                guard !sentence.imageLetters.isEmpty else { throw PublicationIndexError.invalidSourceRange }
            } else {
                guard parts.first?.id == sentence.id, parts.first?.source == sentence.identityAnchor.source else {
                    throw PublicationIndexError.invalidSourceRange
                }
            }
            result.append(SourcePartitionLineage(kind: merged ? .mergedPartition : .unchangedPartition, href: href,
                blockOrdinal: block, legacyLower: range.location, legacyUpper: NSMaxRange(range),
                originalSentenceIDs: parts.map(\.id), originalSources: parts.map(\.source),
                originalTextSHA256: parts.map { HTMLSentenceIndexer.digest(Data($0.originalText.utf8)) },
                originalWordsSHA256: original[first..<cursor].map { SourceWordSequence.digest($0.words) },
                nativeWordsSHA256: parts.map { SourceWordSequence.digest($0.words.map(\.value)) },
                wordProjectionChanges: wordProofs[first..<cursor].compactMap { $0 },
                currentSentenceID: sentence.id, currentIdentitySource: sentence.identityAnchor.source,
                currentActualSource: sentence.source, currentTextSHA256: HTMLSentenceIndexer.digest(Data(sentence.originalText.utf8))))
        }
        guard cursor == reconstructed.count else { throw PublicationIndexError.invalidSourceRange }
        return result
    }
}
