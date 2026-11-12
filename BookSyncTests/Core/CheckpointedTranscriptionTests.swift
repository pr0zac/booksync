import BookSyncCore
import Foundation
import Testing

private actor FixtureTranscriptProvider: TimedTranscriptionProvider {
    nonisolated let signature = "fixture-v1"
    private var generation = 0
    let slow: Bool
    init(slow: Bool = false) { self.slow = slow }
    func transcribe(source: URL, window: TranscriptionWindow, scratchRoot: URL,
                    progress: @escaping @Sendable (TranscriptionStage) async -> Void) async throws -> WindowTranscript {
        generation += 1
        await progress(.analyzing)
        if slow { try await Task.sleep(for: .seconds(30)) }
        return WindowTranscript(window: window, inputRange: window.decoded, segments: [], analysisSeconds: Double(generation))
    }
}

struct CheckpointedTranscriptionTests {
    @Test("Stop and resume reuses completed envelopes without overwriting their original results")
    func resume() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let windows = try TranscriptionWindows.plan(duration: 650)
        let store = try TranscriptCheckpointStore(root: root, identity: "source-provider-plan")
        let provider = FixtureTranscriptProvider()
        let first = try await CheckpointedTranscription.run(source: root, windows: windows, store: store,
            provider: provider, scratchRoot: root, stopAfterNewWindows: 1)
        try #require(first.completed == 1 && first.paused)
        let before = try Data(contentsOf: root.appending(path: "window-0.json"))
        let second = try await CheckpointedTranscription.run(source: root, windows: windows, store: store,
            provider: provider, scratchRoot: root)
        #expect(second.completed == 3 && second.reused == 1 && !second.paused)
        #expect(try Data(contentsOf: root.appending(path: "window-0.json")) == before)
        #expect(try await store.read(windows[2])?.window.owned.start == 600)
    }

    @Test("Cancelled in-flight analysis never becomes a completed empty checkpoint")
    func cancelledAnalysis() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let windows = try TranscriptionWindows.plan(duration: 60)
        let store = try TranscriptCheckpointStore(root: root, identity: "source")
        let (started, signal) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let task = Task {
            defer { signal.finish() }
            return try await CheckpointedTranscription.run(source: root, windows: windows, store: store,
                provider: FixtureTranscriptProvider(slow: true), scratchRoot: root) { _, stage in
                    if stage == .analyzing { signal.yield(()); signal.finish() }
                }
        }
        for await _ in started { break }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(try await store.read(windows[0]) == nil)
    }
}
