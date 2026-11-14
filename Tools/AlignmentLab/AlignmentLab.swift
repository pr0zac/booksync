import AVFoundation
import BookSyncAlignment
import BookSyncCore
import BookSyncPublication
import Darwin
import Foundation

/// Local feasibility tooling. No source text or transcript is printed.
@main
struct AlignmentLab {
    struct Job: Decodable {
        let epub: String
        let audio: String
        let sourceIndex: String
        let checkpoints: String
        let output: String
        let labels: String?
        let developmentLabels: String?
    }
    struct Source: Decodable {
        struct Sentence: Decodable { let id: String; let href: String; let words: [String] }
        let schema: Int
        let sourceIndexVersion: Int
        let sourceIndexSignature: String
        let bookSHA256: String
        let sentences: [Sentence]
    }
    struct Manifest: Decodable {
        let sourceSHA256: String
        let provider: String
        let plan: String
        let experimentNamespace: String
    }
    struct Report: Encodable {
        let schema: Int
        let observation: String
        let algorithm: String
        let assembly: String
        let pipeline: String
        let continuityPolicy: String
        let provenance: AlignmentProvenance
        let sourceSentences: Int
        let sourceTokens: Int
        let trustedSentences: Int
        let unmatchedSentences: Int
        let timedSpans: Int
        let originalTimedSpans: Int
        let sentenceContinuitySpans: Int
        let processedWindows: Int
        let exactTokenPairs: Int
        let ambiguousWindows: Int
        let windowReasons: [String:Int]
        let sourceAlignedBoundaries: Int
        let mapBytes: Int
        let sourceVerificationAndIndexingSeconds: Double
        let matchingSeconds: Double
        let wallSecondsBeforePublishing: Double
        let evaluation: AlignmentEvaluation?
        let labelsSHA256: String?
        let developmentLabelsSHA256: String?
        let evaluationSplit: String?
        let annotationProtocol: String?
        let correctSentenceCoverage: Double?
        let trustedTimingSuccess: Double?
    }
    static func readData(_ url: URL, maximumBytes: Int = 64 * 1024 * 1024) throws -> Data {
        guard let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize, size <= maximumBytes else { throw AlignmentError.resourceLimit }
        return try Data(contentsOf:url)
    }
    static func read<T: Decodable>(_ type: T.Type, _ url: URL, maximumBytes: Int = 64 * 1024 * 1024) throws -> T {
        try JSONDecoder().decode(type,from:readData(url,maximumBytes:maximumBytes))
    }
    static func seconds(_ duration: Duration) -> Double {
        let value = duration.components
        return Double(value.seconds) + Double(value.attoseconds) / 1e18
    }
    static func run(_ jobURL: URL) async throws {
        let start = ContinuousClock.now
        let job = try read(Job.self,jobURL,maximumBytes:64*1024)
        let base = jobURL.deletingLastPathComponent()
        func path(_ value: String) -> URL { URL(fileURLWithPath:value,relativeTo:base).standardizedFileURL }
        let output = path(job.output)
        guard !FileManager.default.fileExists(atPath:output.path) else { throw AlignmentError.invalidInput }
        let source = try read(Source.self,path(job.sourceIndex))
        guard SourceIndexSnapshot.isCurrent(schema: source.schema, version: source.sourceIndexVersion, signature: source.sourceIndexSignature) else { throw AlignmentError.incompatibleArtifacts }
        let root = path(job.checkpoints)
        let manifest = try read(Manifest.self,root.appending(path:"manifest.json"),maximumBytes:64*1024)
        let plan = manifest.plan.components(separatedBy:"|")
        guard plan.count == 4, plan[1] == "300", plan[2] == "5", plan[3] == "raw-v1",
              let duration = Double(plan[0]), duration.isFinite, duration > 0,
              !manifest.experimentNamespace.isEmpty, manifest.experimentNamespace.utf8.count <= 128 else { throw AlignmentError.incompatibleArtifacts }
        let bookHash = try FileFingerprint.sha256(path(job.epub)), audioHash = try FileFingerprint.sha256(path(job.audio))
        let audio = try AVAudioFile(forReading:path(job.audio))
        guard bookHash == source.bookSHA256, audioHash == manifest.sourceSHA256,
              abs(Double(audio.length) / audio.processingFormat.sampleRate - duration) <= 0.001 else { throw AlignmentError.incompatibleArtifacts }
        let identity = TranscriptCheckpointStore.digest(Data("\(audioHash)|\(manifest.provider)|\(manifest.plan)|\(manifest.experimentNamespace)".utf8))
        let provenance = try AlignmentProvenance(bookSHA256:bookHash,audioSHA256:audioHash,sourceIndexSignature:source.sourceIndexSignature,
            transcriptionSignature:manifest.provider,transcriptIdentity:identity,audioDuration:duration)
        let index = try BookAnchorIndex(sentences:source.sentences.map { AlignmentSentence(id:$0.id,chapter:$0.href,words:$0.words) })
        let indexed = ContinuousClock.now
        let store = try TranscriptCheckpointStore(root:root,identity:identity)
        let result = try await AlignmentPipeline.run(index:index,provenance:provenance,store:store)
        let matched = ContinuousClock.now
        let map = try result.map.encoded()
        // Reopen the exact serialized artifact before publishing it.
        let restored = try AlignmentMap.decode(map,expected:provenance,index:index)
        var evaluation: AlignmentEvaluation?
        var labelsSHA: String?, developmentSHA: String?, split: String?, annotationProtocol: String?
        var labelSnapshot: Data?, developmentSnapshot: Data?
        if let labelPath = job.labels {
            let data = try readData(path(labelPath),maximumBytes:8*1024*1024)
            let labels = try JSONDecoder().decode(EvaluationLabelSet.self,from:data)
            labelSnapshot = data
            labelsSHA = TranscriptCheckpointStore.digest(data); split = labels.split.rawValue; annotationProtocol = labels.annotationProtocol
            if labels.split == .heldOut {
                guard let developmentPath = job.developmentLabels else { throw AlignmentError.invalidInput }
                let data = try readData(path(developmentPath),maximumBytes:8*1024*1024)
                try labels.requireDisjointDevelopment(JSONDecoder().decode(EvaluationLabelSet.self,from:data))
                developmentSnapshot = data
                developmentSHA = TranscriptCheckpointStore.digest(data)
            }
            evaluation = try AlignmentEvaluator.evaluate(map:restored,labels:labels)
        }
        let report = Report(schema:3,observation:"Mac preparation/evaluation; original timing and inferred same-sentence continuity are separate. Reused labels do not establish a fresh blind test.",
            algorithm:AnchoredWindowMatcher.version,assembly:SentenceEvidenceAccumulator.version,pipeline:AlignmentPipeline.version,
            continuityPolicy:SentenceContinuityPolicy.version,
            provenance:provenance,sourceSentences:index.sentences.count,sourceTokens:index.tokens.count,
            trustedSentences:restored.sentences.count,unmatchedSentences:restored.unmatchedSentenceIDs.count,timedSpans:restored.spans.count,
            originalTimedSpans:restored.spans.filter{$0.kind == .timedUnit}.count,
            sentenceContinuitySpans:restored.spans.filter{$0.kind == .sentenceContinuity}.count,
            processedWindows:result.processedWindows,exactTokenPairs:result.exactTokenPairs,ambiguousWindows:result.ambiguousWindows,windowReasons:result.windowReasons,sourceAlignedBoundaries:result.sourceAlignedBoundaries,mapBytes:map.count,
            sourceVerificationAndIndexingSeconds:seconds(start.duration(to:indexed)),matchingSeconds:seconds(indexed.duration(to:matched)),
            wallSecondsBeforePublishing:seconds(start.duration(to:.now)),evaluation:evaluation,labelsSHA256:labelsSHA,developmentLabelsSHA256:developmentSHA,
            evaluationSplit:split,annotationProtocol:annotationProtocol,correctSentenceCoverage:evaluation?.correctSentenceCoverage,
            trustedTimingSuccess:evaluation?.trustedTimingSuccess)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
        let reportData = try encoder.encode(report)
        let staging = output.deletingLastPathComponent().appending(path:".alignment-staging-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at:staging,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:staging) }
        try map.write(to:staging.appending(path:"map.json"),options:.atomic)
        try reportData.write(to:staging.appending(path:"report.json"),options:.atomic)
        if let labelSnapshot { try labelSnapshot.write(to:staging.appending(path:"labels.json"),options:.atomic) }
        if let developmentSnapshot { try developmentSnapshot.write(to:staging.appending(path:"development-labels.json"),options:.atomic) }
        try FileManager.default.moveItem(at:staging,to:output)
        print("Prepared \(result.processedWindows) windows; \(restored.sentences.count)/\(index.sentences.count) source sentences have timing evidence. This is not measured accuracy.")
    }
    static func main() async {
        guard CommandLine.arguments.count == 2 else {
            FileHandle.standardError.write(Data("Usage: BookSyncAlignmentLab <local-job.json>\n".utf8)); exit(2)
        }
        do { try await run(URL(filePath:CommandLine.arguments[1]).standardizedFileURL) }
        catch {
            let error = error as NSError
            FileHandle.standardError.write(Data("Alignment probe failed: \(error.domain) / \(error.code)\n".utf8)); exit(1)
        }
    }
}
