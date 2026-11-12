import AVFoundation
import BookSyncAudio
import BookSyncCore
import Foundation
import Speech
import Synchronization

enum SpeechProviderError: Error { case unavailable, modelNotInstalled, busy, invalidTiming, thermalPressure, engine(String, Int) }

private final class AnalyzerCancellation: Sendable {
    private struct State { var task: Task<Void, Never>?; var thermal = false }
    private let pending = Mutex(State())
    func cancel(_ analyzer: SpeechAnalyzer, thermal: Bool = false) {
        pending.withLock { state in
            state.thermal = state.thermal || thermal
            if state.task == nil { state.task = Task { await analyzer.cancelAndFinishNow() } }
        }
    }
    var thermal: Bool { pending.withLock { $0.thermal } }
    func finish() async { await pending.withLock { $0.task }?.value }
}

/// File-only, local transcription. No microphone or legacy recognition service.
actor AppleTranscriptionProvider: TimedTranscriptionProvider {
    nonisolated let signature = "apple-speechtranscriber-v1|en_US|audioTimeRange|" + ProcessInfo.processInfo.operatingSystemVersionString
    private var busy = false

    func prepareAssets(allowDownload: Bool) async throws {
        guard !busy else { throw SpeechProviderError.busy }
        busy = true
        defer { busy = false }
        let (locale, module) = try await makeModule()
        if allowDownload {
            _ = try await AssetInventory.reserve(locale: locale)
            if let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
                try await request.downloadAndInstall()
            }
        }
        guard await AssetInventory.status(forModules: [module]) == .installed else { throw SpeechProviderError.modelNotInstalled }
    }

    private func makeModule() async throws -> (Locale, SpeechTranscriber) {
        guard SpeechTranscriber.isAvailable,
              let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US")) else {
            throw SpeechProviderError.unavailable
        }
        return (locale, SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [], attributeOptions: [.audioTimeRange]))
    }

    func transcribe(source: URL, window: TranscriptionWindow, scratchRoot: URL,
                    progress: @escaping @Sendable (TranscriptionStage) async -> Void) async throws -> WindowTranscript {
        guard !busy else { throw SpeechProviderError.busy }
        busy = true
        defer { busy = false }
        try Task.checkCancellation()
        guard ProcessInfo.processInfo.thermalState.rawValue < ProcessInfo.ThermalState.serious.rawValue else { throw SpeechProviderError.thermalPressure }
        let (_, module) = try await makeModule()
        guard await AssetInventory.status(forModules: [module]) == .installed else { throw SpeechProviderError.modelNotInstalled }
        try FileManager.default.createDirectory(at: scratchRoot, withIntermediateDirectories: true)
        let destination = scratchRoot.appending(path: UUID().uuidString + ".caf")
        defer { try? FileManager.default.removeItem(at: destination) }
        await progress(.decoding)
        let clock = ContinuousClock(), decodeStart = ContinuousClock.now
        // Actor execution stays off the UI actor; synchronous decoding sees this task's cancellation.
        let decoded = try AudioDecoder.decode(source: source, range: window.decoded, destination: destination)
        let decodeSeconds = Self.seconds(decodeStart.duration(to: clock.now))
        let inputRange = try AudioTimeRange(start: decoded.sourceStart, end: decoded.sourceStart + decoded.duration)
        let analyzer = SpeechAnalyzer(modules: [module])
        let collector = Task { () throws -> [TranscriptSegment] in
            var segments: [TranscriptSegment] = []
            for try await result in module.results where result.isFinal {
                try Task.checkCancellation()
                let text = String(result.text.characters)
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { continue }
                let range = try Self.originalRange(result.range, origin: decoded.sourceStart, duration: decoded.duration)
                var units: [TranscriptUnit] = [], untimed = 0
                for run in result.text.runs {
                    let value = String(result.text[run.range].characters)
                    guard value.contains(where: { $0.isLetter || $0.isNumber }) else { continue }
                    if let timing = run.audioTimeRange, timing.duration.seconds > 0 {
                        units.append(TranscriptUnit(text: value, range: try Self.originalRange(timing, origin: decoded.sourceStart, duration: decoded.duration)))
                    } else { untimed += value.count }
                }
                if segments.isEmpty { await progress(.receiving) }
                segments.append(TranscriptSegment(text: text, range: range, runs: units, untimedCharacters: untimed))
            }
            return segments
        }
        let analysisStart = clock.now
        let cancellation = AnalyzerCancellation()
        let thermalWatch = Task {
            while !Task.isCancelled {
                if ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue {
                    cancellation.cancel(analyzer, thermal: true)
                    return
                }
                try? await Task.sleep(for: .seconds(1))
            }
        }
        defer { thermalWatch.cancel() }
        do {
            return try await withTaskCancellationHandler {
                await progress(.analyzing)
                try Task.checkCancellation()
                if let lastSample = try await analyzer.analyzeSequence(from: AVAudioFile(forReading: decoded.url)) {
                    try Task.checkCancellation()
                    guard !cancellation.thermal else { throw SpeechProviderError.thermalPressure }
                    await progress(.finalizing)
                    try await analyzer.finalizeAndFinish(through: lastSample)
                } else {
                    throw SpeechProviderError.invalidTiming
                }
                let segments = try await collector.value
                try Task.checkCancellation()
                guard !cancellation.thermal else { throw SpeechProviderError.thermalPressure }
                let value = WindowTranscript(window: window, inputRange: inputRange, segments: segments,
                                             decodeSeconds: decodeSeconds, analysisSeconds: Self.seconds(analysisStart.duration(to: clock.now)))
                try value.validate(expected: window)
                return value
            } onCancel: {
                cancellation.cancel(analyzer)
            }
        } catch {
            cancellation.cancel(analyzer)
            await cancellation.finish()
            collector.cancel()
            _ = try? await collector.value
            if cancellation.thermal { throw SpeechProviderError.thermalPressure }
            if Task.isCancelled || error is CancellationError { throw CancellationError() }
            if error is TranscriptError || error is SpeechProviderError { throw error }
            let code = error as NSError
            throw SpeechProviderError.engine(code.domain, code.code)
        }
    }

    private nonisolated static func originalRange(_ range: CMTimeRange, origin: Double, duration: Double) throws -> AudioTimeRange {
        let start = range.start.seconds, end = range.end.seconds
        guard start.isFinite, end.isFinite, start >= 0, end > start, end <= duration + 0.001 else { throw SpeechProviderError.invalidTiming }
        return try AudioTimeRange(start: origin + start, end: origin + min(end, duration))
    }

    private nonisolated static func seconds(_ duration: Duration) -> Double {
        Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
    }
}
