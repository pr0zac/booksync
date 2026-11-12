#if DEBUG
import AVFoundation
import BookSyncCore
import CryptoKit
import Darwin
import Foundation
import Network
import Synchronization
import UIKit

struct BenchmarkProgress: Codable, Sendable {
    let mode: String
    let completed: Int
    let total: Int
    let stage: String
    let elapsedSeconds: Double
}

struct BenchmarkResources: Codable, Sendable {
    var processPeakResidentBytes: Int64 = 0
    var maximumThermalState = 0
    var batteryStart: Float = -1
    var batteryEnd: Float = -1
    var chargingStart = 0
    var chargingEnd = 0
}

@MainActor
private final class BenchmarkSampler {
    private var previousMonitoring = false
    private var task: Task<Void, Never>?
    private var values = BenchmarkResources()
    func start() {
        previousMonitoring = UIDevice.current.isBatteryMonitoringEnabled
        UIDevice.current.isBatteryMonitoringEnabled = true
        values.batteryStart = UIDevice.current.batteryLevel
        values.chargingStart = UIDevice.current.batteryState.rawValue
        sample()
        task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                self?.sample()
            }
        }
    }
    private func sample() {
        var usage = rusage()
        if getrusage(RUSAGE_SELF, &usage) == 0 { values.processPeakResidentBytes = max(values.processPeakResidentBytes, Int64(usage.ru_maxrss)) }
        values.maximumThermalState = max(values.maximumThermalState, ProcessInfo.processInfo.thermalState.rawValue)
    }
    func finish() -> BenchmarkResources {
        task?.cancel(); task = nil
        sample()
        values.batteryEnd = UIDevice.current.batteryLevel
        values.chargingEnd = UIDevice.current.batteryState.rawValue
        UIDevice.current.isBatteryMonitoringEnabled = previousMonitoring
        return values
    }
}

private final class BenchmarkNetwork: Sendable {
    private let monitor = NWPathMonitor()
    private let available = Mutex(false)
    func start() async -> Bool {
        await withCheckedContinuation { continuation in
            let initial = Mutex<CheckedContinuation<Bool, Never>?>(continuation)
            monitor.pathUpdateHandler = { [self] path in
                if path.status != .unsatisfied { available.withLock { $0 = true } }
                let first = initial.withLock { value in let result = value; value = nil; return result }
                first?.resume(returning: path.status == .unsatisfied)
            }
            monitor.start(queue: DispatchQueue(label: "BookSync.offline-check"))
        }
    }
    func finish() -> Bool {
        let offline = monitor.currentPath.status == .unsatisfied && !available.withLock { $0 }
        monitor.cancel()
        return offline
    }
}

struct BenchmarkReport: Codable, Sendable {
    let schema: Int
    let mode: String
    let provider: String
    let audioSeconds: Double
    let invocationWallSeconds: Double
    let newlyProcessedAudioSeconds: Double
    let invocationRealTimeFactor: Double?
    let fullPreparationRealTimeFactor: Double?
    let cumulativeDecodeSeconds: Double
    let cumulativeAnalysisSeconds: Double
    let previouslyCompleted: Int
    let completed: Int
    let reused: Int
    let rawFinalSegments: Int
    let rawTimedRunsIncludingOverlap: Int
    let ownedTimedRuns: Int
    let untimedCharacters: Int
    let uncertainBoundaries: Int
    let uncertainUnionSeconds: Double
    let verifiedUnchangedCheckpoints: Int
    let stopResumeExercised: Bool
    let stopResumePreserved: Bool?
    let sourceBytes: Int
    let checkpointBytes: Int
    let maximumScratchBytes: Int
    let resources: BenchmarkResources
    let offlinePathUnsatisfied: Bool
}

/// Explicit developer experiment; normal app launch never reads private media.
private actor ScratchMeter {
    private(set) var maximum = 0
    func sample(_ root: URL) {
        let files = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        let bytes = files.reduce(0) { $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
        maximum = max(maximum, bytes)
    }
}

actor TranscriptionBenchmark {
    static let progressURL = URL.documentsDirectory.appending(path: "TranscriptionBenchmarkProgress.json")
    static func reportURL(_ mode: String) -> URL { URL.documentsDirectory.appending(path: "TranscriptionBenchmark-\(mode).json") }

    func run(mode: String, progress: @escaping @Sendable (BenchmarkProgress) async -> Void) async throws -> BenchmarkReport {
        guard ["long", "mp3", "m4b", "offline"].contains(mode) else { throw TranscriptError.invalidData }
        let network = mode == "offline" ? BenchmarkNetwork() : nil
        defer { _ = network?.finish() }
        if let network { guard await network.start() else { throw TranscriptError.invalidData } }
        let format = mode == "m4b" ? "m4b" : "mp3"
        let source = URL.cachesDirectory.appending(path: "Transcription\(mode == "long" ? "Long" : "Short").\(format)")
        let file = try AVAudioFile(forReading: source)
        let available = Double(file.length) / file.processingFormat.sampleRate
        guard available.isFinite, available > 0, mode != "long" || available >= 28_800 else { throw TranscriptError.invalidData }
        // Codec priming/edit lists can make a nominal 60-second excerpt slightly shorter.
        let duration: Double = mode == "long" ? 28_800 : min(60, available)
        let provider = AppleTranscriptionProvider()
        try await provider.prepareAssets(allowDownload: false)
        let windows = try TranscriptionWindows.plan(duration: duration)
        let fingerprint = try Self.fingerprint(source)
        let identity = TranscriptCheckpointStore.digest(Data("\(fingerprint)|\(provider.signature)|\(duration)|300|5|raw-v1|\(mode == "offline" ? UUID().uuidString : "persistent")".utf8))
        let root = URL.applicationSupportDirectory.appending(path: "TranscriptionBenchmark/\(identity)")
        let store = try TranscriptCheckpointStore(root: root, identity: identity)
        let scratch = root.appending(path: "scratch")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        // No run survives a process restart; these are exclusively owned scratch files.
        for url in try FileManager.default.contentsOfDirectory(at: scratch, includingPropertiesForKeys: nil) { try FileManager.default.removeItem(at: url) }
        let manifest = ["sourceSHA256": fingerprint, "provider": provider.signature, "plan": "\(duration)|300|5|raw-v1"]
        try JSONEncoder().encode(manifest).write(to: root.appending(path: "manifest.json"), options: .atomic)
        var preexisting = Set<Int>()
        for window in windows {
            try await store.recoverCorrupt(window)
            if try await store.read(window) != nil { preexisting.insert(window.index) }
        }
        let newAudioSeconds = windows.filter { !preexisting.contains($0.index) }.reduce(0) { $0 + $1.owned.end - $1.owned.start }
        let sampler = BenchmarkSampler()
        await sampler.start()
        let start = ContinuousClock.now
        let scratchMeter = ScratchMeter()
        let notify: @Sendable (Int, TranscriptionStage) async -> Void = { index, stage in
            let value = BenchmarkProgress(mode: mode, completed: stage == .checkpoint || stage == .reused ? index + 1 : index,
                                          total: windows.count, stage: stage.rawValue, elapsedSeconds: Self.seconds(start.duration(to: .now)))
            await scratchMeter.sample(scratch)
            try? JSONEncoder().encode(value).write(to: Self.progressURL, options: .atomic)
            await progress(value)
        }
        do {
            // Exercise durable stop/reopen before the long run, then verify the immutable prefix.
            let stopped = try await CheckpointedTranscription.run(source: source, windows: windows, store: store, provider: provider,
                                                                  scratchRoot: scratch, stopAfterNewWindows: mode == "long" ? 2 : nil, progress: notify)
            // Hash each complete envelope individually: never materialize a whole transcript.
            let prefix = try (0..<stopped.completed).map { index in
                TranscriptCheckpointStore.digest(try Data(contentsOf: root.appending(path: "window-\(index).json")))
            }
            let reopened = try TranscriptCheckpointStore(root: root, identity: identity)
            let result = stopped.paused ? try await CheckpointedTranscription.run(source: source, windows: windows, store: reopened,
                                                                                 provider: provider, scratchRoot: scratch, progress: notify) : stopped
            var preserved = true
            for (index, digest) in prefix.enumerated() {
                let current = try Data(contentsOf: root.appending(path: "window-\(index).json"))
                if TranscriptCheckpointStore.digest(current) != digest { preserved = false }
            }
            guard preserved, result.completed == windows.count else { throw TranscriptError.corruptCheckpoint }
            var decode = 0.0, analysis = 0.0, segments = 0, units = 0, untimed = 0, gaps = 0, ownedCount = 0
            var gapRanges: [AudioTimeRange] = []
            let derived = root.appending(path: TranscriptStitcher.version)
            try FileManager.default.createDirectory(at: derived, withIntermediateDirectories: true)
            var previousBoundary: TranscriptBoundary?
            for (index, window) in windows.enumerated() {
                try Task.checkCancellation()
                guard let value = try await reopened.read(window) else { throw TranscriptError.corruptCheckpoint }
                decode += value.decodeSeconds; analysis += value.analysisSeconds
                segments += value.segments.count; units += value.units.count
                untimed += value.segments.reduce(0) { $0 + $1.untimedCharacters }
                var nextBoundary: TranscriptBoundary?
                if index + 1 < windows.count, let next = try await reopened.read(windows[index + 1]) {
                    nextBoundary = try TranscriptStitcher.boundary(value, next)
                    if let gap = nextBoundary?.gap { gaps += 1; gapRanges.append(gap) }
                    try JSONEncoder().encode(nextBoundary).write(to: derived.appending(path: "boundary-\(index).json"), options: .atomic)
                }
                let lower = previousBoundary?.rightStart ?? value.inputRange.start
                let upper = nextBoundary?.leftEnd ?? value.inputRange.end
                let owned = value.units.filter { $0.range.start >= lower && $0.range.end <= upper }
                ownedCount += owned.count
                try JSONEncoder().encode(owned).write(to: derived.appending(path: "owned-\(index).json"), options: .atomic)
                previousBoundary = nextBoundary
            }
            guard units > 0 else { throw SpeechProviderError.invalidTiming }
            guard try FileManager.default.contentsOfDirectory(atPath: scratch.path).isEmpty else { throw TranscriptError.invalidData }
            let elapsed = Self.seconds(start.duration(to: .now))
            let offlineVerified = network?.finish() ?? false
            guard mode != "offline" || offlineVerified else { throw TranscriptError.invalidData }
            let report = BenchmarkReport(schema: 2, mode: mode, provider: provider.signature, audioSeconds: duration,
                                         invocationWallSeconds: elapsed, newlyProcessedAudioSeconds: newAudioSeconds,
                                         invocationRealTimeFactor: newAudioSeconds > 0 ? elapsed / newAudioSeconds : nil,
                                         fullPreparationRealTimeFactor: preexisting.isEmpty ? elapsed / duration : nil,
                                         cumulativeDecodeSeconds: decode, cumulativeAnalysisSeconds: analysis, previouslyCompleted: preexisting.count,
                                         completed: result.completed, reused: result.reused, rawFinalSegments: segments, rawTimedRunsIncludingOverlap: units, ownedTimedRuns: ownedCount,
                                         untimedCharacters: untimed, uncertainBoundaries: gaps, uncertainUnionSeconds: try TranscriptStitcher.mergedGaps(gapRanges).reduce(0) { $0 + $1.end - $1.start },
                                         verifiedUnchangedCheckpoints: prefix.count, stopResumeExercised: stopped.paused, stopResumePreserved: stopped.paused ? preserved : nil, sourceBytes: try source.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0,
                                         checkpointBytes: try Self.diskBytes(root), maximumScratchBytes: await scratchMeter.maximum,
                                         resources: await sampler.finish(), offlinePathUnsatisfied: offlineVerified)
            try JSONEncoder().encode(report).write(to: Self.reportURL(mode), options: .atomic)
            return report
        } catch {
            _ = await sampler.finish()
            throw error
        }
    }

    private static func fingerprint(_ url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var digest = SHA256()
        while true {
            try Task.checkCancellation()
            let data = try handle.read(upToCount: 1_048_576) ?? Data()
            if data.isEmpty { break }
            digest.update(data: data)
        }
        return digest.finalize().map { String(format: "%02x", $0) }.joined()
    }
    private static func diskBytes(_ root: URL) throws -> Int {
        guard let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) else { throw TranscriptError.invalidData }
        var total = 0
        for case let url as URL in files {
            let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
            if values.isRegularFile == true { total += values.fileSize ?? 0 }
        }
        return total
    }
    private static func seconds(_ duration: Duration) -> Double {
        Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
    }
}
#endif
