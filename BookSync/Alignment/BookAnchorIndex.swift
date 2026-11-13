import BookSyncPublication
import Foundation

public struct AlignmentSentence: Equatable, Sendable {
    public let id: String
    public let chapter: String
    public let words: [String]
    public init(id: String, chapter: String, words: [String]) {
        self.id = id; self.chapter = chapter; self.words = words.flatMap(MatchingTokens.words)
    }
    public init(_ indexed: IndexedSentence) {
        self.init(id: indexed.id, chapter: indexed.href, words: indexed.words.map(\.value))
    }
}

public struct TextAnchor: Equatable, Sendable {
    public let bookOffset: Int
    public let audioOffset: Int
    public let length: Int
}

public struct BookAnchorIndex: Sendable {
    public static let anchorLength = 5
    public let sentences: [AlignmentSentence]
    public let tokens: [String]
    private let owners: [Int]
    private let unique: [UInt64: Int]

    public init(sentences: [AlignmentSentence], maximumTokens: Int = 1_000_000) throws {
        guard (1...1_000_000).contains(maximumTokens), sentences.count <= 100_000 else { throw AlignmentError.resourceLimit }
        var ids = Set<String>(), tokens: [String] = [], owners: [Int] = []
        for (index, sentence) in sentences.enumerated() {
            guard !sentence.id.isEmpty, sentence.id.utf8.count <= 512, !sentence.chapter.isEmpty,
                  ids.insert(sentence.id).inserted, !sentence.words.isEmpty else { throw AlignmentError.invalidInput }
            guard sentence.words.count <= maximumTokens - tokens.count,
                  sentence.words.allSatisfy({ $0.utf8.count <= 128 }) else { throw AlignmentError.resourceLimit }
            tokens += sentence.words
            owners += repeatElement(index, count: sentence.words.count)
        }
        var unique: [UInt64: Int] = [:]
        if tokens.count >= Self.anchorLength {
            for offset in 0...(tokens.count - Self.anchorLength) {
                let hash = Self.hash(tokens[offset..<(offset + Self.anchorLength)])
                unique[hash] = unique[hash] == nil ? offset : -1
            }
        }
        self.sentences = sentences; self.tokens = tokens; self.owners = owners; self.unique = unique
    }

    public func sentenceID(atToken index: Int) -> String? {
        guard owners.indices.contains(index) else { return nil }
        return sentences[owners[index]].id
    }

    public func uniqueAnchors(in audio: [MatchingAudioToken]) throws -> [TextAnchor] {
        guard audio.count <= MatchingTokens.maximumAudioTokens else { throw AlignmentError.resourceLimit }
        guard audio.count >= Self.anchorLength else { return [] }
        var result: [TextAnchor] = []
        for offset in 0...(audio.count - Self.anchorLength) {
            let words = audio[offset..<(offset + Self.anchorLength)].map(\.value)
            guard let book = unique[Self.hash(words[...])], book >= 0,
                  tokens[book..<(book + Self.anchorLength)].elementsEqual(words) else { continue }
            result.append(TextAnchor(bookOffset: book, audioOffset: offset, length: Self.anchorLength))
        }
        return result
    }

    /// Hash collisions can suppress an anchor, but full-token verification prevents false matches.
    private static func hash(_ words: ArraySlice<String>) -> UInt64 {
        var value: UInt64 = 14_695_981_039_346_656_037
        for word in words {
            for byte in word.utf8 { value = (value ^ UInt64(byte)) &* 1_099_511_628_211 }
            value = (value ^ 255) &* 1_099_511_628_211
        }
        return value
    }
}
