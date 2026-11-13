import BookSyncCore
import Foundation

public struct AnchoredWindowMatch: Equatable, Sendable {
    public let pairs: [TokenPair]
    public let audio: [MatchingAudioToken]
    public let ambiguous: Bool
    public let reason: WindowMatchReason
    init(pairs:[TokenPair],audio:[MatchingAudioToken],ambiguous:Bool,reason:WindowMatchReason = .matched) {
        self.pairs = pairs; self.audio = audio; self.ambiguous = ambiguous; self.reason = reason
    }
}
public enum WindowMatchReason: String, Codable, Sendable { case matched, noAnchors, insufficientContext, competingChains, competingContext }

public enum AnchoredWindowMatcher {
    public static let version = "unique-context-bounded-v5"
    private struct Run {
        var book: Int
        var audio: Int
        var length: Int
        var bookEnd: Int { book + length }
        var audioEnd: Int { audio + length }
    }
    public static func match(index: BookAnchorIndex, units: [TranscriptUnit]) throws -> AnchoredWindowMatch {
        try Task.checkCancellation()
        let audio = try MatchingTokens.audio(units)
        let anchors = try index.uniqueAnchors(in: audio)
        var runs: [Run] = []
        for anchor in anchors {
            if let last = runs.last, anchor.audioOffset <= last.audioEnd,
               anchor.bookOffset - anchor.audioOffset == last.book - last.audio {
                runs[runs.count - 1].length = max(last.length, anchor.audioOffset + anchor.length - last.audio)
            } else { runs.append(Run(book: anchor.bookOffset, audio: anchor.audioOffset, length: anchor.length)) }
        }
        // At most 262,144 chain comparisons, independently of total book size.
        guard runs.count <= 512 else { throw AlignmentError.resourceLimit }
        // A single duplicated/omitted word can make adjacent verified runs claim
        // the same source or audio edge. Withhold both ambiguous edges, preserving
        // their exact surrounding words. Substantial competing regions remain
        // untouched and must still fail the chain checks below.
        var prefix = [Int](repeating:0,count:runs.count), suffix = prefix
        if runs.count > 1 {
            for i in 1..<runs.count {
                let audioGap = runs[i].audio-runs[i-1].audioEnd
                let bookGap = runs[i].book-runs[i-1].bookEnd
                let overlap = max(0,-audioGap,-bookGap)
                if overlap > 0 && overlap < BookAnchorIndex.anchorLength,
                   abs(audioGap) < BookAnchorIndex.anchorLength, abs(bookGap) < BookAnchorIndex.anchorLength {
                    suffix[i-1] = overlap; prefix[i] = overlap
                }
            }
        }
        runs = runs.enumerated().compactMap { i, run in
            let length = run.length-prefix[i]-suffix[i]
            return length > 0 ? Run(book:run.book+prefix[i],audio:run.audio+prefix[i],length:length) : nil
        }
        guard !runs.isEmpty else { return AnchoredWindowMatch(pairs: [], audio: audio, ambiguous: false, reason:.noAnchors) }
        var scores = runs.map(\.length), predecessor = [Int?](repeating: nil, count: runs.count)
        var ways = [Int](repeating: 1, count: runs.count)
        for i in runs.indices {
            try Task.checkCancellation()
            for j in 0..<i {
                let a = runs[i].audio - runs[j].audioEnd, b = runs[i].book - runs[j].bookEnd
                guard a >= 0, b >= 0, a <= 512, b <= 512, abs(a - b) <= max(64, a / 2) else { continue }
                let score = scores[j] + runs[i].length
                if score > scores[i] { scores[i] = score; predecessor[i] = j; ways[i] = ways[j] }
                else if score == scores[i] { ways[i] = min(2, ways[i] + ways[j]) }
            }
        }
        let best = scores.max()!
        guard best >= 15 else { return AnchoredWindowMatch(pairs: [], audio: audio, ambiguous: false, reason:.insufficientContext) }
        let ends = scores.indices.filter { scores[$0] == best }
        guard ends.count == 1, ways[ends[0]] == 1 else { return AnchoredWindowMatch(pairs: [], audio: audio, ambiguous: true, reason:.competingChains) }
        var chain: [Int] = [], cursor: Int? = ends[0]
        while let i = cursor { chain.append(i); cursor = predecessor[i] }
        chain.reverse()
        // Several isolated common phrases are insufficient evidence of a book
        // correspondence, even when their short sentences match completely.
        guard chain.contains(where:{ runs[$0].length >= 15 }) else {
            return AnchoredWindowMatch(pairs:[],audio:audio,ambiguous:false,reason:.insufficientContext)
        }
        let selected = Set(chain)
        // Conflicting substantial source context invalidates this window. A local
        // match must not hide a reversed/repeated chapter or competing region.
        guard !runs.indices.contains(where: { !selected.contains($0) && runs[$0].length >= 15 }) else {
            return AnchoredWindowMatch(pairs: [], audio: audio, ambiguous: true, reason:.competingContext)
        }
        var pairs: [TokenPair] = []
        for (position, i) in chain.enumerated() {
            let run = runs[i]
            if position > 0 {
                let previous = runs[chain[position - 1]]
                let bookGap = Array(index.tokens[previous.bookEnd..<run.book])
                let audioGap = Array(audio[previous.audioEnd..<run.audio])
                if !bookGap.isEmpty, !audioGap.isEmpty, (bookGap.count + 1) * (audioGap.count + 1) <= 250_000 {
                    let gap = try BoundedSequenceMatcher.match(book: bookGap, audio: audioGap)
                    if !gap.ambiguous, Double(gap.editDistance) <= Double(max(bookGap.count, audioGap.count)) * 0.25 {
                        pairs += gap.pairs.map { TokenPair(bookOffset: previous.bookEnd + $0.bookOffset, audioOffset: previous.audioEnd + $0.audioOffset) }
                    }
                }
            }
            pairs += (0..<run.length).map { TokenPair(bookOffset: run.book + $0, audioOffset: run.audio + $0) }
        }
        return AnchoredWindowMatch(pairs: pairs, audio: audio, ambiguous: false)
    }
}
