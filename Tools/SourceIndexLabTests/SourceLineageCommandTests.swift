import BookSyncCore
import BookSyncPublication
import Foundation
import Testing
@testable import BookSyncSourceIndexLab

struct SourceLineageCommandTests {
    private struct Fixture {
        let root: URL
        let job: URL
        let old: URL
        let new: URL
        let proof: URL
        let ids: [String]
    }
    /// Authored resource jobs isolate native IO. The wrapper owns bounded ZIP
    /// extraction; these bytes are not a real-publication acceptance fixture.
    private func fixture() throws -> Fixture {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        do {
            let book = root.appending(path: "fingerprint.epub")
            try Data("Original native source-command IO fingerprint fixture.".utf8).write(to: book)
            let hash = try FileFingerprint.sha256(book)
            let resources = [["href": "one.xhtml", "html": "<p>A quiet lamp glowed.</p>"],
                             ["href": "two.xhtml", "html": "<p>A silver bird sang.</p>"]]
            let indexed = try resources.flatMap { resource in
                try HTMLSentenceIndexer.index(html: SafePublicationHTML.sanitize(resource["html"]!), href: resource["href"]!, fingerprint: hash)
            }
            let original: [String: Any] = ["schema": 1, "sourceIndexVersion": 1, "sourceIndexSignature": "html-index-1|synthetic", "bookSHA256": hash,
                "sentences": indexed.map { ["id": $0.id, "href": $0.href, "text": $0.originalText, "words": $0.words.map(\.value)] as [String: Any] }]
            let job = root.appending(path: "job.json"), old = root.appending(path: "old.json"), new = root.appending(path: "new.json")
            try JSONSerialization.data(withJSONObject: ["book": book.path, "bookSHA256": hash, "resources": resources]).write(to: job)
            try JSONSerialization.data(withJSONObject: original).write(to: old)
            try JSONEncoder().encode(SourceIndexSnapshot(bookSHA256: hash, indexingSeconds: 0, sentences: indexed)).write(to: new)
            return Fixture(root: root, job: job, old: old, new: new, proof: root.appending(path: "proof.json"), ids: indexed.map(\.id))
        } catch { try? FileManager.default.removeItem(at: root); throw error }
    }
    @Test("Native lineage IO binds exact indexes and consumes resources in book order")
    func completeIO() throws {
        let f = try fixture(); defer { try? FileManager.default.removeItem(at: f.root) }
        try SourceIndexLab.runLineage(jobURL: f.job, originalURL: f.old, currentURL: f.new, proofURL: f.proof)
        let proof = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: f.proof)) as? [String: Any])
        #expect(proof["originalRows"] as? Int == 2)
        #expect(proof["currentRows"] as? Int == 2)
        #expect(proof["mergedPartitions"] as? Int == 0)
        #expect(proof["originalIndexSHA256"] as? String == (try FileFingerprint.sha256(f.old)))
        #expect(proof["currentIndexSHA256"] as? String == (try FileFingerprint.sha256(f.new)))
        let relations = try #require(proof["relations"] as? [[String: Any]])
        #expect(relations.map { $0["href"] as? String } == ["one.xhtml", "two.xhtml"])
        #expect(relations.map { $0["currentSentenceID"] as? String } == f.ids)
    }
    @Test("Reordered or duplicate cross-resource rows cannot publish a proof", arguments: ["old-order", "new-order", "duplicate", "missing"])
    func invalidGlobalRows(mutation: String) throws {
        let f = try fixture(); defer { try? FileManager.default.removeItem(at: f.root) }
        let target = mutation == "new-order" ? f.new : f.old
        var value = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: target)) as? [String: Any])
        var rows = value["sentences"] as! [[String: Any]]
        switch mutation {
        case "duplicate": rows.append(rows[0])
        case "missing": rows.removeFirst()
        default: rows.reverse()
        }
        value["sentences"] = rows
        try JSONSerialization.data(withJSONObject: value).write(to: target)
        #expect(throws: (any Error).self) { try SourceIndexLab.runLineage(jobURL: f.job, originalURL: f.old, currentURL: f.new, proofURL: f.proof) }
        #expect(!FileManager.default.fileExists(atPath: f.proof.path))
    }
    @Test("A published source-lineage proof is immutable")
    func immutableProof() throws {
        let f = try fixture(); defer { try? FileManager.default.removeItem(at: f.root) }
        try SourceIndexLab.runLineage(jobURL: f.job, originalURL: f.old, currentURL: f.new, proofURL: f.proof)
        let before = try Data(contentsOf: f.proof)
        #expect(throws: (any Error).self) { try SourceIndexLab.runLineage(jobURL: f.job, originalURL: f.old, currentURL: f.new, proofURL: f.proof) }
        #expect(try Data(contentsOf: f.proof) == before)
    }
    @Test("Matching export preserves the complete native snapshot's ordered matching fields")
    func matchingExport() throws {
        let f = try fixture(); defer { try? FileManager.default.removeItem(at:f.root) }
        let destination = f.root.appending(path:"matching.json")
        try SourceIndexLab.run(mode:"matching",jobURL:f.job,indexURL:destination,proofURL:nil)
        let full = try JSONDecoder().decode(SourceIndexSnapshot.self,from:Data(contentsOf:f.new))
        let compact = try JSONDecoder().decode(MatchingSourceProjection.self,from:Data(contentsOf:destination))
        #expect(compact.bookSHA256 == full.bookSHA256)
        #expect(compact.sourceIndexSignature == full.sourceIndexSignature)
        #expect(compact.sentences.map(\.id) == full.sentences.map(\.id))
        #expect(compact.sentences.map(\.href) == full.sentences.map(\.href))
        #expect(compact.sentences.map(\.words) == full.sentences.map(\.words))
        #expect(throws:(any Error).self) { try SourceIndexLab.run(mode:"matching",jobURL:f.job,indexURL:destination,proofURL:nil) }
    }

}
