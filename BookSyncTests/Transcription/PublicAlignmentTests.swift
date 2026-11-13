import BookSyncAlignment
import BookSyncCore
import Foundation
import Testing
@testable import BookSync

@MainActor
@Suite(.serialized)
struct PublicAlignmentTests {
    @Test("Complete public phone transcripts produce reopenable maps with actual EPUB sentence identities",
          .enabled(if: DeviceExperiments.physicalDevice && DeviceExperiments.publicSamplesRequested), .timeLimit(.minutes(3)))
    func preparedBooks() async throws {
        for (sample, windows) in [(TranscriptionBenchmarkSample.publicAlice,34),(.publicOz,46),(.publicPride,125)] {
            let report = try await AlignmentBenchmark.run(sample)
            #expect(report.processedWindows == windows)
            #expect(report.trustedSentences > 0)
            #expect(report.resources.processPeakResidentBytes > 0)
            let book = try await PublicationSession.open(file:URL.cachesDirectory.appending(path:try #require(sample.bookFilename)))
            let index = try BookAnchorIndex(sentences:book.sentences.map(AlignmentSentence.init))
            let mapURL = URL.documentsDirectory.appending(path:report.artifactDirectory).appending(path:"map.json")
            let data = try Data(contentsOf:mapURL)
            #expect(TranscriptCheckpointStore.digest(data) == report.serializedMapSHA256)
            let map = try AlignmentMap.decode(data,expected:report.provenance,index:index)
            #expect(map.sentences.count == report.trustedSentences)
            #expect(map.spans.count == report.timedSpans)
            #expect(report.schema == 3)
            #expect(report.continuityPolicy == SentenceContinuityPolicy.version)
            #expect(report.originalTimedSpans == map.spans.filter{$0.kind == .timedUnit}.count)
            #expect(report.sentenceContinuitySpans == map.spans.filter{$0.kind == .sentenceContinuity}.count)
            #expect(report.provenance.bookSHA256 == (try FileFingerprint.sha256(URL.cachesDirectory.appending(path:try #require(sample.bookFilename)))))
            #expect(report.provenance.audioSHA256 == (try FileFingerprint.sha256(URL.cachesDirectory.appending(path:sample.filename))))
        }
    }
    @Test("Cancellation stops alignment before source access")
    func cancelled() async throws {
        let job = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await AlignmentBenchmark.run(.publicAlice)
        }
        await #expect(throws:CancellationError.self) { try await job.value }
    }
    @Test("The public alignment harness rejects other experiment modes")
    func otherModes() async {
        await #expect(throws:AlignmentError.invalidInput) { try await AlignmentBenchmark.run(.long) }
    }
}
