import Foundation

/// Shared by extraction and the WebKit range verifier so both project the same
/// semantic text from a DOM subtree.
public enum PublicationTextPolicy {
    public static let excludedTags = [
        "script", "style", "template", "noscript", "nav", "svg", "math", "audio", "video", "iframe", "object",
    ]
    public static let excludedEPUBTypes = ["footnote", "endnote"]
}

/// All character offsets are UTF-16 offsets into actual DOM Text nodes.
/// textNodeIndex indexes parent.childNodes, including element/comment siblings.
public struct DOMTextPoint: Codable, Hashable, Sendable {
    public let cssSelector: String
    public let textNodeIndex: Int
    public let utf16Offset: Int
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
}
