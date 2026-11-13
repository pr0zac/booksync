import AVFoundation
import BookSyncAudio
import BookSyncCore
import Foundation
import Speech
import Testing
import UIKit

enum DeviceExperiments {
    static let physicalDevice: Bool = {
        #if targetEnvironment(simulator)
        false
        #else
        true
        #endif
    }()

    private static func permits(_ key: String) -> Bool {
        let url = URL.documentsDirectory.appending(path: "TranscriptionExperimentPlan.json")
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 4096,
              let data = try? Data(contentsOf: url),
              let value = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        return value["schemaVersion"] as? Int == 1 && value[key] as? Bool == true
    }

    static var installRequested: Bool { permits("installModel") }
    static var publicSamplesRequested: Bool { permits("runPublicSamples") }
    static var privateSamplesRequested: Bool { permits("runPrivateSamples") }

    static var shortRequested: Bool {
        physicalDevice && privateSamplesRequested && FileManager.default.fileExists(
            atPath: URL.cachesDirectory.appending(path: "TranscriptionShort.mp3").path)
    }
}

/// A capability experiment, not an assertion that every iPhone supports the engine.
@MainActor
@Suite(.serialized)
struct TranscriptionExperiments {
    @Test("Collect finalized timed results from an explicitly supplied private short sample",
          .enabled(if: DeviceExperiments.shortRequested), .timeLimit(.minutes(2)))
    func shortSample() async throws {
        let previousIdleTimer = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
        defer { UIApplication.shared.isIdleTimerDisabled = previousIdleTimer }
        let source = URL.cachesDirectory.appending(path: "TranscriptionShort.mp3")
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let destination = directory.appending(path: "short.caf")
        let decoded = try await Task.detached {
            try AudioDecoder.decode(source: source, range: AudioTimeRange(start: 0, end: 60), destination: destination)
        }.value
        let locale = try #require(await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US")))
        let module = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [],
                                       attributeOptions: [.audioTimeRange])
        try #require(await AssetInventory.status(forModules: [module]) == .installed)
        let analyzer = SpeechAnalyzer(modules: [module])
        let collector = Task { @MainActor in
            var values: [String: Double] = ["finalResults": 0, "timedRuns": 0, "characters": 0,
                                             "firstTime": 1e100, "lastTime": 0, "invalidTimes": 0]
            for try await result in module.results where result.isFinal {
                values["finalResults", default: 0] += 1
                values["characters", default: 0] += Double(result.text.characters.count)
                for run in result.text.runs {
                    guard let time = run.audioTimeRange else { continue }
                    values["timedRuns", default: 0] += 1
                    let start = time.start.seconds, end = time.end.seconds
                    if !start.isFinite || !end.isFinite || start < 0 || end < start || end > decoded.duration + 0.01 {
                        values["invalidTimes", default: 0] += 1
                    } else {
                        values["firstTime"] = min(values["firstTime"] ?? start, start)
                        values["lastTime"] = max(values["lastTime"] ?? end, end)
                    }
                }
            }
            return values
        }
        let clock = ContinuousClock(), start = ContinuousClock.now
        do {
            if let last = try await analyzer.analyzeSequence(from: AVAudioFile(forReading: decoded.url)) {
                try await analyzer.finalizeAndFinish(through: last)
            } else { await analyzer.cancelAndFinishNow() }
            var report = try await collector.value
            let elapsed = start.duration(to: clock.now).components
            report["analysisSeconds"] = Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
            report["audioSeconds"] = decoded.duration
            #expect(report["finalResults", default: 0] > 0)
            #expect(report["timedRuns", default: 0] > 0)
            #expect(report["invalidTimes"] == 0)
            Attachment.record(try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]),
                              named: "ShortTranscriptionMetrics.json")
        } catch {
            await analyzer.cancelAndFinishNow()
            collector.cancel()
            _ = try? await collector.value
            let error = error as NSError
            Issue.record("Short transcription failed: \(error.domain) / \(error.code)")
        }
    }

    @Test("Record local timed-transcription capability without audio or permissions",
          .enabled(if: DeviceExperiments.physicalDevice), .timeLimit(.minutes(1)))
    func capability() async throws {
        var report: [String: String] = [
            "engineAvailable": String(SpeechTranscriber.isAvailable),
            "os": ProcessInfo.processInfo.operatingSystemVersionString,
            "thermalState": String(ProcessInfo.processInfo.thermalState.rawValue),
            "microphoneAccessRequested": "false",
            "legacySpeechAuthorizationRequested": "false",
            "audioProvided": "false",
        ]
        if SpeechTranscriber.isAvailable,
           let locale = await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US")) {
            report["locale"] = locale.identifier
            let module = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [],
                                           attributeOptions: [.audioTimeRange])
            report["modelStatus"] = String(describing: await AssetInventory.status(forModules: [module]))
            if let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [module]) {
                report["sampleRate"] = String(format.sampleRate)
                report["channels"] = String(format.channelCount)
            }
        }
        let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
        Attachment.record(data, named: "TranscriptionCapability.json")
    }

    @Test("Install the English model only with an explicit local experiment plan",
          .enabled(if: DeviceExperiments.physicalDevice && DeviceExperiments.installRequested),
          .timeLimit(.minutes(10)))
    func installModel() async throws {
        let previousIdleTimer = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
        defer { UIApplication.shared.isIdleTimerDisabled = previousIdleTimer }
        try #require(SpeechTranscriber.isAvailable)
        let locale = try #require(await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: "en-US")))
        let module = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [],
                                       attributeOptions: [.audioTimeRange])
        _ = try await AssetInventory.reserve(locale: locale)
        let clock = ContinuousClock()
        let start = clock.now
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [module]) {
            let progressTask = Task { @MainActor in
                while !Task.isCancelled {
                    let fraction = request.progress.fractionCompleted
                    let value: [String: Any] = ["fraction": fraction.isFinite ? fraction : 0,
                                               "completed": request.progress.completedUnitCount,
                                               "total": request.progress.totalUnitCount]
                    if let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]) {
                        try? data.write(to: URL.documentsDirectory.appending(path: "TranscriptionModelProgress.json"), options: .atomic)
                    }
                    try? await Task.sleep(for: .seconds(2))
                }
            }
            defer { progressTask.cancel() }
            try await request.downloadAndInstall()
        }
        let status = await AssetInventory.status(forModules: [module])
        #expect(status == .installed)
        let elapsed = start.duration(to: clock.now).components
        let report: [String: Any] = ["modelStatus": String(describing: status),
                                     "elapsedSeconds": Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18,
                                     "locale": locale.identifier, "audioProvided": false]
        Attachment.record(try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]),
                          named: "TranscriptionModelInstallation.json")
    }
}
