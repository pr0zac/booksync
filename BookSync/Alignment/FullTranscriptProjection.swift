import BookSyncCore
import Foundation

/// A complete ASR lexical sequence for later processing, with no new timing or
/// source qualification. Untimed words remain context; they are never omitted.
/// Identities are local to one exact checkpoint, across its segments. Callers must
/// bind captured checkpoint bytes/hash; window/profile headers are not identity.
/// Re-import requires rebuilding from that checkpoint, not decoding this output.
public struct FullTranscriptProjection: Encodable, Equatable, Sendable {
    public enum OpaqueReason: String, Encodable, Sendable {
        case untimed, ambiguousRunPlacement
    }
    public enum WordIdentity: Encodable, Equatable, Sendable {
        case native(unitIndex: Int, audioOffset: Int, wordInUnit: Int)
        case opaque(segmentIndex: Int, wordInSegment: Int, reason: OpaqueReason)
    }
    public struct Word: Encodable, Equatable, Sendable {
        public let value: String
        public let decoderOrdinal: Int
        public let segmentIndex: Int
        public let wordInSegment: Int
        public let identity: WordIdentity
    }
    /// Retained run metadata is not proof of placement. In an ambiguous segment,
    /// every word remains opaque even though these original runs are preserved.
    public struct NativeRun: Encodable, Equatable, Sendable {
        public let unitIndex: Int
        public let segmentIndex: Int
        public let runInSegment: Int
        public let audioOffsets: Range<Int>
        /// The unchanged whole ASR run range; this is not a word boundary.
        public let range: AudioTimeRange
    }
    public enum SegmentStatus: String, Encodable, Sendable {
        case unique, ambiguous, empty
    }
    public struct Segment: Encodable, Equatable, Sendable {
        public let index: Int
        public let originalRange: AudioTimeRange
        public let untimedCharacters: Int
        public let decoderWords: Range<Int>
        public let nativeUnits: Range<Int>
        public let status: SegmentStatus
    }

    public static let version = "complete-asr-whole-run-projection-v1"
    public static let maximumWork = 1_000_000
    public let projectionVersion: String
    public let matchingVersion: String
    public let windowIndex: Int
    public let inputRange: AudioTimeRange
    public let words: [Word]
    public let nativeRuns: [NativeRun]
    public let segments: [Segment]
    /// Bounded UTF-8 comparison work, not processing time or acoustic confidence.
    public let workUsed: Int

    public static func build(_ transcript: WindowTranscript,
                             workBudget: Int = maximumWork) throws -> Self {
        try Task.checkCancellation()
        guard workBudget > 0, workBudget <= maximumWork,
              transcript.segments.count <= 10_000 else { throw AlignmentError.resourceLimit }
        var textBytes = 0, unitCount = 0
        for segment in transcript.segments {
            guard segment.text.utf8.count <= 1_048_576 else { throw AlignmentError.resourceLimit }
            textBytes += segment.text.utf8.count
            unitCount += segment.runs.count
            guard unitCount <= 10_000, textBytes <= 2_097_152 else { throw AlignmentError.resourceLimit }
            for run in segment.runs {
                textBytes += run.text.utf8.count
                guard textBytes <= 2_097_152 else { throw AlignmentError.resourceLimit }
            }
        }
        try transcript.validate(expected: transcript.window)
        let nativeTokens = try MatchingTokens.audio(transcript.units)
        let tokensByUnit = Dictionary(grouping: nativeTokens, by: \.unitIndex)
        var words: [Word] = [], runs: [NativeRun] = [], segments: [Segment] = []
        var nativeIndex = 0, nativeOffset = 0, remaining = workBudget
        func equal(_ a: String, _ b: String) throws -> Bool {
            try Task.checkCancellation()
            let cost = max(1, max(a.utf8.count, b.utf8.count))
            guard cost <= remaining else { throw AlignmentError.resourceLimit }
            remaining -= cost
            return a == b
        }
        for (segmentIndex, segment) in transcript.segments.enumerated() {
            try Task.checkCancellation()
            let full = MatchingTokens.words(segment.text)
            guard full.count <= MatchingTokens.maximumAudioTokens - words.count else {
                throw AlignmentError.resourceLimit
            }
            let firstNative = nativeIndex, firstWord = words.count
            var blocks: [[String]] = []
            for (runIndex, run) in segment.runs.enumerated() {
                let values = tokensByUnit[nativeIndex, default: []].map(\.value)
                guard !values.isEmpty else { throw AlignmentError.incompleteTranscript }
                runs.append(NativeRun(unitIndex: nativeIndex, segmentIndex: segmentIndex,
                    runInSegment: runIndex, audioOffsets: nativeOffset..<(nativeOffset + values.count), range: run.range))
                blocks.append(values)
                nativeIndex += 1
                nativeOffset += values.count
            }
            if segment.untimedCharacters == 0,
               blocks.reduce(0, { $0 + $1.count }) != full.count {
                throw AlignmentError.incompleteTranscript
            }
            // The earliest and latest ordered whole-block embeddings agree iff
            // the placement is unique. Never choose an occurrence by its time.
            var earliest: [Int] = [], latest = Array(repeating: 0, count: blocks.count)
            var cursor = 0
            for block in blocks {
                var found: Int?
                if cursor <= full.count - block.count {
                    for start in cursor...(full.count - block.count) {
                        var matches = true
                        for i in block.indices where matches { matches = try equal(full[start + i], block[i]) }
                        if matches { found = start; break }
                    }
                }
                guard let found else { throw AlignmentError.incompleteTranscript }
                earliest.append(found)
                cursor = found + block.count
            }
            cursor = full.count
            for index in blocks.indices.reversed() {
                let block = blocks[index]
                var found: Int?
                if cursor >= block.count {
                    for start in stride(from: cursor - block.count, through: 0, by: -1) {
                        var matches = true
                        for i in block.indices where matches { matches = try equal(full[start + i], block[i]) }
                        if matches { found = start; break }
                    }
                }
                guard let found else { throw AlignmentError.incompleteTranscript }
                latest[index] = found
                cursor = found
            }
            let ambiguous = earliest != latest
            var identity: [Int: WordIdentity] = [:]
            if !ambiguous {
                for index in blocks.indices {
                    let run = runs[firstNative + index]
                    for word in blocks[index].indices {
                        identity[earliest[index] + word] = .native(unitIndex: run.unitIndex,
                            audioOffset: run.audioOffsets.lowerBound + word, wordInUnit: word)
                    }
                }
            }
            for (index, value) in full.enumerated() {
                words.append(Word(value: value, decoderOrdinal: words.count, segmentIndex: segmentIndex,
                    wordInSegment: index, identity: identity[index] ?? .opaque(segmentIndex: segmentIndex,
                        wordInSegment: index, reason: ambiguous ? .ambiguousRunPlacement : .untimed)))
            }
            segments.append(Segment(index: segmentIndex, originalRange: segment.range,
                untimedCharacters: segment.untimedCharacters, decoderWords: firstWord..<words.count,
                nativeUnits: firstNative..<nativeIndex,
                status: full.isEmpty ? .empty : (ambiguous ? .ambiguous : .unique)))
        }
        return Self(projectionVersion: version, matchingVersion: MatchingTokens.version,
            windowIndex: transcript.window.index, inputRange: transcript.inputRange,
            words: words, nativeRuns: runs, segments: segments, workUsed: workBudget - remaining)
    }
}
