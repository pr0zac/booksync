#if DEBUG
import AVFoundation
import BookSyncAlignment
import BookSyncPublication
import Foundation
import Testing
import UIKit
@testable import BookSync

private final class LargeBookFixtureToken: NSObject {}
private struct LargeBookPlan: Decodable {
    let schemaVersion: Int
    let runPrivateLargeBook: Bool
    let removePlanAfterRun: Bool?
}

// All report values are numeric. Phase identifies the last entered operation;
// status is 0 while running, 1 on completion, and 2 on a caught failure.
private struct LargeBookReport: Encodable {
    var schemaVersion = 1, phase = 0, status = 0
    var sentenceCount = 0, resourceCount = 0, tokenCount = 0
    var openSeconds = 0.0, indexSeconds = 0.0
    var baselinePeakBytes: Int64 = 0, finalPeakBytes: Int64 = 0
    var thermalState = 0, chargingStart = 0, chargingEnd = 0
    var batteryStart: Float = -1, batteryEnd: Float = -1
    var navigationSeconds: [Double] = [], navigationSuccess: [Int] = []
    var audioDuration = 0.0, audioTargets: [Double] = [], audioActual: [Double] = []
    var audioAdvance: [Double] = [], audioSeconds: [Double] = []
}

@MainActor
@Suite(.serialized)
struct LargeBookCompatibilityTests {
    private enum Stop: Error { case failed }
    private nonisolated static var documents: URL { URL.documentsDirectory }
    private nonisolated static var plan: LargeBookPlan? {
        let url = documents.appending(path: "LargeBookCheckPlan.json")
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: 4097), data.count <= 4096,
              let plan = try? JSONDecoder().decode(LargeBookPlan.self, from: data) else { return nil }
        return plan.schemaVersion == 1 && plan.runPrivateLargeBook ? plan : nil
    }

    @Test("Generated book and audio exercise native capacity path", .timeLimit(.minutes(5)))
    func generatedFixture() async throws {
        let bundle = Bundle(for: LargeBookFixtureToken.self)
        guard let book = bundle.url(forResource: "SourceMapping3", withExtension: "epub"),
              let audio = bundle.url(forResource: "AudioPulses", withExtension: "mp3") else {
            Issue.record("fixture-missing"); throw Stop.failed
        }
        try await run(book: book, audio: audio, reportURL: nil)
    }

    @Test("Explicit private large-book native capacity check", .enabled(if: plan != nil), .timeLimit(.minutes(5)))
    func privateBook() async throws {
        guard let plan = Self.plan else { throw Stop.failed }
        defer {
            if plan.removePlanAfterRun == true {
                try? FileManager.default.removeItem(at: Self.documents.appending(path: "LargeBookCheckPlan.json"))
            }
        }
        let root = URL.applicationSupportDirectory.appending(path: "LargeBookCheck", directoryHint: .isDirectory)
        try await run(book: root.appending(path: "Book.epub"), audio: root.appending(path: "Audio.mp3"),
                      reportURL: Self.documents.appending(path: "LargeBookCheckReport.json"))
    }

    private func run(book: URL, audio: URL, reportURL: URL?) async throws {
        var report = LargeBookReport()
        let sampler = BenchmarkSampler()
        sampler.start()
        var resources = sampler.finish()
        report.baselinePeakBytes = resources.processPeakResidentBytes
        sampler.start()
        let oldIdle = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
        var player: DemoPlayer?
        var window: UIWindow?
        var oldWindow: UIWindow?
        defer {
            player?.close()
            window?.rootViewController = nil
            window?.isHidden = true
            oldWindow?.makeKeyAndVisible()
            UIApplication.shared.isIdleTimerDisabled = oldIdle
            resources = sampler.finish()
            report.finalPeakBytes = resources.processPeakResidentBytes
            report.thermalState = resources.maximumThermalState
            report.chargingStart = resources.chargingStart; report.chargingEnd = resources.chargingEnd
            report.batteryStart = resources.batteryStart; report.batteryEnd = resources.batteryEnd
            if let reportURL { try? write(report, to: reportURL) }
        }
        func checkpoint(_ phase: Int) throws {
            report.phase = phase
            if let reportURL { try write(report, to: reportURL) }
        }
        do {
            try checkpoint(1)
            var start = Date()
            let session = try await PublicationSession.open(file: book)
            report.openSeconds = Date().timeIntervalSince(start)
            report.sentenceCount = session.sentences.count
            // Preserve first occurrence order, rather than exposing resource names.
            var seen = Set<String>()
            let representatives = session.sentences.filter { seen.insert($0.href).inserted }
            report.resourceCount = representatives.count
            try checkpoint(2)
            start = Date()
            let index = try BookAnchorIndex(sentences: session.sentences.map(AlignmentSentence.init))
            report.indexSeconds = Date().timeIntervalSince(start)
            report.tokenCount = index.tokens.count
            guard !representatives.isEmpty, index.sentences.count == report.sentenceCount else { throw Stop.failed }
            try checkpoint(3)
            guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { throw Stop.failed }
            oldWindow = scene.windows.first(where: \.isKeyWindow)
            let mounted = UIWindow(windowScene: scene)
            window = mounted
            let navigator = try session.makeNavigator()
            defer { session.detach(from: navigator) }
            mounted.rootViewController = navigator; mounted.makeKeyAndVisible()
            let positions = Array(Set([0, representatives.count / 2, representatives.count - 1])).sorted()
            for position in positions {
                start = Date()
                let sentence = representatives[position]
                try await session.go(to: sentence.id, in: navigator, origin: .restoration)
                let script = try PreciseSentenceScript.make(sentence: sentence, scroll: false, follow: false, compareHighlight: true)
                let result = try await navigator.evaluateJavaScript(script).get() as? [String: Any]
                let exact = result?["ok"] as? Bool == true
                report.navigationSeconds.append(Date().timeIntervalSince(start))
                report.navigationSuccess.append(exact ? 1 : 0)
                try checkpoint(3)
                guard exact else { throw Stop.failed }
            }
            // Keep the complete index alive throughout navigation.
            guard index.tokens.count == report.tokenCount else { throw Stop.failed }
            try checkpoint(4)
            let duration = try await AVURLAsset(url: audio).load(.duration).seconds
            guard duration.isFinite, duration > 2 else { throw Stop.failed }
            report.audioDuration = duration
            let audioPlayer = DemoPlayer(url: audio)
            player = audioPlayer
            for target in [0.1, duration / 2, duration - 1.0] {
                start = Date()
                let success = await audioPlayer.seek(target)
                let actual = audioPlayer.time
                guard success, abs(actual - target) < 0.1 else { throw Stop.failed }
                try audioPlayer.play()
                try await Task.sleep(for: .milliseconds(500))
                audioPlayer.player.pause()
                let advance = audioPlayer.time - actual
                report.audioTargets.append(target); report.audioActual.append(actual)
                report.audioAdvance.append(advance); report.audioSeconds.append(Date().timeIntervalSince(start))
                try checkpoint(4)
                guard advance > 0.05 else { throw Stop.failed }
            }
            report.status = 1
            try checkpoint(5)
        } catch {
            report.status = 2
            Issue.record("large-book-check-failed")
            throw Stop.failed
        }
    }

    private func write(_ report: LargeBookReport, to url: URL) throws {
        let data = try JSONEncoder().encode(report)
        try data.write(to: url, options: .atomic)
    }
}
#endif
