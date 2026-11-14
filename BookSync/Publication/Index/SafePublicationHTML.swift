import Foundation
import SwiftSoup

public enum SafePublicationHTML {
    /// App-injected WebKit scripts remain available; publication scripts and
    /// remote subresources do not. The indexer consumes this same transformed DOM.
    public static func sanitize(_ html: String) throws -> String {
        guard html.utf8.count <= HTMLSentenceIndexer.maximumHTMLBytes else {
            throw PublicationIndexError.resourceTooLarge
        }
        // XML normalizes line endings before exposing DOM Text nodes. Make the
        // served/indexed resource use those same characters and UTF-16 offsets.
        let canonical = html.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let document = try SwiftSoup.parse(canonical)
        document.outputSettings().prettyPrint(pretty: false).syntax(syntax: .xml).escapeMode(.xhtml)
        for node in document.getChildNodes() where node is DocumentType { try node.remove() }
        for element in try document.select("script, iframe, object, embed, base, meta[http-equiv]") {
            try element.remove()
        }
        for element in try document.getAllElements() {
            for attribute in element.getAttributes()?.asList() ?? [] {
                let key = attribute.getKey()
                let lower = key.lowercased()
                if lower.hasPrefix("on") || lower == "srcdoc" {
                    try element.removeAttr(key)
                }
            }
        }
        try DropCapImagePolicy.prepare(document)
        // Readium's assets and each publication use different hosts on its
        // app-owned virtual scheme. Permit that scheme without permitting HTTP.
        let policy = "default-src 'none'; img-src 'self' readium: data:; style-src 'self' readium: 'unsafe-inline'; font-src 'self' readium: data:; script-src 'none'; connect-src 'none'; media-src 'none'; frame-src 'none'; object-src 'none'; base-uri 'none'; form-action 'none'"
        try document.head()?.prepend("<meta http-equiv=\"Content-Security-Policy\" content=\"\(policy)\" />")
        // Entity decoding can introduce CR characters after the input pass.
        // Normalize the serialized resource too, before either consumer parses it.
        return try document.outerHtml()
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
    }
}
