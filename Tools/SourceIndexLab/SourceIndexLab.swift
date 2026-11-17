import BookSyncCore
import BookSyncPublication
import Darwin
import Foundation

/// Offline source-only tooling. Python's bounded ZIP reader supplies the actual
/// original resources; this executable applies the app's canonical projection.
@main
struct SourceIndexLab {
    struct Resource: Decodable { let href: String; let html: String }
    struct Job: Decodable { let book: String; let bookSHA256: String; let resources: [Resource] }
    struct ResourceProof: Encodable {
        let href: String
        let rawSHA256: String
        let canonicalSHA256: String
        let sentences: Int
    }
    struct Proof: Encodable {
        let schema = 1
        let identityVersion = HTMLSentenceIndexer.identityVersion
        let bookSHA256: String
        let jobSHA256: String
        let indexSHA256: String
        let resources: [ResourceProof]
    }
    static func read(_ url: URL, limit: Int = 128 * 1024 * 1024) throws -> Data {
        guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= limit else { throw PublicationIndexError.resourceTooLarge }
        return try Data(contentsOf: url)
    }
    static func run(mode: String, jobURL: URL, indexURL: URL, proofURL: URL?) throws {
        let jobData = try read(jobURL, limit: 512 * 1024 * 1024)
        let job = try JSONDecoder().decode(Job.self, from: jobData)
        guard !job.resources.isEmpty, job.resources.count <= 10_000,
              Set(job.resources.map(\.href)).count == job.resources.count,
              try FileFingerprint.sha256(URL(filePath: job.book)) == job.bookSHA256 else { throw PublicationIndexError.missingIdentity }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        if mode == "index" || mode == "matching" {
            guard !FileManager.default.fileExists(atPath: indexURL.path) else { throw PublicationIndexError.invalidSourceRange }
            let start = ContinuousClock.now
            var sentences: [IndexedSentence] = []
            for resource in job.resources {
                try Task.checkCancellation()
                let canonical = try SafePublicationHTML.sanitize(resource.html)
                sentences += try HTMLSentenceIndexer.index(html: canonical, href: resource.href, fingerprint: job.bookSHA256)
            }
            guard Set(sentences.map(\.id)).count == sentences.count else { throw PublicationIndexError.invalidSourceRange }
            let elapsed = start.duration(to: .now).components
            if mode == "matching" {
                let projection = try MatchingSourceProjection(bookSHA256: job.bookSHA256, indexingSeconds: Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18, sentences: sentences)
                try encoder.encode(projection).write(to: indexURL, options: .withoutOverwriting)
                return
            }
            let snapshot = SourceIndexSnapshot(bookSHA256: job.bookSHA256,
                indexingSeconds: Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18, sentences: sentences)
            try encoder.encode(snapshot).write(to: indexURL, options: .withoutOverwriting)
        } else if mode != "verify" { throw PublicationIndexError.invalidSourceRange }
        guard let proofURL, !FileManager.default.fileExists(atPath: proofURL.path) else { throw PublicationIndexError.invalidSourceRange }
        let data = try read(indexURL), snapshot = try JSONDecoder().decode(SourceIndexSnapshot.self, from: data)
        guard SourceIndexSnapshot.isCurrent(schema: snapshot.schema, version: snapshot.sourceIndexVersion, signature: snapshot.sourceIndexSignature),
              snapshot.bookSHA256 == job.bookSHA256, !snapshot.sentences.isEmpty,
              Set(snapshot.sentences.map(\.id)).count == snapshot.sentences.count else { throw PublicationIndexError.invalidSourceRange }
        let groups = Dictionary(grouping: snapshot.sentences, by: \.href)
        guard Set(groups.keys).isSubset(of: Set(job.resources.map(\.href))) else { throw PublicationIndexError.invalidSourceRange }
        var resources: [ResourceProof] = []
        for resource in job.resources {
            let canonical = try SafePublicationHTML.sanitize(resource.html)
            let values = try (groups[resource.href] ?? []).map { try $0.indexed() }
            try HTMLSentenceIndexer.verifySourceProof(sentences: values, html: canonical, href: resource.href, fingerprint: job.bookSHA256)
            resources.append(ResourceProof(href: resource.href, rawSHA256: TranscriptCheckpointStore.digest(Data(resource.html.utf8)),
                canonicalSHA256: TranscriptCheckpointStore.digest(Data(canonical.utf8)), sentences: values.count))
        }
        let proof = Proof(bookSHA256: job.bookSHA256, jobSHA256: TranscriptCheckpointStore.digest(jobData),
            indexSHA256: TranscriptCheckpointStore.digest(data), resources: resources)
        try encoder.encode(proof).write(to: proofURL, options: .withoutOverwriting)
    }
    static func main() {
        let args = CommandLine.arguments
        guard (args.count == 4 && args[1] == "matching") || (args.count == 5 && ["index", "verify"].contains(args[1])) || (args.count == 6 && args[1] == "lineage") else {
            FileHandle.standardError.write(Data("Usage: BookSyncSourceIndexLab <index|verify> <resource-job.json> <index-v2.json> <proof.json>\n       BookSyncSourceIndexLab matching <resource-job.json> <matching-source.json>\n       BookSyncSourceIndexLab lineage <resource-job.json> <index-v1.json> <index-v2.json> <proof.json>\n".utf8)); exit(2)
        }
        do {
            if args[1] == "matching", args.count == 4 {
                try run(mode: "matching", jobURL: URL(filePath: args[2]), indexURL: URL(filePath: args[3]), proofURL: nil)
            } else if args[1] == "lineage", args.count == 6 {
                try runLineage(jobURL: URL(filePath: args[2]), originalURL: URL(filePath: args[3]),
                    currentURL: URL(filePath: args[4]), proofURL: URL(filePath: args[5]))
            } else {
                try run(mode: args[1], jobURL: URL(filePath: args[2]), indexURL: URL(filePath: args[3]), proofURL: URL(filePath: args[4]))
            }
            print(args[1] == "matching" ? "Matching source exported." : "Source projection verified; no annotation or audio input changed.")
        } catch {
            FileHandle.standardError.write(Data("Source projection failed (structured code: \((error as NSError).code)).\n".utf8))
            exit(1)
        }
    }
}
