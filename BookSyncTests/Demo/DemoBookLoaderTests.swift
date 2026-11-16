#if DEBUG
import BookSyncAlignment
import BookSyncCore
import Foundation
import Testing
@testable import BookSync

@MainActor
struct DemoBookLoaderTests {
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
