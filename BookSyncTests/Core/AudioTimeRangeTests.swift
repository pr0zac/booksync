import BookSyncCore
import Foundation
import Testing

struct AudioTimeRangeTests {
    @Test("Checkpoint decoding cannot bypass interval validation", arguments: [
        #"{"start":-1,"end":2}"#, #"{"start":2,"end":1}"#,
        #"{"start":1,"end":1}"#, #"{"start":"NaN","end":2}"#,
    ])
    func rejectsInvalidCheckpoint(_ json: String) {
        let decoder = JSONDecoder()
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(positiveInfinity: "Inf", negativeInfinity: "-Inf", nan: "NaN")
        #expect(throws: AudioTimeRange.ValidationError.self) {
            try decoder.decode(AudioTimeRange.self, from: Data(json.utf8))
        }
    }

    @Test("Checkpoint intervals retain fractional original-media timestamps")
    func checkpointTimes() throws {
        let data = Data(#"{"start":28800.25,"end":28805.75}"#.utf8)
        let range = try JSONDecoder().decode(AudioTimeRange.self, from: data)
        #expect(range.start == 28_800.25)
        #expect(range.end == 28_805.75)
        #expect(try JSONDecoder().decode(AudioTimeRange.self, from: JSONEncoder().encode(range)) == range)
    }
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
