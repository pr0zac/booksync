import BookSyncCore
import Testing

struct TranscriptionWindowTests {
    @Test("Context overlaps preserve contiguous ownership and the original tail time")
    func tailAndContext() throws {
        let windows = try TranscriptionWindows.plan(duration: 650, length: 300, context: 5)
        try #require(windows.count == 3)
        #expect(windows.map(\.owned.start) == [0, 300, 600])
        #expect(windows.map(\.owned.end) == [300, 600, 650])
        #expect(windows.map(\.decoded.start) == [0, 295, 595])
        #expect(windows.map(\.decoded.end) == [305, 605, 650])
        #expect(!windows[0].owns(time: 300))
        #expect(windows[1].owns(time: 300))
        #expect(!windows[1].owns(time: .nan))
    }

    @Test("Eight-hour plans do not shift timestamps or add an empty final window")
    func longTimeline() throws {
        let windows = try TranscriptionWindows.plan(duration: 28_800, length: 300, context: 5)
        try #require(windows.count == 96)
        #expect(windows.last?.index == 95)
        #expect(windows.last?.owned.start == 28_500)
        #expect(windows.last?.owned.end == 28_800)
        #expect(windows.last?.decoded.start == 28_495)
        #expect(windows.last?.decoded.end == 28_800)
    }

    @Test("Invalid or unbounded window plans are rejected", arguments: [
        (0.0, 300.0, 5.0), (-1.0, 300.0, 5.0), (.nan, 300.0, 5.0),
        (.infinity, 300.0, 5.0), (650.0, 0.0, 5.0), (650.0, 300.0, -1.0),
        (650.0, 300.0, 300.0), (650.0, 300.0, .nan), (1e100, 300.0, 5.0),
        (28_800.0, 28_800.0, 0.0), (1200.0, 600.0, 1.0),
    ])
    func invalid(_ input: (Double, Double, Double)) {
        #expect(throws: TranscriptionWindows.PlanError.self) {
            try TranscriptionWindows.plan(duration: input.0, length: input.1, context: input.2)
        }
    }
}
