import BookSyncCore
import Foundation

/// Incremental assembly admits only complete original timing units inside a
/// validated stitched window. One timing unit never gets split across sentences.
public struct SentenceEvidenceAccumulator: Sendable {
    public static let version = "complete-unit-first-word-80pct-exclusions-v2"
    private let index: BookAnchorIndex
    private let provenance: AlignmentProvenance
    private let firstTokens: [String:Int]
    private struct Evidence: Sendable {
        let sentenceID: String
        let positions: [Int]
        let range: AudioTimeRange
    }
    private var evidence: [Evidence] = []
    private var evidenceTokenCount = 0
    private var admittedEnd = 0.0
    public init(index: BookAnchorIndex, provenance: AlignmentProvenance) {
        self.index = index; self.provenance = provenance
        var first: [String:Int] = [:], offset = 0
        for sentence in index.sentences { first[sentence.id] = offset; offset += sentence.words.count }
        firstTokens = first
    }
    public mutating func add(_ match: AnchoredWindowMatch, admitted: AudioTimeRange) throws {
        try Task.checkCancellation()
        guard admitted.start >= admittedEnd, admitted.end <= provenance.audioDuration,
              !match.ambiguous || match.pairs.isEmpty else { throw AlignmentError.invalidInput }
        guard match.audio.count <= MatchingTokens.maximumAudioTokens, match.pairs.count <= MatchingTokens.maximumAudioTokens else { throw AlignmentError.resourceLimit }
        var byAudio: [Int:Int] = [:], previousBook = -1, previousAudio = -1
        for pair in match.pairs {
            guard index.tokens.indices.contains(pair.bookOffset), match.audio.indices.contains(pair.audioOffset),
                  pair.bookOffset > previousBook, pair.audioOffset > previousAudio,
                  index.tokens[pair.bookOffset] == match.audio[pair.audioOffset].value else { throw AlignmentError.invalidInput }
            byAudio[pair.audioOffset] = pair.bookOffset; previousBook = pair.bookOffset; previousAudio = pair.audioOffset
        }
        let groups = Dictionary(grouping:match.audio.indices,by:{ match.audio[$0].unitIndex })
        var pending: [(String,[Int],AudioTimeRange)] = []
        for key in groups.keys.sorted() {
            try Task.checkCancellation()
            let group = groups[key]!, range = match.audio[group[0]].range
            guard group.allSatisfy({ match.audio[$0].range == range }) else { throw AlignmentError.invalidInput }
            let positions = group.compactMap { byAudio[$0] }
            guard positions.count == group.count, let first = positions.first,
                  let id = index.sentenceID(atToken:first), positions.allSatisfy({ index.sentenceID(atToken:$0) == id }),
                  range.start >= admitted.start, range.end <= admitted.end else { continue }
            pending.append((id,positions,range))
        }
        let addedTokens = pending.reduce(0) { $0 + $1.1.count }
        guard evidence.count + pending.count <= 1_000_000,
              evidenceTokenCount + addedTokens <= 2_000_000 else { throw AlignmentError.resourceLimit }
        // Validation/cancellation above leaves this accumulator unchanged on failure.
        for (id,positions,range) in pending {
            evidence.append(Evidence(sentenceID:id,positions:positions,range:range))
        }
        evidenceTokenCount += addedTokens
        admittedEnd = admitted.end
    }
    public func build(excluding exclusions: [AudioTimeRange] = []) throws -> AlignmentMap {
        try Task.checkCancellation()
        guard exclusions.count <= 100_000 else { throw AlignmentError.resourceLimit }
        guard exclusions.allSatisfy({ $0.end <= provenance.audioDuration }) else { throw AlignmentError.invalidInput }
        let gaps = try TranscriptStitcher.mergedGaps(exclusions)
        let orderedEvidence = evidence.sorted {
            $0.range.start == $1.range.start ? $0.range.end < $1.range.end : $0.range.start < $1.range.start
        }
        var covered: [String:Set<Int>] = [:], starts: [String:Double] = [:]
        var supported: [AudioSentenceSpan] = [], gapIndex = 0
        for unit in orderedEvidence {
            try Task.checkCancellation()
            while gapIndex < gaps.count && gaps[gapIndex].end <= unit.range.start { gapIndex += 1 }
            // Later boundaries may expand a raw exclusion into an earlier
            // window. Withhold the whole original unit, then recompute coverage
            // and starts so removed evidence cannot keep a sentence trusted.
            if gapIndex < gaps.count && gaps[gapIndex].start < unit.range.end { continue }
            covered[unit.sentenceID,default:[]].formUnion(unit.positions)
            if unit.positions.first == firstTokens[unit.sentenceID] {
                starts[unit.sentenceID] = min(starts[unit.sentenceID] ?? unit.range.start,unit.range.start)
            }
            supported.append(AudioSentenceSpan(sentenceID:unit.sentenceID,range:unit.range))
        }
        let sentences = index.sentences.compactMap { sentence -> SentenceTiming? in
            guard let start = starts[sentence.id], let words = covered[sentence.id],
                  Double(words.count) >= Double(sentence.words.count) * 0.8 else { return nil }
            return SentenceTiming(sentenceID:sentence.id,start:start,matchedWords:words.count,totalWords:sentence.words.count)
        }
        let trusted = Set(sentences.map(\.sentenceID))
        let ordered = supported.filter { trusted.contains($0.sentenceID) }
        var spans: [AudioSentenceSpan] = []
        for span in ordered {
            try Task.checkCancellation()
            if let last = spans.last, last.sentenceID == span.sentenceID, span.range.start <= last.range.end {
                spans[spans.count-1] = AudioSentenceSpan(sentenceID:span.sentenceID,range:try AudioTimeRange(start:last.range.start,end:max(last.range.end,span.range.end)))
            } else { spans.append(span) }
        }
        // Reversed source order or competing audio intervals fail map validation;
        // callers must retain an explicit unsuccessful/uncertain preparation.
        return try AlignmentMap(provenance:provenance,index:index,sentences:sentences,spans:spans)
    }
}
