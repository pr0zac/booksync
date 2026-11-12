import AVFoundation
import BookSyncAudio
import BookSyncCore
import Foundation
import Testing
import UIKit
@testable import BookSync

private enum ProviderExperiments {
    static var enabled: Bool {
        DeviceExperiments.physicalDevice && DeviceExperiments.privateSamplesRequested
    }
}

@MainActor
@Suite(.serialized)
struct AppleTranscriptionProviderTests {
    @Test("Local provider finalizes MP3/M4B runs and cleans its private PCM scratch",
          .enabled(if: ProviderExperiments.enabled), .timeLimit(.minutes(3)), arguments: ["mp3", "m4b"])
    func shortFile(_ format: String) async throws {
        let previous = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
        defer { UIApplication.shared.isIdleTimerDisabled = previous }
        let source = URL.cachesDirectory.appending(path: "TranscriptionShort.\(format)")
        try #require(FileManager.default.fileExists(atPath: source.path))
        let scratch = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }
        let provider = AppleTranscriptionProvider()
        try await provider.prepareAssets(allowDownload: false)
        let input = try AVAudioFile(forReading: source)
        let duration = min(60, Double(input.length) / input.processingFormat.sampleRate)
        let window = try #require(TranscriptionWindows.plan(duration: duration).first)
        let result = try await provider.transcribe(source: source, window: window, scratchRoot: scratch) { _ in }
        try result.validate(expected: window)
        #expect(result.segments.count > 0)
        #expect(result.units.count > 0)
        #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.path).isEmpty)
        let report: [String: Any] = ["format": format, "audioSeconds": duration, "segments": result.segments.count, "timedRuns": result.units.count,
                                     "decodeSeconds": result.decodeSeconds, "analysisSeconds": result.analysisSeconds,
                                     "untimedCharacters": result.segments.reduce(0) { $0 + $1.untimedCharacters }]
        Attachment.record(try JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]), named: "Provider-\(format)-metrics.json")
    }
    @Test("Cancelling native analysis after its first finalized result leaves no completed checkpoint or PCM scratch",
          .enabled(if: ProviderExperiments.enabled), .timeLimit(.minutes(3)))
    func cancelAnalysis() async throws {
        let previous = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
        defer { UIApplication.shared.isIdleTimerDisabled = previous }
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let scratch = root.appending(path: "scratch")
        let store = try TranscriptCheckpointStore(root: root, identity: "native-cancel")
        let windows = try TranscriptionWindows.plan(duration: 300)
        let (started, signal) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let (hold, release) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let job = Task {
            defer { signal.finish() }
            return try await CheckpointedTranscription.run(source: URL.cachesDirectory.appending(path: "TranscriptionLong.mp3"),
                windows: windows, store: store, provider: AppleTranscriptionProvider(), scratchRoot: scratch) { _, stage in
                    if stage == .receiving {
                        signal.yield(()); signal.finish()
                        for await _ in hold { break }
                    }
                }
        }
        var observedResult = false
        for await _ in started { observedResult = true; break }
        job.cancel()
        release.finish()
        #expect(observedResult)
        await #expect(throws: CancellationError.self) { try await job.value }
        #expect(try await store.read(windows[0]) == nil)
        #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.path).isEmpty)
    }

    @Test("Cancellation during bounded decoding deletes its partially written CAF",
          .enabled(if: ProviderExperiments.enabled), .timeLimit(.minutes(2)))
    func cancelDecode() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let destination = root.appending(path: "cancel.caf")
        let job = Task.detached {
            try AudioDecoder.decode(source: URL.cachesDirectory.appending(path: "TranscriptionLong.mp3"),
                                    range: AudioTimeRange(start: 0, end: 600), destination: destination)
        }
        var observed = false
        for _ in 0..<1000 {
            if let size = try? destination.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 4096 {
                observed = true
                break
            }
            try await Task.sleep(for: .milliseconds(2))
        }
        job.cancel()
        await #expect(throws: CancellationError.self) { try await job.value }
        #expect(observed)
        #expect(!FileManager.default.fileExists(atPath: destination.path))
    }

}
