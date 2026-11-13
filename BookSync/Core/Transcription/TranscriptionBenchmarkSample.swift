import Foundation

/// Explicit developer samples, never selected by normal application launch.
public enum TranscriptionBenchmarkSample: String, CaseIterable, Sendable {
    case long, mp3, m4b, offline, publicAlice, publicOz, publicPride
    public var filename: String {
        switch self {
        case .long: "TranscriptionLong.mp3"
        case .mp3, .offline: "TranscriptionShort.mp3"
        case .m4b: "TranscriptionShort.m4b"
        case .publicAlice: "AlignmentAlice.mp3"
        case .publicOz: "AlignmentOz.m4b"
        case .publicPride: "AlignmentPride.m4b"
        }
    }
    public var bookFilename: String? {
        switch self {
        case .publicAlice: "AlignmentAlice.epub"
        case .publicOz: "AlignmentOz.epub"
        case .publicPride: "AlignmentPride.epub"
        default: nil
        }
    }
    public var displayName: String {
        switch self {
        case .publicAlice: "Alice's Adventures in Wonderland"
        case .publicOz: "The Wonderful Wizard of Oz"
        case .publicPride: "Pride and Prejudice"
        case .long: "Eight-hour excerpt"
        case .mp3: "Short MP3"
        case .m4b: "Short M4B"
        case .offline: "Offline sample"
        }
    }
    public var requiresOffline: Bool { self == .offline }
    public var exercisesResume: Bool { self == .long || self == .publicAlice || self == .publicOz || self == .publicPride }
    public func duration(available: Double) throws -> Double {
        guard available.isFinite, available > 0 else { throw TranscriptError.invalidData }
        switch self {
        case .long:
            guard available >= 28_800 else { throw TranscriptError.invalidData }
            return 28_800
        case .mp3, .m4b, .offline: return min(60, available)
        case .publicAlice, .publicOz, .publicPride: return available
        }
    }
}
