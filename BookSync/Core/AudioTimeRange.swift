/// An interval on the original media timeline, measured in seconds.
public struct AudioTimeRange: Codable, Equatable, Sendable {
    public enum ValidationError: Error {
        case invalidBounds
    }

    public let start: Double
    public let end: Double

    public init(start: Double, end: Double) throws {
        guard start.isFinite, end.isFinite, start >= 0, end > start else {
            throw ValidationError.invalidBounds
        }
        self.start = start
        self.end = end
    }

    private enum CodingKeys: String, CodingKey { case start, end }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(start: values.decode(Double.self, forKey: .start),
                      end: values.decode(Double.self, forKey: .end))
    }
}
