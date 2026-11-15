import BookSyncAlignment
import BookSyncCore
import Foundation
import Testing
@testable import BookSyncTranscriptSequenceLab

struct TranscriptSequenceCommandTests {
    private func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }
    private func fixture(_ root: URL) throws -> TranscriptSequenceCommand.Job {
        let input = root.appending(path: "input")
        try FileManager.default.createDirectory(at: input, withIntermediateDirectories: true)
        let audioSHA = String(repeating: "a", count: 64)
        let provider = "generated-provider", plan = "30.0|300|5|raw-v1", namespace = "generated"
        let identity = TranscriptCheckpointStore.digest(Data("\(audioSHA)|\(provider)|\(plan)|\(namespace)".utf8))
        let manifest = TranscriptSequenceCommand.Manifest(sourceSHA256: audioSHA, provider: provider, plan: plan, experimentNamespace: namespace)
        let manifestData = try encode(manifest)
        let manifestURL = input.appending(path: "manifest.json"); try manifestData.write(to: manifestURL)
        let window = try #require(TranscriptionWindows.plan(duration: 30).first)
        let units = try [TranscriptUnit(text: "first", range: AudioTimeRange(start: 2, end: 3)),
                         TranscriptUnit(text: "last", range: AudioTimeRange(start: 4, end: 5))]
        let transcript = WindowTranscript(window: window, inputRange: window.decoded,
            segments: [TranscriptSegment(text: "first missing last", range: try AudioTimeRange(start: 1, end: 6), runs: units, untimedCharacters: 7)])
        let payload = try encode(transcript)
        let envelope = TranscriptSequenceCommand.Envelope(schema: 1, identity: identity, index: 0, finalized: true,
            digest: TranscriptCheckpointStore.digest(payload), payload: payload)
        let checkpointData = try encode(envelope)
        let checkpointURL = input.appending(path: "window-0.json"); try checkpointData.write(to: checkpointURL)
        let native = TranscriptSequenceCommand.ExpectedUnits(schema: 1, observation: 0, matchingVersion: MatchingTokens.version,
            audioSHA256: audioSHA, transcriptIdentity: identity, nativeSourceSHA256: String(repeating: "b", count: 64),
            units: [TranscriptSequenceCommand.ExpectedUnit(unit: 0, words: ["first"], range: units[0].range, audioFirst: 0, audioLast: 0),
                    TranscriptSequenceCommand.ExpectedUnit(unit: 1, words: ["last"], range: units[1].range, audioFirst: 1, audioLast: 1)])
        let nativeData = try encode(native)
        let nativeURL = input.appending(path: "native.json"); try nativeData.write(to: nativeURL)
        return TranscriptSequenceCommand.Job(schema: 1, inputs: .init(manifest: .init(path: manifestURL.path, sha256: TranscriptCheckpointStore.digest(manifestData)),
            checkpoint: .init(path: checkpointURL.path, sha256: TranscriptCheckpointStore.digest(checkpointData)),
            expectedUnits: .init(path: nativeURL.path, sha256: TranscriptCheckpointStore.digest(nativeData)),
            audioSHA256: audioSHA, transcriptIdentity: identity, provider: provider, duration: 30, observation: 0,
            nativeSourceSHA256: native.nativeSourceSHA256), output: root.appending(path: "output/projection.json").path)
    }
    private func execute(_ job: TranscriptSequenceCommand.Job, _ root: URL, name: String = "job.json") throws -> TranscriptSequenceCommand.Summary {
        let url = root.appending(path: name); try encode(job).write(to: url)
        return try TranscriptSequenceCommand.run(url)
    }
    private func directory() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    @Test("A captured checkpoint exports all words immutably with input-only reproducible identity")
    func validAndCached() throws {
        let root = try directory(); defer { try? FileManager.default.removeItem(at: root) }
        var job = try fixture(root)
        let before = try Data(contentsOf: URL(fileURLWithPath: job.inputs.checkpoint.path))
        let first = try execute(job, root)
        #expect(first.words == 3)
        let output = try Data(contentsOf: URL(fileURLWithPath: job.output))
        #expect(try execute(job, root).outputSHA256 == first.outputSHA256)
        job.output = root.appending(path: "other/projection.json").path
        #expect(try execute(job, root, name: "second-job.json").outputSHA256 == first.outputSHA256)
        #expect(try Data(contentsOf: URL(fileURLWithPath: job.output)) == output)
        #expect(try Data(contentsOf: URL(fileURLWithPath: job.inputs.checkpoint.path)) == before)
    }

    @Test("Wrong fingerprints and stale native lexical bindings publish nothing")
    func incompatible() throws {
        let root = try directory(); defer { try? FileManager.default.removeItem(at: root) }
        var job = try fixture(root)
        job.inputs.checkpoint.sha256 = String(repeating: "0", count: 64)
        #expect(throws: (any Error).self) { try execute(job, root) }
        #expect(!FileManager.default.fileExists(atPath: job.output))
        job = try fixture(root)
        let url = URL(fileURLWithPath: job.inputs.expectedUnits.path)
        var native = try JSONDecoder().decode(TranscriptSequenceCommand.ExpectedUnits.self, from: Data(contentsOf: url))
        native.units[0].words = ["different"]
        let data = try encode(native); try data.write(to: url)
        job.inputs.expectedUnits.sha256 = TranscriptCheckpointStore.digest(data)
        #expect(throws: (any Error).self) { try execute(job, root) }
        #expect(!FileManager.default.fileExists(atPath: job.output))
    }

    @Test("A corrupt cached artifact cannot be accepted or overwritten")
    func corruptCache() throws {
        let root = try directory(); defer { try? FileManager.default.removeItem(at: root) }
        let job = try fixture(root); _ = try execute(job, root)
        let url = URL(fileURLWithPath: job.output)
        try Data("corrupt".utf8).write(to: url)
        #expect(throws: (any Error).self) { try execute(job, root) }
        #expect(try Data(contentsOf: url) == Data("corrupt".utf8))
    }

    @Test("Bounded reads and symlink rejection precede source parsing")
    func readBounds() throws {
        let root = try directory(); defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appending(path: "generated"); try Data(repeating: 1, count: 128).write(to: file)
        #expect(throws: (any Error).self) { try TranscriptSequenceCommand.capture(file, maximumBytes: 127) }
        let link = root.appending(path: "alias"); try FileManager.default.createSymbolicLink(at: link, withDestinationURL: file)
        #expect(throws: (any Error).self) { try TranscriptSequenceCommand.capture(link, maximumBytes: 128) }
    }
    @Test("A matching outer file hash cannot hide a corrupt payload or wrong transcript identity")
    func innerEnvelope() throws {
        for wrongIdentity in [false, true] {
            let root = try directory(); defer { try? FileManager.default.removeItem(at: root) }
            var job = try fixture(root)
            let url = URL(fileURLWithPath: job.inputs.checkpoint.path)
            let previous = try JSONDecoder().decode(TranscriptSequenceCommand.Envelope.self, from: Data(contentsOf: url))
            let changed = TranscriptSequenceCommand.Envelope(schema: previous.schema,
                identity: wrongIdentity ? String(repeating: "0", count: 64) : previous.identity,
                index: previous.index, finalized: true, digest: previous.digest,
                payload: wrongIdentity ? previous.payload : previous.payload + Data(" ".utf8))
            let data = try encode(changed); try data.write(to: url)
            job.inputs.checkpoint.sha256 = TranscriptCheckpointStore.digest(data)
            #expect(throws: (any Error).self) { try execute(job, root) }
            #expect(!FileManager.default.fileExists(atPath: job.output))
        }
    }

    @Test("Export cannot publish inside the immutable checkpoint directory")
    func checkpointOutputRejected() throws {
        let root = try directory(); defer { try? FileManager.default.removeItem(at: root) }
        var job = try fixture(root)
        job.output = URL(fileURLWithPath: job.inputs.checkpoint.path).deletingLastPathComponent().appending(path: "derived.json").path
        #expect(throws: (any Error).self) { try execute(job, root) }
        #expect(!FileManager.default.fileExists(atPath: job.output))
    }

}
