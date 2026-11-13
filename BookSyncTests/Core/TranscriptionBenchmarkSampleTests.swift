import Foundation
import Testing
@testable import BookSyncCore

struct TranscriptionBenchmarkSampleTests {
    @Test("Full public-pair preparation preserves the actual complete recording duration")
    func complete() throws {
        #expect(try TranscriptionBenchmarkSample.publicPride.duration(available: 37_380.25) == 37_380.25)
        #expect(TranscriptionBenchmarkSample.publicPride.filename == "AlignmentPride.m4b")
        #expect(TranscriptionBenchmarkSample.publicAlice.filename == "AlignmentAlice.mp3")
        #expect(TranscriptionBenchmarkSample.publicOz.filename == "AlignmentOz.m4b")
        #expect(TranscriptionBenchmarkSample.publicAlice.bookFilename == "AlignmentAlice.epub")
        #expect(TranscriptionBenchmarkSample.publicOz.bookFilename == "AlignmentOz.epub")
        #expect(TranscriptionBenchmarkSample.publicPride.bookFilename == "AlignmentPride.epub")
        #expect(TranscriptionBenchmarkSample.long.bookFilename == nil)
        #expect(TranscriptionBenchmarkSample(rawValue: "../../unselected") == nil)
    }
    @Test("Short samples clamp codec endpoints while the eight-hour case stays strict")
    func excerpts() throws {
        #expect(try TranscriptionBenchmarkSample.m4b.duration(available: 59.9789375) == 59.9789375)
        #expect(try TranscriptionBenchmarkSample.mp3.duration(available: 100) == 60)
        #expect(try TranscriptionBenchmarkSample.long.duration(available: 40_000) == 28_800)
        #expect(throws: TranscriptError.invalidData) { try TranscriptionBenchmarkSample.long.duration(available: 28_799) }
        #expect(TranscriptionBenchmarkSample.offline.requiresOffline)
        #expect(!TranscriptionBenchmarkSample.publicPride.requiresOffline)
    }
    @Test("Nonfinite and empty source timelines cannot create jobs", arguments: [Double.nan, .infinity, 0, -1])
    func invalid(_ value: Double) {
        #expect(throws: TranscriptError.invalidData) { try TranscriptionBenchmarkSample.publicAlice.duration(available: value) }
    }
}
