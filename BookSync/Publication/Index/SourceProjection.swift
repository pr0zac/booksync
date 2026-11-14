import Foundation
import SwiftSoup

struct SourceRun {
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

struct NodeAddress: Hashable {
    let selector: String
    let index: Int
    init(_ selector: String, _ index: Int) { self.selector = selector; self.index = index }
}

struct SourceProjection {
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

struct SourceBlock {
    var semantic = SourceProjection()
    var legacy = SourceProjection()
    var text: String { semantic.text }
    private var images: [SourceRun] = []

    var textOnly: SourceBlock {
        var copy = self
        copy.semantic = legacy
        copy.images = []
        return copy
    }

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

/// Resolves real DOM addresses into one collected projection. Construct once
/// per resource so each sentence/word lookup is independent of total run count.
struct SourceRangeRegistry {
    let blocks: [SourceBlock]
    private let nodes: [NodeAddress: (Int, SourceRun)]

    init(blocks: [SourceBlock]) throws {
        self.blocks = blocks
        var nodes: [NodeAddress: (Int, SourceRun)] = [:]
        for (index, block) in blocks.enumerated() {
            for run in block.semantic.runs where !run.isVirtual {
                guard nodes.updateValue((index, run), forKey: NodeAddress(run.parentSelector, run.childIndex)) == nil else {
                    throw PublicationIndexError.invalidSourceRange
                }
            }
        }
        self.nodes = nodes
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
}

final class BlockCollector {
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
