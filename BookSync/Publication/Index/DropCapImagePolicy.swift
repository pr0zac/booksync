import Foundation
import SwiftSoup

/// Attribute-only annotation of a conservative visible-prose pattern. General
/// CSS visibility is checked by WebKit when a source range is resolved.
public enum DropCapImagePolicy {
    public static let attribute = "data-booksync-image-letter"

    public static func prepare(_ document: Document) throws {
        var count = 0
        func clear(_ node: Node, depth: Int) throws {
            count += 1
            guard depth < 128, count <= 100_000 else { throw PublicationIndexError.tooComplex }
            if let element = node as? Element { try element.removeAttr(attribute) }
            for child in node.getChildNodes() { try clear(child, depth: depth + 1) }
        }
        try clear(document, depth: 0)
        let flow = Flow()
        if let body = document.body() { try flow.walk(body) }
    }

    static func excluded(_ element: Element) throws -> Bool {
        if PublicationTextPolicy.excludedTags.contains(element.tagNameNormal()) || element.hasAttr("hidden") { return true }
        if try element.attr("aria-hidden").lowercased() == "true" { return true }
        return try element.attr("epub:type").split(whereSeparator: \.isWhitespace)
            .contains { PublicationTextPolicy.excludedEPUBTypes.contains(String($0)) }
    }

    private final class Flow {
        var initial = true
        var pending: Element?
        func reset() { initial = true; pending = nil }
        func barrier() { initial = false; pending = nil }

        func walk(_ node: Node) throws {
            if let text = node as? TextNode {
                let value = text.getWholeText()
                if let first = value.unicodeScalars.first, let image = pending {
                    if CharacterSet.letters.contains(first) {
                        try image.attr(attribute, image.attr("alt"))
                    }
                    pending = nil
                    initial = false
                }
                if value.unicodeScalars.contains(where: CharacterSet.alphanumerics.contains) { initial = false }
                return
            }
            guard let element = node as? Element else { return } // comments preserve adjacency
            if try excluded(element) { barrier(); return }
            let tag = element.tagNameNormal(), block = PublicationTextPolicy.blockTags.contains(tag)
            if block { reset() }
            if tag == "br" { barrier() }
            if tag == "img" {
                let alt = try element.attr("alt")
                let byte = alt.utf8.first
                if initial, pending == nil, alt.utf8.count == 1,
                   let byte, (65...90).contains(byte) || (97...122).contains(byte) {
                    pending = element
                } else { barrier() }
                return
            }
            for child in element.getChildNodes() { try walk(child) }
            if block { reset() }
        }
    }
}
