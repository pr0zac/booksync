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
final class BenchmarkSampler {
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

private struct BenchmarkInterruption: Encodable {
    let mode: String
    let occurredAtUnixSeconds: Double
    let elapsedSeconds: Double
    let reason: String
    let errorDomain: String
    let errorCode: Int
    let completedCheckpoints: Int?
    let remainingScratchBytes: Int?
    let resources: BenchmarkResources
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

    static func interruptionURL(_ mode: String) -> URL { URL.documentsDirectory.appending(path: "TranscriptionInterruption-\(mode).json") }

    func run(mode: String, runNamespace: String? = nil, progress: @escaping @Sendable (BenchmarkProgress) async -> Void) async throws -> BenchmarkReport {
        guard runNamespace == nil || (!runNamespace!.isEmpty && runNamespace!.utf8.count <= 128) else { throw TranscriptError.invalidData }
        guard let sample = TranscriptionBenchmarkSample(rawValue: mode) else { throw TranscriptError.invalidData }
        let network = sample.requiresOffline ? BenchmarkNetwork() : nil
        defer { _ = network?.finish() }
        if let network { guard await network.start() else { throw TranscriptError.invalidData } }
        let source = URL.cachesDirectory.appending(path: sample.filename)
        let file = try AVAudioFile(forReading: source)
        let available = Double(file.length) / file.processingFormat.sampleRate
        let duration = try sample.duration(available: available)
        let provider = AppleTranscriptionProvider()
        try await provider.prepareAssets(allowDownload: false)
        let windows = try TranscriptionWindows.plan(duration: duration)
        let fingerprint = try FileFingerprint.sha256(source)
        let namespace = sample.requiresOffline ? UUID().uuidString : runNamespace ?? "persistent"
        let identity = TranscriptCheckpointStore.digest(Data("\(fingerprint)|\(provider.signature)|\(duration)|300|5|raw-v1|\(namespace)".utf8))
        let root = URL.applicationSupportDirectory.appending(path: "TranscriptionBenchmark/\(identity)")
        let store = try TranscriptCheckpointStore(root: root, identity: identity)
        let scratch = root.appending(path: "scratch")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        // No run survives a process restart; these are exclusively owned scratch files.
        for url in try FileManager.default.contentsOfDirectory(at: scratch, includingPropertiesForKeys: nil) { try FileManager.default.removeItem(at: url) }
        let manifest = ["sourceSHA256": fingerprint, "provider": provider.signature, "plan": "\(duration)|300|5|raw-v1", "experimentNamespace": namespace]
        try JSONEncoder().encode(manifest).write(to: root.appending(path: "manifest.json"), options: .atomic)
        var preexisting = Set<Int>()
        for window in windows {
            try await store.recoverCorrupt(window)
            if try await store.read(window) != nil { preexisting.insert(window.index) }
        }
        let newAudioSeconds = windows.filter { !preexisting.contains($0.index) }.reduce(0) { $0 + $1.owned.end - $1.owned.start }
        try? FileManager.default.removeItem(at: Self.interruptionURL(mode))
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
                                                                  scratchRoot: scratch, stopAfterNewWindows: sample.exercisesResume ? 2 : nil, progress: notify)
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
            guard !sample.requiresOffline || offlineVerified else { throw TranscriptError.invalidData }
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
            try Self.archive(report, root: root, kind: "completed")
            try JSONEncoder().encode(report).write(to: Self.reportURL(mode), options: .atomic)
            try? FileManager.default.removeItem(at: Self.interruptionURL(mode))
            return report
        } catch {
            let code = error as NSError
            let files = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            let reason = error is CancellationError || Task.isCancelled ? "cancelled" :
                (error as? SpeechProviderError).map { if case .thermalPressure = $0 { "thermalPressure" } else { "failed" } } ?? "failed"
            let interruption = BenchmarkInterruption(mode: mode, occurredAtUnixSeconds: Date().timeIntervalSince1970, elapsedSeconds: Self.seconds(start.duration(to: .now)),
                reason: reason, errorDomain: code.domain, errorCode: code.code,
                completedCheckpoints: files?.filter { $0.lastPathComponent.hasPrefix("window-") && $0.pathExtension == "json" }.count,
                remainingScratchBytes: try? Self.diskBytes(scratch), resources: await sampler.finish())
            try? Self.archive(interruption, root: root, kind: "interrupted")
            try? JSONEncoder().encode(interruption).write(to: Self.interruptionURL(mode), options: .atomic)
            throw error
        }
    }

    private static func archive<T: Encodable>(_ value: T, root: URL, kind: String) throws {
        let directory = root.appending(path: "reports")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: directory.appending(path: "\(kind)-\(UUID().uuidString).json"), options: .atomic)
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
