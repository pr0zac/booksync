import Foundation
import Testing
@testable import BookSyncPublication

struct MatchingSourceProjectionTests {
    private let hash = String(repeating: "a", count: 64)
    private func source() throws -> (SourceIndexSnapshot, MatchingSourceProjection) {
        let values = try ["<p>Amber birds fly.</p>", "<p>Quiet fields glow.</p>"].enumerated().flatMap { index, html in
            try HTMLSentenceIndexer.index(html: html, href: "\(index).xhtml", fingerprint: hash)
        }
        let full = SourceIndexSnapshot(bookSHA256: hash, indexingSeconds: 2.5, sentences: values)
        return (full, try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 2.5, sentences: values))
    }
    @Test("Compact matching source retains the ordered exact identities and words of full snapshots")
    func roundTrip() throws {
        let (full, compact) = try source()
        let data = try JSONEncoder().encode(compact)
        let decoded = try JSONDecoder().decode(MatchingSourceProjection.self, from: data)
        #expect(decoded.kind == "booksync-matching-source")
        #expect(decoded.schema == 1)
        #expect(decoded.bookSHA256 == full.bookSHA256)
        #expect(decoded.sourceIndexSignature == full.sourceIndexSignature)
        #expect(decoded.sentences.map(\.id) == full.sentences.map(\.id))
        #expect(decoded.sentences.map(\.href) == full.sentences.map(\.href))
        #expect(decoded.sentences.map(\.words) == full.sentences.map(\.words))
        #expect(try JSONDecoder().decode(MatchingSourceProjection.self, from: JSONEncoder().encode(full)).sentences.map(\.id) == decoded.sentences.map(\.id))
    }
    @Test("Compact and legacy inputs reject incompatible or malformed data", arguments: ["wrong-kind", "mixed-schema", "v1", "signature", "hash", "empty", "duplicate", "empty-word", "missing-timing", "punctuation-word"])
    func rejectsInvalid(mutation: String) throws {
        let (_, compact) = try source()
        var object = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(compact)) as? [String: Any])
        var rows = try #require(object["sentences"] as? [[String: Any]])
        switch mutation {
        case "wrong-kind": object["kind"] = "other"
        case "mixed-schema": object["schema"] = 2
        case "v1": object["sourceIndexVersion"] = 1
        case "signature": object["sourceIndexSignature"] = "html-index-1|stale"
        case "hash": object["bookSHA256"] = "bad"
        case "empty": rows = []
        case "duplicate": rows.append(rows[0])
        case "missing-timing": object.removeValue(forKey: "indexingSeconds")
        case "punctuation-word": rows[0]["words"] = ["---", "valid"]
        default: rows[0]["words"] = [""]
        }
        object["sentences"] = rows
        let bytes = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: (any Error).self) { try JSONDecoder().decode(MatchingSourceProjection.self, from: bytes) }
    }
}
