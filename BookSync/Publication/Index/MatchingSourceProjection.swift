import Foundation

/// Matching-only input. Rendering and source mapping always use SourceIndexSnapshot.
public struct MatchingSourceProjection: Codable, Sendable {
    public struct Sentence: Codable, Sendable {
        public let id: String
        public let href: String
        public let words: [String]
        init(_ value: IndexedSentence) {
            id = value.id; href = value.href; words = value.words.map(\.value)
        }
    }
    public static let formatKind = "booksync-matching-source"
    public static let formatSchema = 1
    public let kind: String
    public let schema: Int
    public let sourceIndexVersion: Int
    public let sourceIndexSignature: String
    public let bookSHA256: String
    public let indexingSeconds: Double
    public let sentences: [Sentence]

    public init(bookSHA256: String, indexingSeconds: Double, sentences: [IndexedSentence]) throws {
        kind = Self.formatKind; schema = Self.formatSchema
        sourceIndexVersion = HTMLSentenceIndexer.schemaVersion
        sourceIndexSignature = SourceIndexSnapshot.currentSignature
        self.bookSHA256 = bookSHA256; self.indexingSeconds = indexingSeconds
        self.sentences = sentences.map(Sentence.init)
        try validate()
    }
    private enum CodingKeys: String, CodingKey { case kind, schema, sourceIndexVersion, sourceIndexSignature, bookSHA256, indexingSeconds, sentences }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let version = try c.decode(Int.self, forKey: .schema)
        if c.contains(.kind) {
            guard try c.decode(String.self, forKey: .kind) == Self.formatKind, version == Self.formatSchema else {
                throw PublicationIndexError.missingIdentity
            }
        } else {
            guard version == 2 else { throw PublicationIndexError.missingIdentity }
        }
        kind = Self.formatKind; schema = Self.formatSchema
        sourceIndexVersion = try c.decode(Int.self, forKey: .sourceIndexVersion)
        sourceIndexSignature = try c.decode(String.self, forKey: .sourceIndexSignature)
        bookSHA256 = try c.decode(String.self, forKey: .bookSHA256)
        if c.contains(.kind) {
            indexingSeconds = try c.decode(Double.self, forKey: .indexingSeconds)
        } else {
            indexingSeconds = try c.decodeIfPresent(Double.self, forKey: .indexingSeconds) ?? 0
        }
        sentences = try c.decode([Sentence].self, forKey: .sentences)
        try validate()
    }
    private func validate() throws {
        guard SourceIndexSnapshot.isCurrent(schema: 2, version: sourceIndexVersion, signature: sourceIndexSignature),
              bookSHA256.utf8.count == 64, bookSHA256.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
              indexingSeconds.isFinite, indexingSeconds >= 0, !sentences.isEmpty, sentences.count <= 100_000 else {
            throw PublicationIndexError.missingIdentity
        }
        var ids = Set<String>()
        for sentence in sentences {
            guard !sentence.id.isEmpty, sentence.id.utf8.count <= 512, ids.insert(sentence.id).inserted,
                  !sentence.href.isEmpty, !sentence.words.isEmpty,
                  sentence.words.allSatisfy({ word in word.contains(where: { $0.isLetter || $0.isNumber }) }) else { throw PublicationIndexError.missingIdentity }
        }
    }
}
