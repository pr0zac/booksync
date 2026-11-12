import Foundation
import Testing
@testable import BookSyncCore

struct TranscriptStitcherTests {
    private func pair(jitter: Double = 0, alter: Bool = false, untimed: Bool = false) throws -> (WindowTranscript, WindowTranscript) {
        let windows = try TranscriptionWindows.plan(duration: 24, length: 12, context: 5)
        let words = "This synthetic sentence crosses the nominal window boundary without duplication.".split(separator: " ").map(String.init)
        let a = try (0..<10).map { try TranscriptUnit(text: words[$0], range: AudioTimeRange(start: 7.2 + Double($0), end: 7.6 + Double($0))) }
        let b = try a.enumerated().map { i, u in
            TranscriptUnit(text: alter && i == 5 ? "different" : u.text,
                           range: try AudioTimeRange(start: u.range.start + jitter, end: u.range.end + jitter))
        }
        return (WindowTranscript(window: windows[0], inputRange: windows[0].decoded,
                                 segments: [TranscriptSegment(text: "synthetic", range: windows[0].decoded, runs: a)]),
                WindowTranscript(window: windows[1], inputRange: windows[1].decoded,
                                 segments: [TranscriptSegment(text: "synthetic", range: windows[1].decoded, runs: b, untimedCharacters: untimed ? 4 : 0)]))
    }

    @Test("Matching complete runs choose one ownership boundary without retiming")
    func match() throws {
        let (a, b) = try pair(jitter: 0.03)
        let cut = try TranscriptStitcher.boundary(a, b)
        #expect(cut.reason == "agreed")
        #expect(cut.gap == nil)
        let selected = a.units.filter { $0.range.end <= cut.leftEnd } + b.units.filter { $0.range.start >= cut.rightStart }
        #expect(selected.count == 10)
        #expect(Set(selected.map(\.key)).count == 10)
    }

    @Test("Timing, text, or untimed disagreement produces an explicit overlap gap", arguments: [0, 1, 2])
    func uncertainty(_ kind: Int) throws {
        let (a, b) = try pair(jitter: kind == 0 ? 0.2 : 0, alter: kind == 1, untimed: kind == 2)
        let cut = try TranscriptStitcher.boundary(a, b)
        #expect(cut.reason == "uncertain")
        #expect(cut.gap != nil)
        #expect(cut.leftEnd <= 7.2)
        #expect(cut.rightStart >= 16.6)
    }

    @Test("Repeated anchors with opposite omissions cannot establish a cut")
    func repeated() throws {
        let (a, b) = try pair()
        let x = ["a", "b", "c", "a", "b", "c", "d", "e", "f", "g"]
        let y = ["b", "c", "a", "b", "c", "a", "d", "e", "f", "g"]
        func replace(_ v: WindowTranscript, _ words: [String]) -> WindowTranscript {
            let units = zip(v.units, words).map { TranscriptUnit(text: $1, range: $0.range) }
            return WindowTranscript(window: v.window, inputRange: v.inputRange,
                                    segments: [TranscriptSegment(text: "synthetic", range: v.inputRange, runs: units)])
        }
        #expect(try TranscriptStitcher.boundary(replace(a, x), replace(b, y)).gap != nil)
    }

    @Test("Gap expands to include a complete unit crossing an overlap edge")
    func crossing() throws {
        let (a, b) = try pair(alter: true)
        let extra = TranscriptUnit(text: "crossing", range: try AudioTimeRange(start: 6.8, end: 7.3))
        let value = WindowTranscript(window: a.window, inputRange: a.inputRange,
                                     segments: [TranscriptSegment(text: "synthetic", range: a.inputRange, runs: [extra] + a.units)])
        #expect(try TranscriptStitcher.boundary(value, b).gap?.start == 6.8)
    }

    @Test("A long crossing-edge unit cannot disappear behind an otherwise agreed anchor")
    func crossingAgreed() throws {
        let (a, b) = try pair()
        let crossing = TranscriptUnit(text: "long unit", range: try AudioTimeRange(start: 6.8, end: 13))
        let changed = WindowTranscript(window: a.window, inputRange: a.inputRange,
                                       segments: [TranscriptSegment(text: "synthetic", range: a.inputRange, runs: [crossing] + a.units)])
        #expect(try TranscriptStitcher.boundary(changed, b).reason == "uncertain")
    }

    @Test("Uncertainty expansion reaches every unit dropped by the resulting ownership cut")
    func expandingGap() throws {
        let (a, b) = try pair(alter: true)
        let before = TranscriptUnit(text: "before", range: try AudioTimeRange(start: 5.8, end: 6.9))
        let crossing = TranscriptUnit(text: "crossing", range: try AudioTimeRange(start: 6.8, end: 7.3))
        let changed = WindowTranscript(window: a.window, inputRange: a.inputRange,
                                       segments: [TranscriptSegment(text: "synthetic", range: a.inputRange, runs: [before, crossing] + a.units)])
        #expect(try TranscriptStitcher.boundary(changed, b).gap?.start == 5.8)
    }

    @Test("A nested long timing run is preserved or represented by an uncertain gap")
    func nestedRun() throws {
        let (a, b) = try pair()
        func nested(_ value: WindowTranscript) throws -> WindowTranscript {
            let first = TranscriptUnit(text: value.units[0].text, range: try AudioTimeRange(start: value.units[0].range.start, end: 16.9))
            return WindowTranscript(window: value.window, inputRange: value.inputRange,
                                    segments: [TranscriptSegment(text: "synthetic", range: value.inputRange, runs: [first] + value.units.dropFirst())])
        }
        #expect(try TranscriptStitcher.boundary(nested(a), nested(b)).reason == "uncertain")
    }

    @Test("Different timing-run segmentation is not split into invented word timings")
    func multiToken() throws {
        let (a, b) = try pair()
        let merged = TranscriptUnit(text: b.units[0].text + " " + b.units[1].text,
                                    range: try AudioTimeRange(start: b.units[0].range.start, end: b.units[1].range.end))
        let changed = WindowTranscript(window: b.window, inputRange: b.inputRange,
                                       segments: [TranscriptSegment(text: "synthetic", range: b.inputRange, runs: [merged] + b.units.dropFirst(2))])
        #expect(try TranscriptStitcher.boundary(a, changed).reason == "uncertain")
    }

    @Test("Empty recognition context makes no claim of silence or coverage")
    func empty() throws {
        let w = try TranscriptionWindows.plan(duration: 24, length: 12, context: 5)
        let cut = try TranscriptStitcher.boundary(WindowTranscript(window: w[0], inputRange: w[0].decoded, segments: []),
                                                WindowTranscript(window: w[1], inputRange: w[1].decoded, segments: []))
        #expect(cut.reason == "noTimedContext")
        #expect(cut.gap == nil)
    }
    @Test("Overlapping uncertainty ranges count each second only once")
    func gapUnion() throws {
        let input = try [AudioTimeRange(start: 10, end: 20), AudioTimeRange(start: 18, end: 30),
                         AudioTimeRange(start: 5, end: 12), AudioTimeRange(start: 40, end: 41)]
        #expect(try TranscriptStitcher.mergedGaps(input) == [AudioTimeRange(start: 5, end: 30), AudioTimeRange(start: 40, end: 41)])
    }

}
