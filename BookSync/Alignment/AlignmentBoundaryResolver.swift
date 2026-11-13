import BookSyncCore
import Foundation

struct AlignmentBoundary: Equatable, Sendable {
    let leftEnd: Double
    let rightStart: Double
    let sourceAligned: Bool
    init(_ raw: TranscriptBoundary) {
        leftEnd = raw.leftEnd; rightStart = raw.rightStart; sourceAligned = false
    }
    init(leftEnd: Double, rightStart: Double) {
        self.leftEnd = leftEnd; self.rightStart = rightStart; sourceAligned = true
    }
}

/// Additional source evidence may resolve ownership of complete original runs.
/// It never changes a run timestamp or fills an interval without evidence.
enum AlignmentBoundaryResolver {
    static let version = "cut-local-source-consensus-125ms-v2"
    static let maximumTimingDifference = 0.125
    // Experimental outer context bound; this does not establish timing accuracy.
    static let maximumContextTimingDifference = 2.0
    static let maximumContextTokens = 512
    private struct Unit {
        let id: Int
        let books: [Int]
        let audios: [Int]
        let range: AudioTimeRange
    }
    private struct Shared {
        let book: Int
        let leftAudio: Int
        let rightAudio: Int
        let left: Unit
        let right: Unit
        var firstInBoth: Bool { book == left.books.first && book == right.books.first }
        var lastInBoth: Bool { book == left.books.last && book == right.books.last }
    }
    private static func cutTimingAgrees(_ run:[Shared],at cut:Int,
                                       leftGroups:[Int:[Shared]],rightGroups:[Int:[Shared]]) throws -> Bool {
        func nearest<S:Sequence>(_ values:S,_ path:KeyPath<Shared,Unit>) -> [Int] where S.Element == Shared {
            var result:[Int]=[]
            for value in values {
                let id=value[keyPath:path].id
                if !result.contains(id) {result.append(id)}
                if result.count == 2 {break}
            }
            return result
        }
        // Choose neighbors by source order before testing their timestamps.
        let before=run[..<cut],after=run[cut...]
        let lb=nearest(before.reversed(),\.left),la=nearest(after,\.left)
        let rb=nearest(before.reversed(),\.right),ra=nearest(after,\.right)
        guard lb.count == 2,la.count == 2,rb.count == 2,ra.count == 2 else {return false}
        var leftSeen=Set(lb+la),rightSeen=Set(rb+ra)
        guard leftSeen.count == 4,rightSeen.count == 4 else {return false}
        var queue=leftSeen.sorted().map { (true,$0) }+rightSeen.sorted().map { (false,$0) },position=0
        // Close over whole paired units, including different multiword groupings.
        // Each unit is visited once and each shared token at most twice.
        while position < queue.count {
            try Task.checkCancellation()
            let (isLeft,id)=queue[position];position += 1
            for value in (isLeft ? leftGroups[id] : rightGroups[id]) ?? [] {
                guard abs(value.left.range.start-value.right.range.start) <= maximumTimingDifference,
                      abs(value.left.range.end-value.right.range.end) <= maximumTimingDifference else {return false}
                if isLeft {
                    if rightSeen.insert(value.right.id).inserted {queue.append((false,value.right.id))}
                } else if leftSeen.insert(value.left.id).inserted {queue.append((true,value.left.id))}
            }
        }
        return true
    }
    private static func units(_ match: AnchoredWindowMatch, index: BookAnchorIndex) throws -> [Int:Unit] {
        guard match.audio.count <= MatchingTokens.maximumAudioTokens,
              match.pairs.count <= MatchingTokens.maximumAudioTokens else { throw AlignmentError.resourceLimit }
        var byAudio: [Int:Int] = [:], previousBook = -1, previousAudio = -1
        for pair in match.pairs {
            guard index.tokens.indices.contains(pair.bookOffset), match.audio.indices.contains(pair.audioOffset),
                  pair.bookOffset > previousBook, pair.audioOffset > previousAudio,
                  index.tokens[pair.bookOffset] == match.audio[pair.audioOffset].value else { throw AlignmentError.invalidInput }
            byAudio[pair.audioOffset] = pair.bookOffset
            previousBook = pair.bookOffset; previousAudio = pair.audioOffset
        }
        var result: [Int:Unit] = [:]
        for (id, group) in Dictionary(grouping:match.audio.indices,by:{ match.audio[$0].unitIndex }) {
            let range = match.audio[group[0]].range
            guard group.allSatisfy({ match.audio[$0].range == range }) else { throw AlignmentError.invalidInput }
            let books = group.compactMap { byAudio[$0] }
            guard books.count == group.count, let first = books.first, let sentence = index.sentenceID(atToken:first),
                  books.allSatisfy({ index.sentenceID(atToken:$0) == sentence }) else { continue }
            result[id] = Unit(id:id,books:books,audios:group,range:range)
        }
        return result
    }
    static func resolve(index: BookAnchorIndex, left: WindowTranscript, right: WindowTranscript,
                        leftMatch: AnchoredWindowMatch, rightMatch: AnchoredWindowMatch,
                        raw: TranscriptBoundary) throws -> AlignmentBoundary {
        try Task.checkCancellation()
        let fallback = AlignmentBoundary(raw)
        guard raw.reason == "uncertain", !leftMatch.ambiguous, !rightMatch.ambiguous,
              leftMatch.reason == .matched, rightMatch.reason == .matched else { return fallback }
        let low = max(left.inputRange.start,right.inputRange.start)
        let high = min(left.inputRange.end,right.inputRange.end)
        let nominal = left.window.owned.end
        guard low < high, low < nominal, nominal < high else { return fallback }
        // Expansion of the raw exclusion can extend beyond the decoded overlap.
        guard !(left.segments + right.segments).contains(where: {
            $0.untimedCharacters > 0 && $0.range.start < raw.rightStart && $0.range.end > raw.leftEnd
        }) else { return fallback }
        let a = try units(leftMatch,index:index), b = try units(rightMatch,index:index)
        let rightPairs = Dictionary(uniqueKeysWithValues:rightMatch.pairs.map { ($0.bookOffset,$0.audioOffset) })
        var common: [Shared] = []
        for pair in leftMatch.pairs {
            guard let other = rightPairs[pair.bookOffset],
                  let u = a[leftMatch.audio[pair.audioOffset].unitIndex],
                  let v = b[rightMatch.audio[other].unitIndex],
                  u.range.start >= low, v.range.start >= low, u.range.end <= high, v.range.end <= high,
                  abs(u.range.start-v.range.start) <= maximumContextTimingDifference,
                  abs(u.range.end-v.range.end) <= maximumContextTimingDifference else { continue }
            common.append(Shared(book:pair.bookOffset,leftAudio:pair.audioOffset,rightAudio:other,left:u,right:v))
            guard common.count <= maximumContextTokens else { return fallback }
        }
        var runs: [[Shared]] = []
        for token in common {
            if let last = runs.last?.last, token.book == last.book+1,
               token.leftAudio == last.leftAudio+1, token.rightAudio == last.rightAudio+1 {
                runs[runs.count-1].append(token)
            } else { runs.append([token]) }
        }
        var best: AlignmentBoundary?, bestDistance = Double.infinity, tied = false
        for original in runs {
            try Task.checkCancellation()
            var start = 0, end = original.count
            while start < end && !original[start].firstInBoth { start += 1 }
            while end > start && !original[end-1].lastInBoth { end -= 1 }
            guard end-start >= 15 else { continue }
            let run = Array(original[start..<end])
            let leftUnits = Dictionary(run.map { ($0.left.id,$0.left) },uniquingKeysWith:{ a,_ in a }).values
            let rightUnits = Dictionary(run.map { ($0.right.id,$0.right) },uniquingKeysWith:{ a,_ in a }).values
            guard leftUnits.count >= 6, rightUnits.count >= 6 else { continue }
            let leftGroups=Dictionary(grouping:run,by:{ $0.left.id }),rightGroups=Dictionary(grouping:run,by:{ $0.right.id })
            for i in 1..<run.count {
                let before = run[i-1], after = run[i]
                guard before.lastInBoth, after.firstInBoth else { continue }
                let leftEnd = before.left.range.end, rightStart = after.right.range.start
                guard leftEnd <= rightStart,
                      leftUnits.filter({ $0.books.last! <= before.book && $0.range.end <= leftEnd }).count >= 2,
                      rightUnits.filter({ $0.books.last! <= before.book && $0.range.end <= rightStart }).count >= 2,
                      leftUnits.filter({ $0.books.first! >= after.book && $0.range.start >= leftEnd }).count >= 2,
                      rightUnits.filter({ $0.books.first! >= after.book && $0.range.start >= rightStart }).count >= 2 else { continue }
                guard try cutTimingAgrees(run,at:i,leftGroups:leftGroups,rightGroups:rightGroups) else {continue}
                // Check every complete matched unit that assembly could admit,
                // including units outside the supporting run and original overlap.
                guard !a.values.contains(where:{ $0.range.end <= leftEnd && $0.books.last! > before.book }),
                      !b.values.contains(where:{ $0.range.start >= rightStart && $0.books.first! < after.book }) else { continue }
                let distance = abs((leftEnd+rightStart)/2-nominal)
                if distance < bestDistance-1e-9 {
                    best = AlignmentBoundary(leftEnd:leftEnd,rightStart:rightStart); bestDistance = distance; tied = false
                } else if abs(distance-bestDistance) <= 1e-9 { tied = true }
            }
        }
        return tied ? fallback : best ?? fallback
    }
}
