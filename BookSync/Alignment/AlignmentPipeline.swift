import BookSyncCore
import Foundation

public struct AlignmentPipelineResult: Sendable {
    public let map: AlignmentMap
    public let processedWindows: Int
    public let exactTokenPairs: Int
    public let ambiguousWindows: Int
    public let windowReasons: [String:Int]
    public let sourceAlignedBoundaries: Int
}

public enum AlignmentPipeline {
    public static let version = "same-sentence-continuity-window-admission-v4"
    public static func run(index: BookAnchorIndex, provenance: AlignmentProvenance, store: TranscriptCheckpointStore) async throws -> AlignmentPipelineResult {
        try Task.checkCancellation()
        guard store.identity == provenance.transcriptIdentity else { throw AlignmentError.incompatibleArtifacts }
        let windows = try TranscriptionWindows.plan(duration:provenance.audioDuration)
        guard var current = try await store.read(windows[0]) else { throw AlignmentError.incompleteTranscript }
        var currentMatch = try AnchoredWindowMatcher.match(index:index,units:current.units)
        var assembly = SentenceEvidenceAccumulator(index:index,provenance:provenance)
        var previous: AlignmentBoundary?, exactPairs = 0, ambiguous = 0, refined = 0, reasons: [String:Int] = [:]
        var exclusions: [AudioTimeRange] = []
        for i in windows.indices {
            try Task.checkCancellation()
            var next: WindowTranscript?, nextMatch: AnchoredWindowMatch?, boundary: AlignmentBoundary?
            if i + 1 < windows.count {
                guard let value = try await store.read(windows[i+1]) else { throw AlignmentError.incompleteTranscript }
                next = value
                let match = try AnchoredWindowMatcher.match(index:index,units:value.units)
                nextMatch = match
                let raw = try TranscriptStitcher.boundary(current,value)
                boundary = try AlignmentBoundaryResolver.resolve(index:index,left:current,right:value,
                    leftMatch:currentMatch,rightMatch:match,raw:raw)
                if boundary?.sourceAligned == true { refined += 1 }
                else if raw.reason == "uncertain" {
                    let low = max(0,raw.leftEnd), high = min(provenance.audioDuration,raw.rightStart)
                    if low < high { exclusions.append(try AudioTimeRange(start:low,end:high)) }
                }
            }
            // The decoder may round its input extent by less than one sample.
            // Restrict admission, never mutate/invent an original run timestamp.
            let lower = max(0,previous?.rightStart ?? current.inputRange.start)
            let upper = min(provenance.audioDuration,boundary?.leftEnd ?? current.inputRange.end)
            if lower < upper {
                let match = currentMatch
                reasons[match.reason.rawValue,default:0] += 1
                let vetoes: [AudioTimeRange] = try current.segments.compactMap { segment in
                    guard segment.untimedCharacters > 0 else { return nil }
                    let start = max(0,segment.range.start), end = min(provenance.audioDuration,segment.range.end)
                    return start < end ? try AudioTimeRange(start:start,end:end) : nil
                }
                try assembly.add(match,admitted:AudioTimeRange(start:lower,end:upper),continuityExclusions:vetoes)
                exactPairs += match.pairs.filter {
                    let range = match.audio[$0.audioOffset].range
                    return range.start >= lower && range.end <= upper
                }.count
                if match.ambiguous { ambiguous += 1 }
            } else { reasons["excludedByStitching",default:0] += 1 }
            previous = boundary
            if let next, let nextMatch { current = next; currentMatch = nextMatch }
        }
        return AlignmentPipelineResult(map:try assembly.build(excluding:exclusions),processedWindows:windows.count,exactTokenPairs:exactPairs,ambiguousWindows:ambiguous,windowReasons:reasons,sourceAlignedBoundaries:refined)
    }
}
