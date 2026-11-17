import Foundation

/// Identity for all durable outputs, including the exact production window plan.
public struct PreparationIdentity: Codable, Sendable {
    public let bookSHA256: String
    public let audioSHA256: String
    public let duration: Double
    public let provider: String
    public let sourceVersion: String
    public let pipelineVersion: String
    public let windowLength: Double
    public let windowContext: Double
    public let digest: String

    private struct Fields: Codable {
        let schema: Int
        let book: String, audio: String, provider: String, source: String, pipeline: String
        let duration: Double, length: Double, context: Double
    }
    public init(bookSHA256: String, audioSHA256: String, duration: Double, provider: String, sourceVersion: String, pipelineVersion: String) throws {
        func hash(_ value: String) -> Bool { value.utf8.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) } }
        guard hash(bookSHA256), hash(audioSHA256), duration.isFinite, duration > 0,
              [provider, sourceVersion, pipelineVersion].allSatisfy({ !$0.isEmpty && $0.utf8.count <= 512 }) else { throw TranscriptError.invalidData }
        _ = try TranscriptionWindows.plan(duration: duration)
        self.bookSHA256 = bookSHA256; self.audioSHA256 = audioSHA256; self.duration = duration
        self.provider = provider; self.sourceVersion = sourceVersion; self.pipelineVersion = pipelineVersion
        windowLength = 300; windowContext = 5
        let fields = Fields(schema: 1, book: bookSHA256, audio: audioSHA256, provider: provider, source: sourceVersion, pipeline: pipelineVersion, duration: duration, length: 300, context: 5)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        digest = TranscriptCheckpointStore.digest(try encoder.encode(fields))
    }
}
