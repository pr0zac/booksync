public struct TranscriptionWindow: Codable, Equatable, Sendable {
    public let index: Int
    public let owned: AudioTimeRange
    public let decoded: AudioTimeRange

    public func owns(time: Double) -> Bool {
        time.isFinite && time >= owned.start && time < owned.end
    }
}

public enum TranscriptionWindows {
    public static let maximumDecodedDuration: Double = 600
    public enum PlanError: Error { case invalidConfiguration }

    public static func plan(duration: Double, length: Double = 300, context: Double = 5) throws -> [TranscriptionWindow] {
        guard duration.isFinite, duration > 0, length.isFinite, length > 0,
              context.isFinite, context >= 0, context < length / 2,
              length + 2 * context <= maximumDecodedDuration else {
            throw PlanError.invalidConfiguration
        }
        let count = (duration / length).rounded(.up)
        // Bound even the plan allocation for corrupt duration metadata. PCM is
        // decoded on demand, never materialized for the whole plan.
        guard count.isFinite, count >= 1, count <= 10_000 else {
            throw PlanError.invalidConfiguration
        }
        return try (0..<Int(count)).map { index in
            let start = Double(index) * length
            let end = min(duration, Double(index + 1) * length)
            return TranscriptionWindow(
                index: index, owned: try AudioTimeRange(start: start, end: end),
                decoded: try AudioTimeRange(start: max(0, start - context), end: min(duration, end + context))
            )
        }
    }
}
