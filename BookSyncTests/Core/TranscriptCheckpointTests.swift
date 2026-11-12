import BookSyncCore
import Foundation
import Testing

struct TranscriptCheckpointTests {
    @Test("Completed silence checkpoints survive reopening and are reused immutably")
    func reopen() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let window = try #require(TranscriptionWindows.plan(duration: 600).first)
        let result = WindowTranscript(window: window, inputRange: window.decoded, segments: [])
        let store = try TranscriptCheckpointStore(root: root, identity: "source-and-provider-a")
        try await store.write(result)
        let reopened = try TranscriptCheckpointStore(root: root, identity: "source-and-provider-a")
        #expect(try await reopened.read(window) == result)
        try await reopened.write(result)
        let changed = WindowTranscript(window: window, inputRange: window.decoded, segments: [], analysisSeconds: 4)
        await #expect(throws: TranscriptError.alreadyCompleted) { try await reopened.write(changed) }
        let incompatible = try TranscriptCheckpointStore(root: root, identity: "other-source")
        await #expect(throws: TranscriptError.incompatibleCheckpoint) { try await incompatible.read(window) }
    }

    @Test("Damaged checkpoint bytes are rejected instead of being treated as completed")
    func corrupt() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let window = try #require(TranscriptionWindows.plan(duration: 600).first)
        let store = try TranscriptCheckpointStore(root: root, identity: "source")
        try await store.write(WindowTranscript(window: window, inputRange: window.decoded, segments: []))
        try Data(#"{"schema":1}"#.utf8).write(to: root.appending(path: "window-0.json"))
        await #expect(throws: TranscriptError.corruptCheckpoint) { try await store.read(window) }
        #expect(try await store.recoverCorrupt(window))
        #expect(try await store.read(window) == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.appending(path: "quarantine").path).count == 1)
        try await store.write(WindowTranscript(window: window, inputRange: window.decoded, segments: []))
        #expect(try await !store.recoverCorrupt(window))
    }

    @Test("Invalid timed results and wrong window identities never become checkpoints")
    func invalid() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let window = try #require(TranscriptionWindows.plan(duration: 600).first)
        let segment = try TranscriptSegment(text: "outside", range: AudioTimeRange(start: 500, end: 501), runs: [])
        let store = try TranscriptCheckpointStore(root: root, identity: "source")
        await #expect(throws: TranscriptError.invalidData) {
            try await store.write(WindowTranscript(window: window, inputRange: window.decoded, segments: [segment]))
        }
        #expect(!FileManager.default.fileExists(atPath: root.appending(path: "window-0.json").path))
    }
    @Test("Overlapping segments cannot publish globally reversed timed runs")
    func runOrder() throws {
        let window = try #require(TranscriptionWindows.plan(duration: 10).first)
        let a = TranscriptSegment(text: "first", range: try AudioTimeRange(start: 0, end: 5),
                                  runs: [TranscriptUnit(text: "later", range: try AudioTimeRange(start: 3, end: 4))])
        let b = TranscriptSegment(text: "second", range: try AudioTimeRange(start: 1, end: 5),
                                  runs: [TranscriptUnit(text: "earlier", range: try AudioTimeRange(start: 2, end: 3))])
        #expect(throws: TranscriptError.invalidData) {
            try WindowTranscript(window: window, inputRange: window.decoded, segments: [a, b]).validate(expected: window)
        }
    }

}
