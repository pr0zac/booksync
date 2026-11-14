import BookSyncCore
import BookSyncPublication
import Foundation

extension SourceIndexLab {
    private struct OriginalSnapshot: Decodable {
        let schema: Int
        let sourceIndexVersion: Int
        let sourceIndexSignature: String
        let bookSHA256: String
        let sentences: [LegacySourceSentence]
    }
    private struct LineageResource: Encodable {
        let href: String
        let rawSHA256: String
        let canonicalSHA256: String
        let originalRows: Int
        let currentRows: Int
    }
    private struct LineageProof: Encodable {
        let schema = 1
        let policy = "complete-source-partition-lineage-v2"
        let originalWordPolicy = "native-exact-or-internal-apostrophe-subdivision-v1"
        let reconstructionEnvironment = ProcessInfo.processInfo.operatingSystemVersionString
        let bookSHA256: String
        let jobSHA256: String
        let originalIndexSHA256: String
        let currentIndexSHA256: String
        let originalSignature: String
        let currentSignature: String
        let originalRows: Int
        let currentRows: Int
        let mergedPartitions: Int
        let wordProjectionChanges: Int
        let resources: [LineageResource]
        let relations: [SourcePartitionLineage]
    }
    static func runLineage(jobURL: URL, originalURL: URL, currentURL: URL, proofURL: URL) throws {
        guard !FileManager.default.fileExists(atPath: proofURL.path) else { throw PublicationIndexError.invalidSourceRange }
        let jobData = try read(jobURL, limit: 512 * 1024 * 1024), oldData = try read(originalURL), newData = try read(currentURL)
        let job = try JSONDecoder().decode(Job.self, from: jobData)
        let old = try JSONDecoder().decode(OriginalSnapshot.self, from: oldData)
        let new = try JSONDecoder().decode(SourceIndexSnapshot.self, from: newData)
        guard old.schema == 1, old.sourceIndexVersion == 1, old.sourceIndexSignature.hasPrefix("html-index-1|"),
              SourceIndexSnapshot.isCurrent(schema: new.schema, version: new.sourceIndexVersion, signature: new.sourceIndexSignature),
              old.bookSHA256 == job.bookSHA256, new.bookSHA256 == job.bookSHA256,
              try FileFingerprint.sha256(URL(filePath: job.book)) == job.bookSHA256,
              !old.sentences.isEmpty, !new.sentences.isEmpty,
              old.sentences.count <= 100_000, new.sentences.count <= 100_000,
              old.sentences.reduce(0, { $0 + $1.words.count }) <= 1_000_000,
              new.sentences.reduce(0, { $0 + $1.words.count }) <= 1_000_000,
              Set(old.sentences.map(\.id)).count == old.sentences.count,
              Set(new.sentences.map(\.id)).count == new.sentences.count,
              !job.resources.isEmpty, job.resources.count <= 10_000,
              Set(job.resources.map(\.href)).count == job.resources.count else { throw PublicationIndexError.invalidSourceRange }
        let originals = Dictionary(grouping: old.sentences, by: \.href), currents = Dictionary(grouping: new.sentences, by: \.href)
        let hrefs = Set(job.resources.map(\.href))
        guard Set(originals.keys) == hrefs, Set(currents.keys) == hrefs,
              job.resources.flatMap({ originals[$0.href] ?? [] }).map(\.id) == old.sentences.map(\.id),
              job.resources.flatMap({ currents[$0.href] ?? [] }).map(\.id) == new.sentences.map(\.id) else {
            throw PublicationIndexError.invalidSourceRange
        }
        var resources: [LineageResource] = [], relations: [SourcePartitionLineage] = []
        for resource in job.resources {
            try Task.checkCancellation()
            let canonical = try SafePublicationHTML.sanitize(resource.html)
            let before = originals[resource.href] ?? [], after = try (currents[resource.href] ?? []).map { try $0.indexed() }
            relations += try SourceLineageVerifier.verify(original: before, current: after,
                html: canonical, href: resource.href, fingerprint: job.bookSHA256)
            resources.append(LineageResource(href: resource.href,
                rawSHA256: TranscriptCheckpointStore.digest(Data(resource.html.utf8)),
                canonicalSHA256: TranscriptCheckpointStore.digest(Data(canonical.utf8)), originalRows: before.count, currentRows: after.count))
        }
        guard relations.count <= 100_000, relations.map(\.currentSentenceID) == new.sentences.map(\.id),
              relations.flatMap(\.originalSentenceIDs) == old.sentences.map(\.id) else { throw PublicationIndexError.invalidSourceRange }
        let proof = LineageProof(bookSHA256: job.bookSHA256, jobSHA256: TranscriptCheckpointStore.digest(jobData),
            originalIndexSHA256: TranscriptCheckpointStore.digest(oldData), currentIndexSHA256: TranscriptCheckpointStore.digest(newData),
            originalSignature: old.sourceIndexSignature, currentSignature: new.sourceIndexSignature,
            originalRows: old.sentences.count, currentRows: new.sentences.count,
            mergedPartitions: relations.filter { $0.kind == .mergedPartition }.count,
            wordProjectionChanges: relations.reduce(0) { $0 + $1.wordProjectionChanges.count }, resources: resources, relations: relations)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(proof)
        guard data.count <= 128 * 1024 * 1024 else { throw PublicationIndexError.resourceTooLarge }
        try data.write(to: proofURL, options: .withoutOverwriting)
    }
}
