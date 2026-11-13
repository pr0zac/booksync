import BookSyncCore
import Foundation

public struct AlignmentProvenance: Codable, Equatable, Sendable {
    public let bookSHA256: String
    public let audioSHA256: String
    public let sourceIndexSignature: String
    public let transcriptionSignature: String
    public let transcriptIdentity: String
    public let audioDuration: Double
    public init(bookSHA256: String, audioSHA256: String, sourceIndexSignature: String, transcriptionSignature: String, transcriptIdentity: String, audioDuration: Double) throws {
        func hash(_ s: String) -> Bool { s.utf8.count == 64 && s.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) } }
        guard hash(bookSHA256), hash(audioSHA256), !sourceIndexSignature.isEmpty, sourceIndexSignature.utf8.count <= 512,
              !transcriptionSignature.isEmpty, transcriptionSignature.utf8.count <= 512, hash(transcriptIdentity), audioDuration.isFinite, audioDuration > 0 else { throw AlignmentError.invalidInput }
        self.bookSHA256 = bookSHA256; self.audioSHA256 = audioSHA256; self.sourceIndexSignature = sourceIndexSignature
        self.transcriptionSignature = transcriptionSignature; self.audioDuration = audioDuration
        self.transcriptIdentity = transcriptIdentity
    }
    private enum CodingKeys: String, CodingKey { case bookSHA256, audioSHA256, sourceIndexSignature, transcriptionSignature, transcriptIdentity, audioDuration }
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(bookSHA256:c.decode(String.self,forKey:.bookSHA256),audioSHA256:c.decode(String.self,forKey:.audioSHA256),
                      sourceIndexSignature:c.decode(String.self,forKey:.sourceIndexSignature),transcriptionSignature:c.decode(String.self,forKey:.transcriptionSignature),
                      transcriptIdentity:c.decode(String.self,forKey:.transcriptIdentity),audioDuration:c.decode(Double.self,forKey:.audioDuration))
    }
}

public struct SentenceTiming: Codable, Equatable, Sendable {
    public let sentenceID: String
    public let start: Double
    public let matchedWords: Int
    public let totalWords: Int
}

public enum AudioSentenceSpanKind: String, Codable, Equatable, Sendable {
    case timedUnit, sentenceContinuity
}

public struct AudioSentenceSpan: Codable, Equatable, Sendable {
    public let sentenceID: String
    public let range: AudioTimeRange
    public let kind: AudioSentenceSpanKind
    public init(sentenceID: String, range: AudioTimeRange, kind: AudioSentenceSpanKind = .timedUnit) {
        self.sentenceID = sentenceID; self.range = range; self.kind = kind
    }
}

/// Only validated, file/index-compatible maps expose synchronized lookups.
public struct AlignmentMap: Sendable {
    public let provenance: AlignmentProvenance
    public let sentences: [SentenceTiming]
    public let spans: [AudioSentenceSpan]
    public let gaps: [AudioTimeRange]
    public let unmatchedSentenceIDs: [String]
    private let starts: [String: Double]

    public init(provenance: AlignmentProvenance, index: BookAnchorIndex, sentences: [SentenceTiming], spans: [AudioSentenceSpan]) throws {
        guard sentences.count <= index.sentences.count, spans.count <= 1_000_000 else { throw AlignmentError.resourceLimit }
        let source = Dictionary(uniqueKeysWithValues:index.sentences.enumerated().map { ($0.element.id,($0.offset,$0.element.words.count)) })
        var starts: [String:Double] = [:], previousSource = -1, previousTime = -1.0
        for sentence in sentences {
            guard let (position,count) = source[sentence.sentenceID], position > previousSource,
                  sentence.start.isFinite, sentence.start >= 0, sentence.start < provenance.audioDuration,
                  sentence.start > previousTime, sentence.totalWords == count,
                  sentence.matchedWords <= count, Double(sentence.matchedWords) >= Double(count) * 0.8 else { throw AlignmentError.invalidInput }
            starts[sentence.sentenceID] = sentence.start; previousSource = position; previousTime = sentence.start
        }
        var gaps: [AudioTimeRange] = [], first: [String:Double] = [:]
        var end = 0.0, spanSource = -1
        for (i,span) in spans.enumerated() {
            guard starts[span.sentenceID] != nil, let (position,_) = source[span.sentenceID],
                  position >= spanSource, span.range.start >= end, span.range.end <= provenance.audioDuration else { throw AlignmentError.invalidInput }
            if span.kind == .sentenceContinuity {
                guard i > 0, i + 1 < spans.count,
                      span.range.end - span.range.start <= SentenceContinuityPolicy.maximumGap,
                      spans[i-1].kind == .timedUnit, spans[i+1].kind == .timedUnit,
                      spans[i-1].sentenceID == span.sentenceID, spans[i+1].sentenceID == span.sentenceID,
                      spans[i-1].range.end == span.range.start, spans[i+1].range.start == span.range.end else { throw AlignmentError.invalidInput }
            }
            if span.range.start > end { gaps.append(try AudioTimeRange(start:end,end:span.range.start)) }
            if first[span.sentenceID] == nil { first[span.sentenceID] = span.range.start }
            end = span.range.end; spanSource = position
        }
        guard starts == first else { throw AlignmentError.invalidInput }
        if end < provenance.audioDuration { gaps.append(try AudioTimeRange(start:end,end:provenance.audioDuration)) }
        self.provenance = provenance; self.sentences = sentences; self.spans = spans; self.gaps = gaps; self.starts = starts
        unmatchedSentenceIDs = index.sentences.filter { starts[$0.id] == nil }.map(\.id)
    }
    public func time(for sentenceID: String) -> Double? { starts[sentenceID] }
    public func sentence(at time: Double) -> String? {
        span(at:time)?.sentenceID
    }
    public func timedSentence(at time: Double) -> String? {
        guard let value = span(at:time), value.kind == .timedUnit else { return nil }
        return value.sentenceID
    }
    public func span(at time: Double) -> AudioSentenceSpan? {
        guard time.isFinite, time >= 0, time < provenance.audioDuration else { return nil }
        var lower = 0, upper = spans.count
        while lower < upper {
            let middle = (lower + upper) / 2
            if spans[middle].range.start <= time { lower = middle + 1 } else { upper = middle }
        }
        guard lower > 0, time < spans[lower - 1].range.end else { return nil }
        return spans[lower - 1]
    }
    private struct Payload: Codable {
        let schema: Int
        let algorithm: String
        let normalization: String
        let stitching: String
        let assembly: String
        let pipeline: String
        let continuity: String
        let provenance: AlignmentProvenance
        let sentences: [SentenceTiming]
        let spans: [AudioSentenceSpan]
    }
    public func encoded(maximumBytes: Int = 64 * 1024 * 1024) throws -> Data {
        guard (1...64 * 1024 * 1024).contains(maximumBytes) else { throw AlignmentError.resourceLimit }
        let data = try JSONEncoder().encode(Payload(schema:2,algorithm:AnchoredWindowMatcher.version,normalization:MatchingTokens.version,
            stitching:TranscriptStitcher.version,assembly:SentenceEvidenceAccumulator.version,pipeline:AlignmentPipeline.version,
            continuity:SentenceContinuityPolicy.version,
            provenance:provenance,sentences:sentences,spans:spans))
        guard data.count <= maximumBytes else { throw AlignmentError.resourceLimit }
        return data
    }
    public static func decode(_ data: Data, expected: AlignmentProvenance, index: BookAnchorIndex) throws -> AlignmentMap {
        guard data.count <= 64 * 1024 * 1024 else { throw AlignmentError.resourceLimit }
        struct Header: Decodable {let schema: Int}
        guard try JSONDecoder().decode(Header.self,from:data).schema == 2 else { throw AlignmentError.incompatibleArtifacts }
        let value = try JSONDecoder().decode(Payload.self,from:data)
        guard value.schema == 2, value.algorithm == AnchoredWindowMatcher.version, value.normalization == MatchingTokens.version,
              value.stitching == TranscriptStitcher.version, value.assembly == SentenceEvidenceAccumulator.version,
              value.continuity == SentenceContinuityPolicy.version,
              value.pipeline == AlignmentPipeline.version, value.provenance == expected else { throw AlignmentError.incompatibleArtifacts }
        return try AlignmentMap(provenance:expected,index:index,sentences:value.sentences,spans:value.spans)
    }
}
