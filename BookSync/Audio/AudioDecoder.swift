import AVFoundation
import BookSyncCore
import Foundation

public struct DecodedAudioWindow: Sendable {
    public let url: URL
    public let sourceStart: Double
    public let duration: Double
    public let frameCount: Int64
    public let sampleRate: Double
}

public enum AudioDecoder {
    public enum DecodingError: Error, Equatable {
        case resourceLimit, invalidRange, unsupportedFormat, outputExists, conversionFailed
    }

    /// Source positions are absolute frames. Resampling endpoints may round by
    /// at most two output frames; an early EOF is never a completed window.
    static func validateCoverage(consumed: Int64, required: Int64, produced: Int64, expected: Int64) throws {
        guard required > 0, consumed == required, expected > 0, expected <= Int64.max - 2,
              produced >= max(1, expected - 2), produced <= expected + 2 else {
            throw DecodingError.conversionFailed
        }
    }

    /// Synchronous bounded file work; callers run it away from the main actor.
    public static func decode(source: URL, range: AudioTimeRange, destination: URL,
                              sampleRate: Double = 16_000) throws -> DecodedAudioWindow {
        try Task.checkCancellation()
        guard range.end - range.start <= TranscriptionWindows.maximumDecodedDuration else {
            throw DecodingError.resourceLimit
        }
        guard source.isFileURL, destination.isFileURL, sampleRate.isFinite,
              (8_000...48_000).contains(sampleRate) else { throw DecodingError.unsupportedFormat }
        guard !FileManager.default.fileExists(atPath: destination.path) else { throw DecodingError.outputExists }
        let input = try AVAudioFile(forReading: source, commonFormat: .pcmFormatFloat32, interleaved: false)
        defer { input.close() }
        let inputRate = input.processingFormat.sampleRate
        guard inputRate.isFinite, (8_000...192_000).contains(inputRate),
              (1...8).contains(input.processingFormat.channelCount), input.length > 0,
              let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sampleRate,
                                        channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: input.processingFormat, to: format),
              let inputBuffer = AVAudioPCMBuffer(pcmFormat: input.processingFormat, frameCapacity: 4096),
              let outputBuffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096) else {
            throw DecodingError.unsupportedFormat
        }
        guard range.end <= Double(input.length) / inputRate,
              range.end * inputRate < Double(Int64.max - 4096) else { throw DecodingError.invalidRange }
        let firstFrame = Int64((range.start * inputRate).rounded(.down))
        let lastFrame = min(input.length, Int64((range.end * inputRate).rounded(.up)))
        guard lastFrame > firstFrame else { throw DecodingError.invalidRange }
        input.framePosition = firstFrame
        converter.downmix = true
        // Normal priming compensates converter latency. No leading-PCM shift.
        converter.primeMethod = .normal
        var writer: AVAudioFile?
        var success = false
        defer {
            writer?.close()
            if !success { try? FileManager.default.removeItem(at: destination) }
        }
        writer = try AVAudioFile(forWriting: destination, settings: format.settings,
                                 commonFormat: .pcmFormatFloat32, interleaved: false)
        var scratch = destination
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try scratch.setResourceValues(flags)
        var framesWritten: Int64 = 0
        let expectedOutput = Int64((Double(lastFrame - firstFrame) / inputRate * sampleRate).rounded(.up))
        let maximumOutput = expectedOutput + 32
        while true {
            try Task.checkCancellation()
            let before = input.framePosition
            var readFailure: Error?
            var conversionError: NSError?
            outputBuffer.frameLength = 0
            let status = converter.convert(to: outputBuffer, error: &conversionError) { requested, inputStatus in
                let remaining = min(lastFrame, input.length) - input.framePosition
                guard remaining > 0 else { inputStatus.pointee = .endOfStream; return nil }
                let count = AVAudioFrameCount(min(remaining, Int64(min(requested, 4096))))
                guard count > 0 else { inputStatus.pointee = .noDataNow; return nil }
                do {
                    try Task.checkCancellation()
                    try input.read(into: inputBuffer, frameCount: count)
                    inputStatus.pointee = inputBuffer.frameLength > 0 ? .haveData : .endOfStream
                    return inputBuffer.frameLength > 0 ? inputBuffer : nil
                } catch {
                    readFailure = error
                    inputStatus.pointee = .endOfStream
                    return nil
                }
            }
            if let readFailure { throw readFailure }
            if let conversionError { throw conversionError }
            guard status != .error else { throw DecodingError.conversionFailed }
            framesWritten += Int64(outputBuffer.frameLength)
            guard framesWritten <= maximumOutput else { throw DecodingError.conversionFailed }
            if outputBuffer.frameLength > 0 { try writer?.write(from: outputBuffer) }
            if status == .endOfStream { break }
            guard input.framePosition != before || outputBuffer.frameLength > 0 else {
                throw DecodingError.conversionFailed
            }
        }
        try Task.checkCancellation()
        try validateCoverage(consumed: input.framePosition, required: lastFrame,
                             produced: framesWritten, expected: expectedOutput)
        writer?.close() // Updates the CAF header before the provider reopens it.
        writer = nil
        success = true
        return DecodedAudioWindow(url: destination, sourceStart: Double(firstFrame) / inputRate,
                                  duration: Double(framesWritten) / sampleRate,
                                  frameCount: framesWritten, sampleRate: sampleRate)
    }
}
