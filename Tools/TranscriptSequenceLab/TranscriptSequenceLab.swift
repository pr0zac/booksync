import BookSyncAlignment
import BookSyncCore
import Darwin
import Foundation

/// Read-only checkpoint projection tooling. Lexical content is written only to
/// the requested local artifact; stdout/errors contain structured metadata.
enum TranscriptSequenceCommand {
    enum Failure: Error { case invalidInput, resourceLimit, fingerprint, incompatible, corruptCheckpoint, publicationConflict }
    struct FileReference: Codable { var path: String; var sha256: String }
    struct Inputs: Codable {
        var manifest: FileReference
        var checkpoint: FileReference
        var expectedUnits: FileReference
        var audioSHA256: String
        var transcriptIdentity: String
        var provider: String
        var duration: Double
        var observation: Int
        var nativeSourceSHA256: String
    }
    struct Job: Codable { var schema: Int; var inputs: Inputs; var output: String }
    struct Manifest: Codable { let sourceSHA256: String; let provider: String; let plan: String; let experimentNamespace: String }
    struct Envelope: Codable {
        let schema: Int; let identity: String; let index: Int; let finalized: Bool
        let digest: String; let payload: Data
    }
    struct ExpectedUnit: Codable {
        let unit: Int; var words: [String]; let range: AudioTimeRange
        let audioFirst: Int; let audioLast: Int
    }
    struct ExpectedUnits: Codable {
        let schema: Int; let observation: Int; let matchingVersion: String
        let audioSHA256: String; let transcriptIdentity: String; let nativeSourceSHA256: String
        var units: [ExpectedUnit]
    }
    struct InputIdentity: Encodable {
        let schema: Int; let projectionVersion: String; let matchingVersion: String
        let manifestSHA256: String; let checkpointSHA256: String; let expectedUnitsSHA256: String
        let audioSHA256: String; let transcriptIdentity: String; let nativeSourceSHA256: String
        let observation: Int
    }
    struct Output: Encodable {
        let schema: Int; let inputIdentity: InputIdentity; let inputIdentitySHA256: String
        let payloadSHA256: String; let projection: FullTranscriptProjection
    }
    struct Summary: Encodable {
        let ok: Bool; let observation: Int; let words: Int; let nativeRuns: Int
        let opaqueWords: Int; let outputSHA256: String
    }

    static func isHash(_ value: String) -> Bool {
        value.utf8.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }
    static func capture(_ url: URL, maximumBytes: Int) throws -> Data {
        guard maximumBytes >= 0, maximumBytes <= 32 * 1024 * 1024 else { throw Failure.resourceLimit }
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true else { throw Failure.invalidInput }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var result = Data()
        while true {
            try Task.checkCancellation()
            let count = min(1_048_576, maximumBytes - result.count + 1)
            let data = try handle.read(upToCount: count) ?? Data()
            guard !data.isEmpty else { break }
            guard data.count <= maximumBytes - result.count else { throw Failure.resourceLimit }
            result.append(data)
        }
        return result
    }
    static func encoded<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }
    static func publish(_ data: Data, to output: URL) throws {
        guard data.count <= 32 * 1024 * 1024 else { throw Failure.resourceLimit }
        let files = FileManager.default
        if files.fileExists(atPath: output.path) {
            guard try capture(output, maximumBytes: 32 * 1024 * 1024) == data else { throw Failure.publicationConflict }
            return
        }
        let parent = output.deletingLastPathComponent()
        try files.createDirectory(at: parent, withIntermediateDirectories: true)
        let parentValues = try parent.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard parentValues.isDirectory == true, parentValues.isSymbolicLink != true else { throw Failure.invalidInput }
        let temporary = parent.appending(path: ".projection-staging-\(UUID().uuidString)")
        defer { try? files.removeItem(at: temporary) }
        try data.write(to: temporary, options: .withoutOverwriting)
        let handle = try FileHandle(forWritingTo: temporary)
        do { try handle.synchronize(); try handle.close() }
        catch { try? handle.close(); throw error }
        try Task.checkCancellation()
        try files.linkItem(at: temporary, to: output)
    }

    static func run(_ jobURL: URL) throws -> Summary {
        try Task.checkCancellation()
        let jobData = try capture(jobURL, maximumBytes: 64 * 1024)
        let job = try JSONDecoder().decode(Job.self, from: jobData)
        let input = job.inputs
        guard job.schema == 1, input.duration.isFinite, input.duration > 0,
              input.observation >= 0, !input.provider.isEmpty, input.provider.utf8.count <= 512,
              [input.audioSHA256, input.transcriptIdentity, input.nativeSourceSHA256].allSatisfy(isHash) else { throw Failure.invalidInput }
        let base = jobURL.deletingLastPathComponent()
        func path(_ value: String) throws -> URL {
            guard !value.isEmpty, value.utf8.count <= 4096 else { throw Failure.invalidInput }
            return URL(fileURLWithPath: value, relativeTo: base).standardizedFileURL
        }
        func read(_ reference: FileReference, maximum: Int) throws -> Data {
            guard isHash(reference.sha256) else { throw Failure.invalidInput }
            let data = try capture(path(reference.path), maximumBytes: maximum)
            guard TranscriptCheckpointStore.digest(data) == reference.sha256 else { throw Failure.fingerprint }
            return data
        }
        let manifestData = try read(input.manifest, maximum: 64 * 1024)
        let manifest = try JSONDecoder().decode(Manifest.self, from: manifestData)
        let parts = manifest.plan.components(separatedBy: "|")
        guard parts.count == 4, parts[1] == "300", parts[2] == "5", parts[3] == "raw-v1",
              Double(parts[0]) == input.duration, manifest.sourceSHA256 == input.audioSHA256,
              manifest.provider == input.provider, !manifest.experimentNamespace.isEmpty,
              manifest.experimentNamespace.utf8.count <= 128 else { throw Failure.incompatible }
        let identity = TranscriptCheckpointStore.digest(Data("\(manifest.sourceSHA256)|\(manifest.provider)|\(manifest.plan)|\(manifest.experimentNamespace)".utf8))
        guard identity == input.transcriptIdentity else { throw Failure.incompatible }
        let checkpointData = try read(input.checkpoint, maximum: 4 * 1024 * 1024)
        let envelope = try JSONDecoder().decode(Envelope.self, from: checkpointData)
        guard envelope.schema == 1, envelope.identity == identity, envelope.index == input.observation,
              envelope.finalized, envelope.payload.count <= 2 * 1024 * 1024,
              TranscriptCheckpointStore.digest(envelope.payload) == envelope.digest else { throw Failure.corruptCheckpoint }
        let windows = try TranscriptionWindows.plan(duration: input.duration)
        guard windows.indices.contains(input.observation) else { throw Failure.incompatible }
        let transcript = try JSONDecoder().decode(WindowTranscript.self, from: envelope.payload)
        try transcript.validate(expected: windows[input.observation])
        let nativeData = try read(input.expectedUnits, maximum: 4 * 1024 * 1024)
        let expected = try JSONDecoder().decode(ExpectedUnits.self, from: nativeData)
        guard expected.schema == 1, expected.observation == input.observation,
              expected.matchingVersion == MatchingTokens.version, expected.audioSHA256 == input.audioSHA256,
              expected.transcriptIdentity == identity, expected.nativeSourceSHA256 == input.nativeSourceSHA256 else { throw Failure.incompatible }
        let projection = try FullTranscriptProjection.build(transcript)
        let nativeTokens = try MatchingTokens.audio(transcript.units)
        let grouped = Dictionary(grouping: nativeTokens, by: \.unitIndex)
        guard expected.units.count == projection.nativeRuns.count else { throw Failure.incompatible }
        for (unit, actual) in zip(expected.units, projection.nativeRuns) {
            guard unit.unit == actual.unitIndex, unit.range == actual.range,
                  unit.audioFirst == actual.audioOffsets.lowerBound, unit.audioLast == actual.audioOffsets.upperBound - 1,
                  unit.words == grouped[actual.unitIndex, default: []].map(\.value) else { throw Failure.incompatible }
        }
        let reference = InputIdentity(schema: 1, projectionVersion: FullTranscriptProjection.version,
            matchingVersion: MatchingTokens.version, manifestSHA256: input.manifest.sha256,
            checkpointSHA256: input.checkpoint.sha256, expectedUnitsSHA256: input.expectedUnits.sha256,
            audioSHA256: input.audioSHA256, transcriptIdentity: identity,
            nativeSourceSHA256: input.nativeSourceSHA256, observation: input.observation)
        let result = Output(schema: 1, inputIdentity: reference,
            inputIdentitySHA256: TranscriptCheckpointStore.digest(try encoded(reference)),
            payloadSHA256: envelope.digest, projection: projection)
        let data = try encoded(result)
        let output = try path(job.output)
        let checkpointRoot = try path(input.checkpoint.path).deletingLastPathComponent().resolvingSymlinksInPath()
        guard !output.resolvingSymlinksInPath().path.hasPrefix(checkpointRoot.path + "/"),
              ![try path(input.manifest.path), try path(input.checkpoint.path), try path(input.expectedUnits.path), jobURL.standardizedFileURL].contains(output) else { throw Failure.invalidInput }
        try publish(data, to: output)
        return Summary(ok: true, observation: input.observation, words: projection.words.count,
            nativeRuns: projection.nativeRuns.count, opaqueWords: projection.words.filter {
                if case .opaque = $0.identity { return true }; return false
            }.count, outputSHA256: TranscriptCheckpointStore.digest(data))
    }
}

@main
struct TranscriptSequenceLab {
    static func main() {
        do {
            guard CommandLine.arguments.count == 2 else { throw TranscriptSequenceCommand.Failure.invalidInput }
            let value = try TranscriptSequenceCommand.run(URL(fileURLWithPath: CommandLine.arguments[1]))
            let data = try TranscriptSequenceCommand.encoded(value)
            FileHandle.standardOutput.write(data + Data("\n".utf8))
        } catch {
            let code: String
            if error is CancellationError { code = "cancelled" }
            else if let value = error as? TranscriptSequenceCommand.Failure {
                switch value {
                case .invalidInput: code = "invalidInput"
                case .resourceLimit: code = "resourceLimit"
                case .fingerprint: code = "fingerprintMismatch"
                case .incompatible: code = "incompatibleArtifacts"
                case .corruptCheckpoint: code = "corruptCheckpoint"
                case .publicationConflict: code = "publicationConflict"
                }
            } else if let value = error as? AlignmentError {
                switch value {
                case .incompleteTranscript: code = "incompleteTranscript"
                case .resourceLimit: code = "resourceLimit"
                case .invalidInput: code = "invalidTranscript"
                case .incompatibleArtifacts: code = "incompatibleArtifacts"
                }
            } else { code = "ioOrDecodeFailure" }
            FileHandle.standardOutput.write(Data("{\"ok\":false,\"code\":\"\(code)\"}\n".utf8))
            exit(2)
        }
    }
}
