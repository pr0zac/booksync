import AVFoundation
import BookSyncAlignment
import BookSyncCore
import CryptoKit
import Foundation
import Testing
@testable import BookSyncAlignmentLab

/// Synthetic transcripts exercise artifact IO; these are not speech/accuracy tests.
struct AlignmentLabTests {
    private struct Fixture {
        let root: URL
        let job: URL
        let labels: Data
        let book: Data
    }
    private func fixture(splitUnits:Bool = false) async throws -> Fixture {
        let root = FileManager.default.temporaryDirectory.appending(path:UUID().uuidString)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        do {
            let repo = URL(filePath:#filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            try FileManager.default.copyItem(at:repo.appending(path:"BookSyncTests/Audio/Fixtures/AudioPulses.m4b"),to:root.appending(path:"audio.m4b"))
            let book = Data("Author-created fingerprint fixture; source text is supplied by the synthetic index.".utf8)
            try book.write(to:root.appending(path:"book.epub"))
            let bookHash = try FileFingerprint.sha256(root.appending(path:"book.epub")), audioHash = try FileFingerprint.sha256(root.appending(path:"audio.m4b"))
            let audio = try AVAudioFile(forReading:root.appending(path:"audio.m4b"))
            let duration = Double(audio.length) / audio.processingFormat.sampleRate
            let text = "amber birds cross quiet fields beneath pale morning skies while sleepy farmers open wooden gates"
            let source: [String:Any] = ["schema":2,"sourceIndexVersion":2,"sourceIndexSignature":"html-index-2|synthetic","bookSHA256":bookHash,
                "sentences":[["id":"author-sentence","href":"one.xhtml","words":text.split(separator:" ").map(String.init)]]]
            try JSONSerialization.data(withJSONObject:source).write(to:root.appending(path:"source.json"))
            let plan = "\(duration)|300|5|raw-v1", provider = "synthetic-provider-v1"
            let manifest = ["sourceSHA256":audioHash,"provider":provider,"plan":plan,"experimentNamespace":"persistent"]
            let identity = TranscriptCheckpointStore.digest(Data("\(audioHash)|\(provider)|\(plan)|persistent".utf8))
            let store = try TranscriptCheckpointStore(root:root.appending(path:"checkpoints"),identity:identity)
            try JSONEncoder().encode(manifest).write(to:root.appending(path:"checkpoints/manifest.json"))
            let window = try #require(TranscriptionWindows.plan(duration:duration).first)
            let range = try AudioTimeRange(start:0.5,end:1.5)
            let runs = splitUnits ? try text.split(separator:" ").enumerated().map { i,word in
                TranscriptUnit(text:String(word),range:try AudioTimeRange(start:0.5+Double(i)*0.05,end:0.525+Double(i)*0.05))
            } : [TranscriptUnit(text:text,range:range)]
            let segment = TranscriptSegment(text:text,range:range,runs:runs)
            try await store.write(WindowTranscript(window:window,inputRange:window.decoded,segments:[segment]))
            // Intentional whitespace/newline must survive label snapshotting exactly.
            let labels = Data("""
            { "schema": 2, "annotationProtocol": "synthetic", "pairID": "synthetic-io",
              "bookSHA256": "\(bookHash)", "audioSHA256": "\(audioHash)",
              "sourceIndexVersion": 2, "sourceIndexSignature": "html-index-2|synthetic",
              "audioDuration": \(duration), "split": "development", "method": "synthetic",
              "anchors": [{"id":"a", "role":"mainNarration", "stratum":"beginning",
                "sampleTime":0.7, "sentenceID":"author-sentence", "sentenceStart":0.5}], "gaps": [] }

            """.utf8)
            try labels.write(to:root.appending(path:"labels.json"))
            let job = root.appending(path:"job.json")
            try JSONEncoder().encode(["epub":"book.epub","audio":"audio.m4b","sourceIndex":"source.json",
                "checkpoints":"checkpoints","output":"result","labels":"labels.json"]).write(to:job)
            return Fixture(root:root,job:job,labels:labels,book:book)
        } catch { try? FileManager.default.removeItem(at:root); throw error }
    }
    @Test("Evaluation publication preserves exact label bytes and reports their provenance")
    func snapshot() async throws {
        let f = try await fixture(splitUnits:true)
        defer { try? FileManager.default.removeItem(at:f.root) }
        try await AlignmentLab.run(f.job)
        #expect(try Data(contentsOf:f.root.appending(path:"result/labels.json")) == f.labels)
        #expect(try Data(contentsOf:f.root.appending(path:"book.epub")) == f.book)
        let data = try Data(contentsOf:f.root.appending(path:"result/report.json"))
        let report = try #require(JSONSerialization.jsonObject(with:data) as? [String:Any])
        let hash = SHA256.hash(data:f.labels).map { String(format:"%02x",$0) }.joined()
        #expect(report["labelsSHA256"] as? String == hash)
        #expect(report["annotationProtocol"] as? String == "synthetic")
        #expect(report["correctSentenceCoverage"] as? Double == 1)
        #expect(report["schema"] as? Int == 3)
        #expect(report["timedSpans"] as? Int == 29)
        #expect(report["originalTimedSpans"] as? Int == 15)
        #expect(report["sentenceContinuitySpans"] as? Int == 14)
        #expect(report["continuityPolicy"] as? String == SentenceContinuityPolicy.version)
        let evaluation = try #require(report["evaluation"] as? [String:Any])
        #expect(evaluation["eligibleHeldOutLabels"] as? Bool == false)
        #expect(try FileManager.default.contentsOfDirectory(atPath:f.root.path).filter { $0.hasPrefix(".alignment-staging-") }.isEmpty)
    }
    @Test("An existing evaluation artifact cannot be overwritten by a rerun")
    func immutableOutput() async throws {
        let f = try await fixture()
        defer { try? FileManager.default.removeItem(at:f.root) }
        try await AlignmentLab.run(f.job)
        let before = try Data(contentsOf:f.root.appending(path:"result/map.json"))
        await #expect(throws:AlignmentError.invalidInput) { try await AlignmentLab.run(f.job) }
        #expect(try Data(contentsOf:f.root.appending(path:"result/map.json")) == before)
    }
    @Test("Changed source files fail verification without publishing a result")
    func changedSource() async throws {
        let f = try await fixture()
        defer { try? FileManager.default.removeItem(at:f.root) }
        try Data("a different source".utf8).write(to:f.root.appending(path:"book.epub"))
        await #expect(throws:AlignmentError.incompatibleArtifacts) { try await AlignmentLab.run(f.job) }
        #expect(!FileManager.default.fileExists(atPath:f.root.appending(path:"result").path))
    }
    @Test("Legacy label schemas cannot enter the revised evaluation")
    func oldLabels() async throws {
        let f = try await fixture()
        defer { try? FileManager.default.removeItem(at:f.root) }
        let old = try #require(String(data:f.labels,encoding:.utf8)).replacingOccurrences(of:"\"schema\": 2",with:"\"schema\": 1")
        try Data(old.utf8).write(to:f.root.appending(path:"labels.json"))
        await #expect(throws:AlignmentError.incompatibleArtifacts) { try await AlignmentLab.run(f.job) }
        #expect(!FileManager.default.fileExists(atPath:f.root.appending(path:"result").path))
    }
    @Test("A current preparation job rejects a legacy source index")
    func oldSourceIndex() async throws {
        let f = try await fixture()
        defer { try? FileManager.default.removeItem(at: f.root) }
        // Stable sentence IDs do not authorize reuse of a v1 source artifact.
        var source = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: f.root.appending(path: "source.json"))) as? [String: Any])
        source["schema"] = 1; source["sourceIndexVersion"] = 1
        try JSONSerialization.data(withJSONObject: source).write(to: f.root.appending(path: "source.json"))
        await #expect(throws: AlignmentError.incompatibleArtifacts) { try await AlignmentLab.run(f.job) }
        #expect(!FileManager.default.fileExists(atPath: f.root.appending(path: "result").path))
    }
    @Test("Compact matching source is accepted by the alignment consumer")
    func compactSource() async throws {
        let f = try await fixture(); defer { try? FileManager.default.removeItem(at:f.root) }
        let path = f.root.appending(path:"source.json")
        var source = try #require(JSONSerialization.jsonObject(with:Data(contentsOf:path)) as? [String:Any])
        source["kind"] = "booksync-matching-source"; source["schema"] = 1; source["indexingSeconds"] = 0
        try JSONSerialization.data(withJSONObject:source).write(to:path)
        try await AlignmentLab.run(f.job)
        #expect(FileManager.default.fileExists(atPath:f.root.appending(path:"result/map.json").path))
    }
    @Test("Alignment source size remains bounded at 64 MiB")
    func sourceLimit() async throws {
        let f = try await fixture(); defer { try? FileManager.default.removeItem(at:f.root) }
        let handle = try FileHandle(forWritingTo:f.root.appending(path:"source.json"))
        try handle.truncate(atOffset:64 * 1024 * 1024 + 1); try handle.close()
        await #expect(throws:AlignmentError.resourceLimit) { try await AlignmentLab.run(f.job) }
        #expect(!FileManager.default.fileExists(atPath:f.root.appending(path:"result").path))
    }

    @Test("Compact source cannot be used with a different book")
    func compactWrongBook() async throws {
        let f = try await fixture(); defer { try? FileManager.default.removeItem(at:f.root) }
        let path = f.root.appending(path:"source.json")
        var source = try #require(JSONSerialization.jsonObject(with:Data(contentsOf:path)) as? [String:Any])
        source["kind"] = "booksync-matching-source"; source["schema"] = 1; source["indexingSeconds"] = 0
        source["bookSHA256"] = String(repeating:"a",count:64)
        try JSONSerialization.data(withJSONObject:source).write(to:path)
        await #expect(throws:AlignmentError.incompatibleArtifacts) { try await AlignmentLab.run(f.job) }
        #expect(!FileManager.default.fileExists(atPath:f.root.appending(path:"result").path))
    }

}
