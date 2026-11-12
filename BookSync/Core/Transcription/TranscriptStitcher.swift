import Foundation

public struct TranscriptBoundary: Codable, Equatable, Sendable {
    public let leftEnd: Double
    public let rightStart: Double
    public let gap: AudioTimeRange?
    public let reason: String
}

public enum TranscriptStitcher {
    public static let version = "conservative-complete-runs-v1"
    public static func mergedGaps(_ ranges: [AudioTimeRange]) throws -> [AudioTimeRange] {
        var result: [AudioTimeRange] = []
        for range in ranges.sorted(by: { $0.start < $1.start }) {
            if let last = result.last, range.start <= last.end {
                result[result.count - 1] = try AudioTimeRange(start: last.start, end: max(last.end, range.end))
            } else { result.append(range) }
        }
        return result
    }

    public static func boundary(_ left: WindowTranscript, _ right: WindowTranscript) throws -> TranscriptBoundary {
        try left.validate(expected: left.window)
        try right.validate(expected: right.window)
        guard left.window.index + 1 == right.window.index,
              left.window.owned.end == right.window.owned.start else { throw TranscriptError.invalidData }
        let lo = max(left.inputRange.start, right.inputRange.start)
        let hi = min(left.inputRange.end, right.inputRange.end)
        let nominal = left.window.owned.end
        guard lo < hi else { throw TranscriptError.invalidData }
        func intersects(_ range: AudioTimeRange) -> Bool { range.start < hi && range.end > lo }
        let a = left.units.filter { intersects($0.range) }, b = right.units.filter { intersects($0.range) }
        let untimed = (left.segments + right.segments).filter { $0.untimedCharacters > 0 && intersects($0.range) }
        if a.isEmpty && b.isEmpty && untimed.isEmpty {
            return TranscriptBoundary(leftEnd: nominal, rightStart: nominal, gap: nil, reason: "noTimedContext")
        }
        let completeA = a.filter { $0.range.start >= lo && $0.range.end <= hi }
        let completeB = b.filter { $0.range.start >= lo && $0.range.end <= hi }
        if untimed.isEmpty, completeA.count >= 6, completeA.count == a.count, completeB.count == b.count, completeA.count == completeB.count,
           zip(completeA, completeB).allSatisfy({ x, y in
               x.key == y.key && abs(x.range.start - y.range.start) <= 0.1 && abs(x.range.end - y.range.end) <= 0.1
           }) {
            let candidates = (2...(completeA.count - 2)).filter { i in
                completeA.prefix(i).allSatisfy { $0.range.end <= min(completeA[i].range.start, completeB[i].range.start) } &&
                completeB.prefix(i).allSatisfy { $0.range.end <= completeB[i].range.start }
            }
            if let cut = candidates.min(by: { i, j in
                abs(((completeA.prefix(i).map(\.range.end).max()!) + completeB[i].range.start) / 2 - nominal) <
                abs(((completeA.prefix(j).map(\.range.end).max()!) + completeB[j].range.start) / 2 - nominal)
            }) {
                return TranscriptBoundary(leftEnd: completeA.prefix(cut).map(\.range.end).max()!, rightStart: completeB[cut].range.start,
                                          gap: nil, reason: "agreed")
            }
        }
        // Discard complete uncertain units, expanding beyond the context edge when necessary.
        let ranges = (left.units + right.units).map(\.range) +
            (left.segments + right.segments).filter { $0.untimedCharacters > 0 }.map(\.range)
        var start = lo, end = hi
        while true {
            let intersecting = ranges.filter { $0.start < end && $0.end > start }
            let expandedStart = min(start, intersecting.map(\.start).min() ?? start)
            let expandedEnd = max(end, intersecting.map(\.end).max() ?? end)
            if expandedStart == start && expandedEnd == end { break }
            start = expandedStart; end = expandedEnd
        }
        return TranscriptBoundary(leftEnd: start, rightStart: end, gap: try AudioTimeRange(start: start, end: end), reason: "uncertain")
    }
}
