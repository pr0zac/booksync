import BookSyncCore
import BookSyncPublication
import Foundation

/// The same protected Readium resources used by the reader supply evaluation IDs.
@MainActor
enum AlignmentSourceExporter {
    private struct Sentence: Encodable {
        let id: String
        let href: String
        let text: String
        let words: [String]
        init(_ value: IndexedSentence) {
            id = value.id; href = value.href; text = value.originalText; words = value.words.map(\.value)
        }
    }
    private struct Snapshot: Encodable {
        let schema: Int
        let sourceIndexVersion: Int
        let sourceIndexSignature: String
        let bookSHA256: String
        let indexingSeconds: Double
        let sentences: [Sentence]
    }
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
        let snapshot = Snapshot(schema: 1, sourceIndexVersion: HTMLSentenceIndexer.schemaVersion,
            sourceIndexSignature: "html-index-\(HTMLSentenceIndexer.schemaVersion)|\(ProcessInfo.processInfo.operatingSystemVersionString)",
            bookSHA256: fingerprint, indexingSeconds: Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18,
            sentences: session.sentences.map(Sentence.init))
        let data = try JSONEncoder().encode(snapshot)
        try Task.checkCancellation()
        let destination = URL.cachesDirectory.appending(path: name.replacingOccurrences(of: ".epub", with: ".index.json"))
        try data.write(to: destination, options: .atomic)
        return destination
    }
}
