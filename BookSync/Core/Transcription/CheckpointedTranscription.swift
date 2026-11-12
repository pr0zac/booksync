import Foundation

public enum TranscriptionStage: String, Codable, Sendable { case decoding, analyzing, receiving, finalizing, checkpoint, reused }
public protocol TimedTranscriptionProvider: Sendable {
    var signature: String { get }
    func transcribe(source: URL, window: TranscriptionWindow, scratchRoot: URL,
                    progress: @escaping @Sendable (TranscriptionStage) async -> Void) async throws -> WindowTranscript
}

public struct TranscriptionRunCounts: Sendable {
    public let completed: Int
    public let reused: Int
    public let paused: Bool
}

public enum CheckpointedTranscription {
    public static func run(source: URL, windows: [TranscriptionWindow], store: TranscriptCheckpointStore,
                           provider: any TimedTranscriptionProvider, scratchRoot: URL, stopAfterNewWindows: Int? = nil,
                           progress: @escaping @Sendable (Int, TranscriptionStage) async -> Void = { _, _ in }) async throws -> TranscriptionRunCounts {
        guard stopAfterNewWindows == nil || stopAfterNewWindows! > 0 else { throw TranscriptError.invalidData }
        var completed = 0, reused = 0, fresh = 0
        for (index, window) in windows.enumerated() {
            try Task.checkCancellation()
            guard window.index == index else { throw TranscriptError.invalidData }
            if try await store.read(window) != nil {
                reused += 1
                await progress(window.index, .reused)
            } else {
                let value = try await provider.transcribe(source: source, window: window, scratchRoot: scratchRoot) { stage in
                    await progress(window.index, stage)
                }
                try value.validate(expected: window)
                try Task.checkCancellation()
                try await store.write(value)
                fresh += 1
                await progress(window.index, .checkpoint)
            }
            completed += 1
            if let stopAfterNewWindows, fresh >= stopAfterNewWindows, completed < windows.count {
                return TranscriptionRunCounts(completed: completed, reused: reused, paused: true)
            }
        }
        try Task.checkCancellation()
        return TranscriptionRunCounts(completed: completed, reused: reused, paused: false)
    }
}
