import Foundation

public struct TokenPair: Equatable, Sendable {
    public let bookOffset: Int
    public let audioOffset: Int
}
public struct SequenceMatch: Equatable, Sendable {
    public let pairs: [TokenPair]
    public let editDistance: Int
    public let ambiguous: Bool
}
public enum BoundedSequenceMatcher {
    public static func match(book: [String], audio: [MatchingAudioToken], maximumCells: Int = 250_000) throws -> SequenceMatch {
        try Task.checkCancellation()
        guard book.count <= 6000, audio.count <= MatchingTokens.maximumAudioTokens,
              (1...1_000_000).contains(maximumCells) else { throw AlignmentError.resourceLimit }
        let columns = audio.count + 1, cells = (book.count + 1) * columns
        guard cells <= maximumCells else { throw AlignmentError.resourceLimit }
        var cost = [UInt16](repeating: 0, count: cells)
        // Saturate path counts at two: one path is unique, two or more are ambiguous.
        var paths = [UInt8](repeating: 1, count: cells)
        for i in 0...book.count { cost[i * columns] = UInt16(i) }
        for j in 0...audio.count { cost[j] = UInt16(j) }
        if !book.isEmpty && !audio.isEmpty {
            for i in 1...book.count {
                try Task.checkCancellation()
                for j in 1...audio.count {
                    let diagonal = (i - 1) * columns + j - 1
                    let up = (i - 1) * columns + j, left = i * columns + j - 1
                    let replacement = cost[diagonal] + (book[i - 1] == audio[j - 1].value ? 0 : 1)
                    let deletion = cost[up] + 1, insertion = cost[left] + 1
                    let best = min(replacement, deletion, insertion)
                    cost[i * columns + j] = best
                    var count = 0
                    if replacement == best { count += Int(paths[diagonal]) }
                    if deletion == best { count += Int(paths[up]) }
                    if insertion == best { count += Int(paths[left]) }
                    paths[i * columns + j] = UInt8(min(2, count))
                }
            }
        }
        let distance = Int(cost[cells - 1])
        guard paths[cells - 1] == 1 else { return SequenceMatch(pairs: [], editDistance: distance, ambiguous: true) }
        var i = book.count, j = audio.count, pairs: [TokenPair] = []
        while i > 0 || j > 0 {
            if i > 0 && j > 0,
               cost[i * columns + j] == cost[(i - 1) * columns + j - 1] + (book[i - 1] == audio[j - 1].value ? 0 : 1) {
                if book[i - 1] == audio[j - 1].value { pairs.append(TokenPair(bookOffset: i - 1, audioOffset: j - 1)) }
                i -= 1; j -= 1
            } else if i > 0, cost[i * columns + j] == cost[(i - 1) * columns + j] + 1 { i -= 1 }
            else { j -= 1 }
        }
        return SequenceMatch(pairs: pairs.reversed(), editDistance: distance, ambiguous: false)
    }
}
