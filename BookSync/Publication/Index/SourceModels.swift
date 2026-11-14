import Foundation

/// Shared by extraction and the WebKit range verifier so both project the same
/// semantic text from a DOM subtree.
public enum PublicationTextPolicy {
    public static let excludedTags = [
        "script", "style", "template", "noscript", "nav", "svg", "math", "audio", "video", "iframe", "object",
    ]
    public static let excludedEPUBTypes = ["footnote", "endnote"]
    public static let blockTags: Set<String> = [
        "body", "p", "div", "section", "article", "h1", "h2", "h3", "h4", "h5", "h6",
        "li", "blockquote", "pre", "dt", "dd", "figcaption", "td", "th",
    ]
}

public enum DOMPointKind: String, Codable, Hashable, Sendable { case text, beforeNode, afterNode }

/// Text offsets are UTF-16. Node boundaries have offset zero and address a real
/// child of cssSelector; textNodeIndex always indexes parent.childNodes.
public struct DOMTextPoint: Codable, Hashable, Sendable {
    public let cssSelector: String
    public let textNodeIndex: Int
    public let utf16Offset: Int
    public let kind: DOMPointKind

    init(cssSelector: String, textNodeIndex: Int, utf16Offset: Int, kind: DOMPointKind = .text) {
        self.cssSelector = cssSelector; self.textNodeIndex = textNodeIndex
        self.utf16Offset = utf16Offset; self.kind = kind
    }
    private enum CodingKeys: String, CodingKey { case cssSelector, textNodeIndex, utf16Offset, kind }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let selector = try c.decode(String.self, forKey: .cssSelector)
        let index = try c.decode(Int.self, forKey: .textNodeIndex)
        let offset = try c.decode(Int.self, forKey: .utf16Offset)
        let kind = try c.decodeIfPresent(DOMPointKind.self, forKey: .kind) ?? .text
        guard !selector.isEmpty, index >= 0, offset >= 0, kind == .text || offset == 0 else {
            throw PublicationIndexError.invalidSourceRange
        }
        self.init(cssSelector: selector, textNodeIndex: index, utf16Offset: offset, kind: kind)
    }
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(cssSelector, forKey: .cssSelector)
        try c.encode(textNodeIndex, forKey: .textNodeIndex)
        try c.encode(utf16Offset, forKey: .utf16Offset)
        // The v1 identity hashes this exact text-point representation.
        if kind != .text { try c.encode(kind, forKey: .kind) }
    }
}

public struct DOMTextSpan: Codable, Hashable, Sendable {
    public let start: DOMTextPoint
    public let end: DOMTextPoint
}

public struct IndexedWord: Codable, Hashable, Sendable {
    public let value: String
    public let source: DOMTextSpan
}

public struct IndexedSentence: Codable, Hashable, Sendable {
    public let id: String
    public let href: String
    public let originalText: String
    public let source: DOMTextSpan
    public let words: [IndexedWord]
    public let identityAnchor: SentenceIdentityAnchor
    public let imageLetters: [ImageLetterContribution]
}

public struct SentenceIdentityAnchor: Codable, Hashable, Sendable {
    public let version: Int
    public let source: DOMTextSpan
    public let textSHA256: String
}

public struct ImageLetterContribution: Codable, Hashable, Sendable {
    public let character: String
    public let utf16Offset: Int
    public let source: DOMTextSpan
}
