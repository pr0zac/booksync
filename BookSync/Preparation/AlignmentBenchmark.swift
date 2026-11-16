#if DEBUG
import AVFoundation
import BookSyncAlignment
import BookSyncCore
import BookSyncPublication
import Foundation

struct AlignmentBenchmarkReport: Codable, Sendable {
    let schema: Int
    let mode: String
    let algorithm: String
    let assembly: String
    let pipeline: String
    let continuityPolicy: String?
    let provenance: AlignmentProvenance
    let sourceSentences: Int
    let trustedSentences: Int
    let timedSpans: Int
    let originalTimedSpans: Int?
    let sentenceContinuitySpans: Int?
    let processedWindows: Int
    let exactTokenPairs: Int
    let ambiguousWindows: Int
    let windowReasons: [String:Int]
    let sourceAlignedBoundaries: Int?
    let nativeEPUBIndexingSeconds: Double
    let verificationAndIndexingSeconds: Double
    let matchingSeconds: Double
    let wallSecondsBeforePublishing: Double
    let serializedMapBytes: Int
    let serializedMapSHA256: String
    let artifactDirectory: String
    let resources: BenchmarkResources
}

private struct AlignmentBenchmarkSource: Decodable, Sendable {
    struct Sentence: Decodable, Sendable { let id: String; let href: String; let words: [String] }
    let schema: Int
    let sourceIndexVersion: Int
    let sourceIndexSignature: String
    let bookSHA256: String
    let indexingSeconds: Double
    let sentences: [Sentence]
}

private struct SavedCheckpointManifest: Decodable {
    let sourceSHA256: String
    let provider: String
    let plan: String
    let experimentNamespace: String
}

private struct AlignmentBenchmarkWork: Sendable {
    let result: AlignmentPipelineResult
    let map: Data
    let nativeIndexSeconds: Double
    let verificationSeconds: Double
    let matchingSeconds: Double
    let sentenceCount: Int
}

@MainActor
enum AlignmentBenchmark {
    static func reportURL(_ sample: TranscriptionBenchmarkSample) -> URL {
        URL.documentsDirectory.appending(path:"AlignmentBenchmark-\(sample.rawValue).json")
    }
    nonisolated static func savedIdentity(manifest data: Data, root: URL, audioHash: String, audioDuration: Double, namespace: String) throws -> (provider: String, identity: String, duration: Double) {
        guard data.count <= 64 * 1024,
              let manifest = try? JSONDecoder().decode(SavedCheckpointManifest.self, from: data) else { throw AlignmentError.incompatibleArtifacts }
        let plan = manifest.plan.components(separatedBy: "|")
        guard plan.count == 4, plan[1] == "300", plan[2] == "5", plan[3] == "raw-v1",
              let duration = Double(plan[0]), duration.isFinite, duration > 0, audioDuration.isFinite,
              abs(duration - audioDuration) <= 0.001, manifest.sourceSHA256 == audioHash,
              manifest.experimentNamespace == namespace, !namespace.isEmpty, namespace.utf8.count <= 128,
              !manifest.provider.isEmpty, manifest.provider.utf8.count <= 512 else { throw AlignmentError.incompatibleArtifacts }
        let identity = TranscriptCheckpointStore.digest(Data("\(audioHash)|\(manifest.provider)|\(manifest.plan)|\(namespace)".utf8))
        guard root.isFileURL, root.lastPathComponent == identity else { throw AlignmentError.incompatibleArtifacts }
        return (manifest.provider, identity, duration)
    }

    static func run(_ sample: TranscriptionBenchmarkSample, namespace: String = "persistent", savedCheckpointRoot: URL? = nil) async throws -> AlignmentBenchmarkReport {
        try Task.checkCancellation()
        guard [.publicAlice,.publicOz,.publicPride].contains(sample), let bookName = sample.bookFilename,
              !namespace.isEmpty, namespace.utf8.count <= 128 else { throw AlignmentError.invalidInput }
        guard ProcessInfo.processInfo.thermalState.rawValue < ProcessInfo.ThermalState.serious.rawValue else { throw SpeechProviderError.thermalPressure }
        let start = ContinuousClock.now, sampler = BenchmarkSampler()
        sampler.start()
        let work: AlignmentBenchmarkWork
        do {
            let sourceURL = try await AlignmentSourceExporter.export(sample)
            let currentProvider = savedCheckpointRoot == nil ? AppleTranscriptionProvider().signature : ""
            let job = Task.detached {
                try Task.checkCancellation()
                guard let size = try sourceURL.resourceValues(forKeys:[.fileSizeKey]).fileSize, size <= 64*1024*1024 else { throw AlignmentError.resourceLimit }
                let source = try JSONDecoder().decode(AlignmentBenchmarkSource.self,from:Data(contentsOf:sourceURL))
                guard SourceIndexSnapshot.isCurrent(schema: source.schema, version: source.sourceIndexVersion, signature: source.sourceIndexSignature) else { throw AlignmentError.incompatibleArtifacts }
                let bookURL = URL.cachesDirectory.appending(path:bookName), audioURL = URL.cachesDirectory.appending(path:sample.filename)
                let bookHash = try FileFingerprint.sha256(bookURL), audioHash = try FileFingerprint.sha256(audioURL)
                guard bookHash == source.bookSHA256 else { throw AlignmentError.incompatibleArtifacts }
                let audio = try AVAudioFile(forReading:audioURL)
                let actualDuration = Double(audio.length) / audio.processingFormat.sampleRate
                let provider: String, identity: String, duration: Double, root: URL
                if let savedCheckpointRoot {
                    root = savedCheckpointRoot
                    let manifestURL = root.appending(path: "manifest.json")
                    guard FileManager.default.fileExists(atPath: manifestURL.path) else { throw AlignmentError.incompleteTranscript }
                    let handle = try FileHandle(forReadingFrom: manifestURL)
                    defer { try? handle.close() }
                    let data = try handle.read(upToCount: 64 * 1024 + 1) ?? Data()
                    let saved = try savedIdentity(manifest: data, root: root, audioHash: audioHash, audioDuration: actualDuration, namespace: namespace)
                    provider = saved.provider; identity = saved.identity; duration = saved.duration
                } else {
                    provider = currentProvider; duration = actualDuration
                    identity = TranscriptCheckpointStore.digest(Data("\(audioHash)|\(provider)|\(duration)|300|5|raw-v1|\(namespace)".utf8))
                    root = URL.applicationSupportDirectory.appending(path:"TranscriptionBenchmark/\(identity)")
                }
                let provenance = try AlignmentProvenance(bookSHA256:bookHash,audioSHA256:audioHash,sourceIndexSignature:source.sourceIndexSignature,
                    transcriptionSignature:provider,transcriptIdentity:identity,audioDuration:duration)
                let index = try BookAnchorIndex(sentences:source.sentences.map { AlignmentSentence(id:$0.id,chapter:$0.href,words:$0.words) })
                let indexed = ContinuousClock.now
                let store = try TranscriptCheckpointStore(root:root,identity:identity)
                let result = try await AlignmentPipeline.run(index:index,provenance:provenance,store:store)
                let matched = ContinuousClock.now
                let map = try result.map.encoded()
                _ = try AlignmentMap.decode(map,expected:provenance,index:index)
                return AlignmentBenchmarkWork(result:result,map:map,nativeIndexSeconds:source.indexingSeconds,
                    verificationSeconds:seconds(start.duration(to:indexed)),matchingSeconds:seconds(indexed.duration(to:matched)),sentenceCount:index.sentences.count)
            }
            work = try await withTaskCancellationHandler { try await job.value } onCancel: { job.cancel() }
            try Task.checkCancellation()
        } catch { _ = sampler.finish(); throw error }
        let resources = sampler.finish()
        let id = UUID().uuidString, relative = "AlignmentArtifacts/\(id)"
        let result = work.result
        let report = AlignmentBenchmarkReport(schema:3,mode:sample.rawValue,algorithm:AnchoredWindowMatcher.version,
            assembly:SentenceEvidenceAccumulator.version,pipeline:AlignmentPipeline.version,
            continuityPolicy:SentenceContinuityPolicy.version,provenance:result.map.provenance,
            sourceSentences:work.sentenceCount,trustedSentences:result.map.sentences.count,timedSpans:result.map.spans.count,
            originalTimedSpans:result.map.spans.filter{$0.kind == .timedUnit}.count,
            sentenceContinuitySpans:result.map.spans.filter{$0.kind == .sentenceContinuity}.count,
            processedWindows:result.processedWindows,exactTokenPairs:result.exactTokenPairs,ambiguousWindows:result.ambiguousWindows,windowReasons:result.windowReasons,sourceAlignedBoundaries:result.sourceAlignedBoundaries,
            nativeEPUBIndexingSeconds:work.nativeIndexSeconds,verificationAndIndexingSeconds:work.verificationSeconds,matchingSeconds:work.matchingSeconds,
            wallSecondsBeforePublishing:seconds(start.duration(to:.now)),serializedMapBytes:work.map.count,
            serializedMapSHA256:TranscriptCheckpointStore.digest(work.map),artifactDirectory:relative,resources:resources)
        let data = try JSONEncoder().encode(report)
        let parent = URL.documentsDirectory.appending(path:"AlignmentArtifacts"), staging = parent.appending(path:".staging-\(id)")
        try FileManager.default.createDirectory(at:staging,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:staging) }
        try work.map.write(to:staging.appending(path:"map.json"),options:.atomic)
        try data.write(to:staging.appending(path:"report.json"),options:.atomic)
        try Task.checkCancellation()
        try FileManager.default.moveItem(at:staging,to:URL.documentsDirectory.appending(path:relative))
        try data.write(to:reportURL(sample),options:.atomic)
        return report
    }
    nonisolated private static func seconds(_ duration: Duration) -> Double {
        let value = duration.components
        return Double(value.seconds) + Double(value.attoseconds) / 1e18
    }
}
#endif
