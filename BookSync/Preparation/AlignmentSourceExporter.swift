import BookSyncCore
import BookSyncPublication
import Foundation

/// The same protected Readium resources used by the reader supply evaluation IDs.
@MainActor
enum AlignmentSourceExporter {
    static func export(_ sample: TranscriptionBenchmarkSample) async throws -> URL {
        try await export(sample, matching: false)
    }

    static func exportMatching(_ sample: TranscriptionBenchmarkSample) async throws -> URL {
        try await export(sample, matching: true)
    }

    private static func export(_ sample: TranscriptionBenchmarkSample, matching: Bool) async throws -> URL {
        try Task.checkCancellation()
        guard let name = sample.bookFilename else { throw TranscriptError.invalidData }
        let source = URL.cachesDirectory.appending(path: name)
        let start = ContinuousClock.now
        let hashTask = Task.detached { try FileFingerprint.sha256(source) }
        let fingerprint = try await withTaskCancellationHandler { try await hashTask.value } onCancel: { hashTask.cancel() }
        let session = try await PublicationSession.open(file: source)
        try Task.checkCancellation()
        let elapsed = start.duration(to: .now).components
        let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
        let data: Data
        let suffix: String
        if matching {
            data = try JSONEncoder().encode(MatchingSourceProjection(bookSHA256: fingerprint, indexingSeconds: seconds, sentences: session.sentences))
            suffix = ".matching-source-v1.json"
        } else {
            data = try JSONEncoder().encode(SourceIndexSnapshot(bookSHA256: fingerprint, indexingSeconds: seconds, sentences: session.sentences))
            suffix = ".index-v2.json"
        }
        try Task.checkCancellation()
        let destination = URL.cachesDirectory.appending(path: name.replacingOccurrences(of: ".epub", with: suffix))
        try data.write(to: destination, options: .atomic)
        return destination
    }
}
