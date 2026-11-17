import Foundation

/// Source artifact v2 retains both actual navigation ranges and v1 identity
/// anchors. Stable IDs alone never make a v1 alignment compatible with v2.
public struct SourceIndexSnapshot: Codable, Sendable {
    public struct Sentence: Codable, Sendable {
        public let id: String
        public let href: String
        public let text: String
        public let words: [String]
        public let wordSources: [DOMTextSpan]
        public let source: DOMTextSpan
        public let identityAnchor: SentenceIdentityAnchor
        public let imageLetters: [ImageLetterContribution]
        init(_ value: IndexedSentence) {
            id = value.id; href = value.href; text = value.originalText; words = value.words.map(\.value)
            wordSources = value.words.map(\.source); source = value.source
            identityAnchor = value.identityAnchor; imageLetters = value.imageLetters
        }
        public func indexed() throws -> IndexedSentence {
            guard !id.isEmpty, !href.isEmpty, !words.isEmpty, words.count == wordSources.count else {
                throw PublicationIndexError.invalidSourceRange
            }
            return IndexedSentence(id: id, href: href, originalText: text, source: source,
                words: zip(words, wordSources).map { IndexedWord(value: $0.0, source: $0.1) },
                identityAnchor: identityAnchor, imageLetters: imageLetters)
        }
    }
    public let schema: Int
    public let sourceIndexVersion: Int
    public let sourceIndexSignature: String
    public let bookSHA256: String
    public let indexingSeconds: Double
    public let sentences: [Sentence]

    public static var currentSignature: String { "html-index-\(HTMLSentenceIndexer.schemaVersion)|\(ProcessInfo.processInfo.operatingSystemVersionString)" }

    public init(bookSHA256: String, indexingSeconds: Double, sentences: [IndexedSentence]) {
        schema = 2; sourceIndexVersion = HTMLSentenceIndexer.schemaVersion
        sourceIndexSignature = Self.currentSignature
        self.bookSHA256 = bookSHA256; self.indexingSeconds = indexingSeconds
        self.sentences = sentences.map(Sentence.init)
    }
    public static func isCurrent(schema: Int, version: Int, signature: String) -> Bool {
        schema == 2 && version == HTMLSentenceIndexer.schemaVersion && signature.hasPrefix("html-index-2|") && signature.utf8.count <= 512
    }
}
