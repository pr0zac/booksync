#if DEBUG
import BookSyncAlignment
import BookSyncCore
import Foundation
import AVFoundation
import SwiftUI
import UIKit
import Testing
@testable import BookSync

@MainActor
@Suite(.serialized)
struct DemoBookLoaderTests {
    private enum ActivationFailure: Error, Equatable { case denied }

    @Test("Audio activation failure leaves the real player paused and does not release an unowned session")
    func activationFailure() throws {
        var activations = 0, releases = 0
        let player = DemoPlayer(url: URL(fileURLWithPath: "/nonexistent-demo-audio"), activateSession: {
            activations += 1; throw ActivationFailure.denied
        }, deactivateSession: { releases += 1 })
        #expect(activations == 0)
        #expect(throws: ActivationFailure.denied) { try player.play() }
        #expect(activations == 1)
        #expect(!player.playing)
        player.close()
        #expect(releases == 0)
    }
    @Test("Explicit play activates again and cleanup releases the owned audio session once")
    func activationLifecycle() throws {
        var activations = 0, releases = 0
        let player = DemoPlayer(url: URL(fileURLWithPath: "/nonexistent-demo-audio"), activateSession: {
            activations += 1
        }, deactivateSession: { releases += 1 })
        #expect(activations == 0)
        try player.play()
        player.player.pause()
        try player.play()
        #expect(activations == 2)
        player.close(); player.close()
        #expect(releases == 1)
    }
    @Test("Alice demo switches real reader and player without losing paused time",
          .enabled(if: DeviceExperiments.publicSamplesRequested), .timeLimit(.minutes(3)))
    func aliceDemo() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        let model = OneBookDemoModel()
        let host = UIHostingController(rootView: NavigationStack { OneBookDemoView(model: model) })
        window.rootViewController = host; window.makeKeyAndVisible()
        defer { model.close(); window.isHidden = true; old?.makeKeyAndVisible() }
        model.load()
        for _ in 0..<600 where model.loading { try await Task.sleep(for: .milliseconds(100)) }
        let navigator = try #require(model.navigator, "Demo load failed: \(model.message)")
        model.firstMapped()
        _ = try #require(model.readerSentence)
        // A same-run-loop Read supersedes Listen before its seek task starts.
        let beforeSupersededSeek = model.actualAudioTime
        model.playPause(); model.read()
        try await Task.sleep(for: .milliseconds(500))
        #expect(!model.playing)
        #expect(abs(model.actualAudioTime - beforeSupersededSeek) < 0.02)
        model.firstMapped()
        for _ in 0..<200 {
            if case let .success(value) = await navigator.evaluateJavaScript("CSS.highlights?.has('booksync-current')"), value as? Bool == true { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        model.playPause()
        for _ in 0..<200 where model.seeking || !model.playing { try await Task.sleep(for: .milliseconds(100)) }
        #expect(model.playing)
        let start = model.actualAudioTime
        try await Task.sleep(for: .seconds(1))
        #expect(model.actualAudioTime > start)
        var highlighted = false
        for _ in 0..<100 {
            if model.mapped, case let .success(value) = await navigator.evaluateJavaScript("CSS.highlights?.has('booksync-current')"), value as? Bool == true {
                highlighted = true; break
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(highlighted)
        let image = UIGraphicsImageRenderer(bounds: host.view.bounds).image { _ in
            _ = host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
        if let data = image.pngData() { Attachment.record(data, named: "Alice-demo-highlight.png") }
        let map = try #require(model.alignmentMap)
        let currentSentence = map.sentence(at: model.actualAudioTime)
        let boundary = try #require(map.spans.first {
            $0.range.start > model.actualAudioTime + 1 && $0.sentenceID != currentSentence &&
            map.sentence(at: $0.range.start + 1) == $0.sentenceID &&
            map.sentence(at: $0.range.start - 0.4) != $0.sentenceID
        })
        let source = try #require(model.publicationSession?.sentences.first { $0.id == boundary.sentenceID })
        let exactRange = try PreciseSentenceScript.make(sentence: source, scroll: false, follow: false, compareHighlight: true)
        model.seek(to: boundary.range.start - 0.5)
        for _ in 0..<200 where model.seeking { try await Task.sleep(for: .milliseconds(25)) }
        #expect(model.actualAudioTime < boundary.range.start)
        var followedBoundary = false
        for _ in 0..<100 {
            if model.actualAudioTime >= boundary.range.start,
               case let .success(value) = await navigator.evaluateJavaScript(exactRange),
               let result = value as? [String: Any], result["ok"] as? Bool == true {
                followedBoundary = true; break
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(followedBoundary, "Playback must replace the highlight with the next exact source range")
        // A newer audio operation must supersede an unfinished sentence choice.
        model.chooseVisible()
        model.seek(to: boundary.range.start + 0.2)
        try await Task.sleep(for: .seconds(1))
        #expect(model.authority == .listening)
        #expect(model.actualAudioTime >= boundary.range.start + 0.2)
        // Restore a mapped position, then issue Return while Choose is pending.
        model.firstMapped(); model.playPause()
        for _ in 0..<200 where model.seeking || !model.playing { try await Task.sleep(for: .milliseconds(50)) }
        for _ in 0..<100 where !model.mapped { try await Task.sleep(for: .milliseconds(50)) }
        #expect(model.mapped)
        model.chooseVisible(); model.returnToNarration()
        try await Task.sleep(for: .seconds(1))
        #expect(model.authority == .listening)
        #expect(model.following)
        model.chooseVisible(); model.pause()
        try await Task.sleep(for: .seconds(1))
        #expect(model.authority == .listening)
        #expect(!model.playing)
        model.playPause()
        for _ in 0..<200 where model.seeking || !model.playing { try await Task.sleep(for: .milliseconds(50)) }
        model.chooseVisible(); model.pause(reason: "Playback interrupted")
        try await Task.sleep(for: .seconds(1))
        #expect(model.authority == .listening)
        #expect(!model.playing)
        model.playPause()
        for _ in 0..<200 where model.seeking || !model.playing { try await Task.sleep(for: .milliseconds(50)) }
        model.read()
        let paused = model.actualAudioTime
        try await Task.sleep(for: .milliseconds(300))
        #expect(!model.playing)
        #expect(abs(model.actualAudioTime - paused) < 0.02)
        model.playPause()
        for _ in 0..<200 where model.seeking || !model.playing { try await Task.sleep(for: .milliseconds(50)) }
        #expect(model.playing)
        #expect(abs(model.actualAudioTime - paused) < 0.6)
        model.read()
        let previous = try #require(model.readerSentence)
        for _ in 0..<10 {
            model.page(true)
            #expect(model.resolvingPage)
            model.playPause()
            #expect(!model.playing)
            try await Task.sleep(for: .seconds(2))
            if model.readerSentence != previous, model.readerTarget != nil { break }
        }
        let selected = try #require(model.readerSentence)
        #expect(selected != previous)
        let target = try #require(model.readerTarget)
        model.playPause()
        for _ in 0..<200 where model.seeking || !model.playing { try await Task.sleep(for: .milliseconds(50)) }
        #expect(model.playing)
        #expect(abs(model.actualAudioTime - target) < 0.6)
    }
    @Test("Local player seeks generated audio and does not autoplay")
    func localPlayer() async throws {
        let session = AVAudioSession.sharedInstance()
        let oldCategory = session.category, oldMode = session.mode, oldOptions = session.categoryOptions
        defer { try? session.setCategory(oldCategory, mode: oldMode, options: oldOptions) }
        try session.setCategory(.ambient)
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: url) }
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1))
        do {
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44100 * 3))
            buffer.frameLength = buffer.frameCapacity
            try file.write(from: buffer)
        }
        let player = DemoPlayer(url: url)
        defer { player.close() }
        #expect(!player.playing)
        #expect(session.category == .ambient)
        #expect(await player.seek(1.25))
        #expect(abs(player.time - 1.25) < 0.02)
        #expect(!player.playing)
        try player.play()
        #expect(session.category == .playback)
        try await Task.sleep(for: .milliseconds(300))
        player.player.pause()
        #expect(player.time >= 1.25)
        #expect(!player.playing)
    }
    @Test("Missing cached Alice media fails before alignment")
    func missingMedia() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        #expect(throws: DemoBookLoaderError.missingMedia) {
            try DemoBookLoader.requireMedia(in: directory)
        }
    }

    @Test("Cancellation takes precedence over input access")
    func cancellation() async throws {
        let job = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await DemoBookLoader.loadAlice()
        }
        await #expect(throws: CancellationError.self) { try await job.value }
    }

    @Test("Opt-in prepared Alice opens with all saved windows", .enabled(if: DeviceExperiments.publicSamplesRequested), .timeLimit(.minutes(3)))
    func preparedAlice() async throws {
        let loaded = try await DemoBookLoader.loadAlice()
        let report = try JSONDecoder().decode(AlignmentBenchmarkReport.self, from: Data(contentsOf: AlignmentBenchmark.reportURL(.publicAlice)))
        #expect(report.processedWindows == 34)
        #expect(loaded.map.provenance == report.provenance)
        let identity = "db2903f543b34021aaff7f34c5ff591a35b2a48c8572e5391dc576f53711a18c"
        let manifestURL = URL.applicationSupportDirectory.appending(path: "TranscriptionBenchmark/\(identity)/manifest.json")
        let manifest = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: manifestURL)) as? [String: String])
        #expect(loaded.map.provenance.transcriptIdentity == identity)
        #expect(loaded.map.provenance.transcriptionSignature == manifest["provider"])
        #expect(!loaded.session.sentences.isEmpty)
        #expect(loaded.audioURL.lastPathComponent == "AlignmentAlice.mp3")
    }

    @Test("Saved checkpoint manifest binds audio, plan, namespace, and directory identity")
    func savedManifest() throws {
        let hash = String(repeating: "a", count: 64)
        let manifest = Data(#"{"sourceSHA256":""#.utf8) + Data(hash.utf8) + Data(#"","provider":"saved-provider","plan":"10.0|300|5|raw-v1","experimentNamespace":"persistent"}"#.utf8)
        let identity = TranscriptCheckpointStore.digest(Data("\(hash)|saved-provider|10.0|300|5|raw-v1|persistent".utf8))
        let root = URL(fileURLWithPath: "/tmp").appending(path: identity)
        let result = try AlignmentBenchmark.savedIdentity(manifest: manifest, root: root, audioHash: hash, audioDuration: 10, namespace: "persistent")
        #expect(result.provider == "saved-provider")
        #expect(result.identity == identity)
        #expect(throws: AlignmentError.incompatibleArtifacts) { try AlignmentBenchmark.savedIdentity(manifest: manifest, root: root, audioHash: String(repeating: "b", count: 64), audioDuration: 10, namespace: "persistent") }
        #expect(throws: AlignmentError.incompatibleArtifacts) { try AlignmentBenchmark.savedIdentity(manifest: manifest, root: root, audioHash: hash, audioDuration: 11, namespace: "persistent") }
        #expect(throws: AlignmentError.incompatibleArtifacts) { try AlignmentBenchmark.savedIdentity(manifest: manifest, root: root, audioHash: hash, audioDuration: 10, namespace: "other") }
        #expect(throws: AlignmentError.incompatibleArtifacts) { try AlignmentBenchmark.savedIdentity(manifest: manifest, root: root.deletingLastPathComponent().appending(path: String(repeating: "c", count: 64)), audioHash: hash, audioDuration: 10, namespace: "persistent") }
        let badPlan = Data(String(decoding: manifest, as: UTF8.self).replacingOccurrences(of: "300|5|raw-v1", with: "301|5|raw-v1").utf8)
        #expect(throws: AlignmentError.incompatibleArtifacts) { try AlignmentBenchmark.savedIdentity(manifest: badPlan, root: root, audioHash: hash, audioDuration: 10, namespace: "persistent") }
    }

    @Test("Map reopening rejects a different source index and corrupted bytes")
    func mapValidation() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let p = try AlignmentProvenance(bookSHA256: String(repeating: "a", count: 64), audioSHA256: String(repeating: "b", count: 64), sourceIndexSignature: "index", transcriptionSignature: "provider", transcriptIdentity: String(repeating: "c", count: 64), audioDuration: 10)
        let original = try BookAnchorIndex(sentences: [AlignmentSentence(id: "s1", chapter: "one", words: ["one two three four five"])])
        let other = try BookAnchorIndex(sentences: [AlignmentSentence(id: "s2", chapter: "one", words: ["one two three four five"])])
        let timing = try JSONDecoder().decode(SentenceTiming.self, from: Data(#"{"sentenceID":"s1","start":2,"matchedWords":5,"totalWords":5}"#.utf8))
        let map = try AlignmentMap(provenance: p, index: original, sentences: [timing], spans: [AudioSentenceSpan(sentenceID: "s1", range: AudioTimeRange(start: 2, end: 3))])
        let data = try map.encoded(), url = directory.appending(path: "map.json")
        try data.write(to: url)
        let digest = TranscriptCheckpointStore.digest(data)
        #expect(throws: AlignmentError.invalidInput) { try DemoBookLoader.openMap(at: url, bytes: data.count, digest: digest, provenance: p, index: other) }
        try Data("corrupt".utf8).write(to: url)
        #expect(throws: DemoBookLoaderError.invalidArtifact) { try DemoBookLoader.openMap(at: url, bytes: data.count, digest: digest, provenance: p, index: original) }
    }
}
#endif
