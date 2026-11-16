#if DEBUG
import BookSyncAlignment
import BookSyncCore
import BookSyncPublication
import Foundation

struct LoadedDemoBook {
    let session: PublicationSession
    let map: AlignmentMap
    let audioURL: URL
}

enum DemoBookLoaderError: Error, Equatable, LocalizedError {
    case missingMedia, missingCheckpoints, invalidArtifact

    var errorDescription: String? {
        switch self {
        case .missingMedia: "The cached Alice EPUB or audiobook is missing. Restore the existing public sample files."
        case .missingCheckpoints: "The complete Alice transcription checkpoints are missing or incompatible with this OS. No transcription was started."
        case .invalidArtifact: "The prepared Alice alignment does not match its source files or report."
        }
    }
}

@MainActor
enum DemoBookLoader {
    static func requireMedia(in directory: URL) throws {
        try Task.checkCancellation()
        guard FileManager.default.fileExists(atPath: directory.appending(path: "AlignmentAlice.epub").path),
              FileManager.default.fileExists(atPath: directory.appending(path: "AlignmentAlice.mp3").path) else {
            throw DemoBookLoaderError.missingMedia
        }
    }

    static func loadAlice() async throws -> LoadedDemoBook {
        try Task.checkCancellation()
        let cache = URL.cachesDirectory
        try requireMedia(in: cache)
        let bookURL = cache.appending(path: "AlignmentAlice.epub")
        let audioURL = cache.appending(path: "AlignmentAlice.mp3")
        let report: AlignmentBenchmarkReport
        do {
            // This development fixture names the original completed checkpoint set.
            // Its manifest, not the running OS, supplies the saved provider identity.
            let root = URL.applicationSupportDirectory.appending(path: "TranscriptionBenchmark/db2903f543b34021aaff7f34c5ff591a35b2a48c8572e5391dc576f53711a18c")
            report = try await AlignmentBenchmark.run(.publicAlice, savedCheckpointRoot: root)
        } catch AlignmentError.incompleteTranscript {
            throw DemoBookLoaderError.missingCheckpoints
        } catch TranscriptError.incompatibleCheckpoint {
            throw DemoBookLoaderError.missingCheckpoints
        } catch TranscriptError.corruptCheckpoint {
            throw DemoBookLoaderError.missingCheckpoints
        } catch AlignmentError.incompatibleArtifacts {
            throw DemoBookLoaderError.missingCheckpoints
        }
        try Task.checkCancellation()
        let session = try await PublicationSession.open(file: bookURL)
        try Task.checkCancellation()
        let index = try BookAnchorIndex(sentences: session.sentences.map(AlignmentSentence.init))
        let components = report.artifactDirectory.split(separator: "/", omittingEmptySubsequences: false)
        guard report.schema == 3, report.mode == "publicAlice", report.processedWindows == 34,
              components.count == 2, components[0] == "AlignmentArtifacts", UUID(uuidString: String(components[1])) != nil,
              report.sourceSentences == index.sentences.count,
              report.provenance.bookSHA256 == (try FileFingerprint.sha256(bookURL)),
              report.provenance.audioSHA256 == (try FileFingerprint.sha256(audioURL)) else {
            throw DemoBookLoaderError.invalidArtifact
        }
        let url = URL.documentsDirectory.appending(path: report.artifactDirectory).appending(path: "map.json")
        let map = try openMap(at: url, bytes: report.serializedMapBytes, digest: report.serializedMapSHA256,
                              provenance: report.provenance, index: index)
        guard map.sentences.count == report.trustedSentences, map.spans.count == report.timedSpans else {
            throw DemoBookLoaderError.invalidArtifact
        }
        try Task.checkCancellation()
        return LoadedDemoBook(session: session, map: map, audioURL: audioURL)
    }

    static func openMap(at url: URL, bytes: Int, digest: String, provenance: AlignmentProvenance, index: BookAnchorIndex) throws -> AlignmentMap {
        let limit = 64 * 1024 * 1024
        guard (1...limit).contains(bytes) else { throw DemoBookLoaderError.invalidArtifact }
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let data = try file.read(upToCount: limit + 1) ?? Data()
        guard data.count == bytes, TranscriptCheckpointStore.digest(data) == digest else {
            throw DemoBookLoaderError.invalidArtifact
        }
        return try AlignmentMap.decode(data, expected: provenance, index: index)
    }
}
#endif
