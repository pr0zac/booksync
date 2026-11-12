import BookSyncCore
import Testing

struct AudioTimeRangeTests {
    @Test("A range preserves the original audiobook timeline")
    func preservesOriginalTimes() throws {
        let range = try AudioTimeRange(start: 28_800.25, end: 28_805.75)
        #expect(range.start == 28_800.25)
        #expect(range.end == 28_805.75)
    }

    // These cases catch accepting negative, nonfinite, empty, or reversed spans
    // that would otherwise allow invalid seek/highlight intervals into a map.
    @Test("Invalid audio intervals are rejected", arguments: [
        (-1.0, 1.0), (0.0, 0.0), (2.0, 1.0), (1.0, 1.0),
        (Double.nan, 1.0), (0.0, Double.nan),
        (-Double.infinity, 1.0), (Double.infinity, Double.infinity),
        (0.0, Double.infinity), (0.0, -Double.infinity),
    ])
    func rejectsInvalidBounds(bounds: (Double, Double)) {
        #expect(throws: AudioTimeRange.ValidationError.invalidBounds) {
            try AudioTimeRange(start: bounds.0, end: bounds.1)
        }
    }
}
