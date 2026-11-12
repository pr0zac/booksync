import AVFoundation
@testable import BookSyncAudio
import BookSyncCore
import Foundation
import Testing

private final class AudioFixtureToken: NSObject {}

struct AudioDecoderTests {
    @Test("Completion requires all requested source frames and resampled output", arguments: [
        (105_839 as Int64, 105_840 as Int64, 24_000 as Int64, 24_000 as Int64),
        (105_840, 105_840, 23_997, 24_000),
        (105_840, 105_840, 24_003, 24_000),
        (105_840, 105_840, 0, 24_000),
    ])
    func incompleteCoverage(_ value: (Int64, Int64, Int64, Int64)) {
        #expect(throws: AudioDecoder.DecodingError.conversionFailed) {
            try AudioDecoder.validateCoverage(consumed: value.0, required: value.1,
                                              produced: value.2, expected: value.3)
        }
    }

    @Test("Complete output permits only endpoint rounding tolerance")
    func completeCoverage() throws {
        try AudioDecoder.validateCoverage(consumed: 105_840, required: 105_840, produced: 23_999, expected: 24_000)
    }

    @Test("Full files and short tails drain correctly at source EOF", arguments: ["mp3", "m4b"])
    func sourceEOF(_ type: String) throws {
        let source = try fixture(type)
        let input = try AVAudioFile(forReading: source)
        let end = Double(input.length) / input.processingFormat.sampleRate
        input.close()
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let full = try AudioDecoder.decode(source: source, range: AudioTimeRange(start: 0, end: end),
                                           destination: directory.appending(path: "full.caf"))
        #expect(abs(full.frameCount - Int64((end * 16_000).rounded())) <= 2)
        let tail = try AudioDecoder.decode(source: source, range: AudioTimeRange(start: end - 0.03, end: end),
                                           destination: directory.appending(path: "tail.caf"))
        #expect(abs(tail.frameCount - 480) <= 2)
    }

    @Test("Truncated sources never publish partial PCM as a completed window")
    func truncatedSource() throws {
        let original = try Data(contentsOf: fixture("mp3"))
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = directory.appending(path: "truncated.mp3")
        try original.prefix(original.count / 2).write(to: source)
        let destination = directory.appending(path: "partial.caf")
        #expect(throws: (any Error).self) {
            try AudioDecoder.decode(source: source, range: AudioTimeRange(start: 0, end: 3.8), destination: destination)
        }
        #expect(!FileManager.default.fileExists(atPath: destination.path))
    }

    @Test("Cancelled decoding creates no scratch file")
    func cancellation() async throws {
        let source = try fixture("mp3")
        let destination = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".caf")
        let cancelled = await Task.detached {
            withUnsafeCurrentTask { $0?.cancel() }
            do {
                _ = try AudioDecoder.decode(source: source, range: AudioTimeRange(start: 0, end: 1), destination: destination)
                return false
            } catch is CancellationError { return true }
            catch { return false }
        }.value
        #expect(cancelled)
        #expect(!FileManager.default.fileExists(atPath: destination.path))
    }

    @Test("Out-of-file windows fail without leaving output")
    func outOfFile() throws {
        let destination = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".caf")
        #expect(throws: AudioDecoder.DecodingError.invalidRange) {
            try AudioDecoder.decode(source: fixture("m4b"), range: AudioTimeRange(start: 3.9, end: 5), destination: destination)
        }
        #expect(!FileManager.default.fileExists(atPath: destination.path))
    }

    @Test("MP3 and M4B seeks retain pulse times through stereo-to-mono resampling", arguments: ["mp3", "m4b"])
    func pulseTimeline(_ type: String) throws {
        let source = try fixture(type)
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let decoded = try AudioDecoder.decode(source: source, range: AudioTimeRange(start: 0.9, end: 2.4),
                                              destination: directory.appending(path: "window.caf"))
        #expect(abs(decoded.sourceStart - 0.9) < 1.0 / 44_100)
        #expect(decoded.sampleRate == 16_000)
        #expect(abs(decoded.frameCount - 24_000) <= 2)
        let audio = try AVAudioFile(forReading: decoded.url)
        #expect(audio.processingFormat.channelCount == 1)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: 160))
        var frames: Int64 = 0
        var wasLoud = false
        var onsets: [Double] = []
        while audio.framePosition < audio.length {
            try audio.read(into: buffer, frameCount: AVAudioFrameCount(min(160, audio.length - audio.framePosition)))
            let samples = try #require(buffer.floatChannelData?[0])
            let energy = (0..<Int(buffer.frameLength)).reduce(0.0) { $0 + Double(samples[$1] * samples[$1]) }
            let loud = energy / Double(max(1, buffer.frameLength)) > 0.002
            if loud && !wasLoud { onsets.append(decoded.sourceStart + Double(frames) / 16_000) }
            wasLoud = loud
            frames += Int64(buffer.frameLength)
        }
        try #require(onsets.count == 2)
        #expect(abs(onsets[0] - 1.0) <= 0.03)
        #expect(abs(onsets[1] - 2.0) <= 0.03)
    }

    @Test("A whole-book decode request is rejected before creating PCM")
    func rangeBudget() throws {
        let destination = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".caf")
        #expect(throws: AudioDecoder.DecodingError.resourceLimit) {
            try AudioDecoder.decode(source: fixture("mp3"), range: AudioTimeRange(start: 0, end: 28_800),
                                    destination: destination)
        }
        #expect(!FileManager.default.fileExists(atPath: destination.path))
    }

    @Test("Decoding never overwrites an existing source or output")
    func noOverwrite() throws {
        let source = try fixture("mp3")
        let original = try Data(contentsOf: source)
        #expect(throws: AudioDecoder.DecodingError.outputExists) {
            try AudioDecoder.decode(source: source, range: AudioTimeRange(start: 0, end: 1), destination: source)
        }
        #expect(try Data(contentsOf: source) == original)
    }

    private func fixture(_ type: String) throws -> URL {
        #if SWIFT_PACKAGE
        try #require(Bundle.module.url(forResource: "AudioPulses", withExtension: type, subdirectory: "Fixtures"))
        #else
        try #require(Bundle(for: AudioFixtureToken.self).url(forResource: "AudioPulses", withExtension: type))
        #endif
    }
}
