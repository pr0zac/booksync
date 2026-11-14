import BookSyncCore
import BookSyncPublication
import Foundation

/// The same protected Readium resources used by the reader supply evaluation IDs.
@MainActor
enum AlignmentSourceExporter {
    static func export(_ sample: TranscriptionBenchmarkSample) async throws -> URL {
        try Task.checkCancellation()
        guard let name = sample.bookFilename else { throw TranscriptError.invalidData }
        let source = URL.cachesDirectory.appending(path: name)
        let start = ContinuousClock.now
        let hashTask = Task.detached { try FileFingerprint.sha256(source) }
        let fingerprint = try await withTaskCancellationHandler { try await hashTask.value } onCancel: { hashTask.cancel() }
        let session = try await PublicationSession.open(file: source)
        try Task.checkCancellation()
        let elapsed = start.duration(to: .now).components
        let snapshot = SourceIndexSnapshot(
            bookSHA256: fingerprint, indexingSeconds: Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18,
            sentences: session.sentences)
        let data = try JSONEncoder().encode(snapshot)
        try Task.checkCancellation()
        let destination = URL.cachesDirectory.appending(path: name.replacingOccurrences(of: ".epub", with: ".index-v2.json"))
        try data.write(to: destination, options: .atomic)
        return destination
    }
}
