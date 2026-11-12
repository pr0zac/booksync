import Foundation

public enum TranscriptError: Error { case invalidData, incompatibleCheckpoint, corruptCheckpoint, alreadyCompleted }

public struct TranscriptUnit: Codable, Equatable, Sendable {
    public let text: String
    public let range: AudioTimeRange
    public init(text: String, range: AudioTimeRange) { self.text = text; self.range = range }

    /// Matching only. Original text and the model's timing resolution survive.
    public var key: String {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                                  locale: Locale(identifier: "en_US_POSIX")).replacingOccurrences(of: "’", with: "'")
        guard folded.contains(where: { $0.isLetter || $0.isNumber }) else { return "" }
        return folded.filter { $0.isLetter || $0.isNumber || $0 == "'" }
    }
}

public struct TranscriptSegment: Codable, Equatable, Sendable {
    public let text: String
    public let range: AudioTimeRange
    public let runs: [TranscriptUnit]
    public let untimedCharacters: Int
    public init(text: String, range: AudioTimeRange, runs: [TranscriptUnit], untimedCharacters: Int = 0) {
        self.text = text; self.range = range; self.runs = runs; self.untimedCharacters = untimedCharacters
    }
}

public struct WindowTranscript: Codable, Equatable, Sendable {
    public let window: TranscriptionWindow
    public let inputRange: AudioTimeRange
    public let segments: [TranscriptSegment]
    public let decodeSeconds: Double
    public let analysisSeconds: Double
    public var units: [TranscriptUnit] { segments.flatMap(\.runs) }

    public init(window: TranscriptionWindow, inputRange: AudioTimeRange, segments: [TranscriptSegment],
                decodeSeconds: Double = 0, analysisSeconds: Double = 0) {
        self.window = window; self.inputRange = inputRange; self.segments = segments
        self.decodeSeconds = decodeSeconds; self.analysisSeconds = analysisSeconds
    }

    public func validate(expected: TranscriptionWindow) throws {
        guard window == expected, window.index >= 0,
              window.decoded.end - window.decoded.start <= TranscriptionWindows.maximumDecodedDuration,
              window.owned.start >= window.decoded.start, window.owned.end <= window.decoded.end,
              abs(inputRange.start - window.decoded.start) <= 0.001,
              abs(inputRange.end - window.decoded.end) <= 0.001,
              decodeSeconds.isFinite, decodeSeconds >= 0, analysisSeconds.isFinite, analysisSeconds >= 0 else {
            throw TranscriptError.invalidData
        }
        var previous = inputRange.start
        var globalRunStart = inputRange.start
        for segment in segments {
            guard !segment.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  segment.untimedCharacters >= 0,
                  segment.range.start >= previous, segment.range.start >= inputRange.start - 0.000001,
                  segment.range.end <= inputRange.end + 0.000001 else { throw TranscriptError.invalidData }
            previous = segment.range.start
            var runStart = segment.range.start
            for run in segment.runs {
                guard !run.key.isEmpty, run.range.start >= runStart, run.range.start >= globalRunStart,
                      run.range.start >= segment.range.start - 0.000001,
                      run.range.end <= segment.range.end + 0.000001 else { throw TranscriptError.invalidData }
                runStart = run.range.start
                globalRunStart = run.range.start
            }
        }
    }
}
