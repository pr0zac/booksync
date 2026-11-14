import BookSyncCore
import Foundation
import Testing
import UIKit
@testable import BookSync

@MainActor
@Suite(.serialized)
struct PublicPreparationTests {
    @Test("Interrupted public preparation publishes resource evidence without completing a partial window",
          .enabled(if: DeviceExperiments.physicalDevice && DeviceExperiments.publicSamplesRequested), .timeLimit(.minutes(3)))
    func cancellationReport() async throws {
        let previous = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
        defer { UIApplication.shared.isIdleTimerDisabled = previous }
        let reportURL = TranscriptionBenchmark.interruptionURL("publicAlice")
        if FileManager.default.fileExists(atPath: reportURL.path) { try FileManager.default.removeItem(at: reportURL) }
        let (started, signal) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let (hold, release) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let job = Task {
            defer { signal.finish() }
            return try await TranscriptionBenchmark().run(mode: "publicAlice", runNamespace: UUID().uuidString) { value in
                if value.stage == "receiving" {
                    signal.yield(()); signal.finish()
                    for await _ in hold { break }
                }
            }
        }
        var received = false
        for await _ in started { received = true; break }
        job.cancel(); release.finish()
        await #expect(throws: CancellationError.self) { try await job.value }
        #expect(received)
        let data = try Data(contentsOf: reportURL)
        let report = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(report["reason"] as? String == "cancelled")
        #expect(report["completedCheckpoints"] as? Int == 0)
        #expect(report["remainingScratchBytes"] as? Int == 0)
        let resources = try #require(report["resources"] as? [String: Any])
        #expect((resources["processPeakResidentBytes"] as? Int ?? 0) > 0)
    }
    @Test("Public EPUB export preserves the actual sanitized source sentence identities",
          .enabled(if: DeviceExperiments.publicSamplesRequested), .timeLimit(.minutes(3)))
    func sourceIndex() async throws {
        let url = try await AlignmentSourceExporter.export(.publicAlice)
        let data = try Data(contentsOf: url)
        let value = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let bookURL = URL.cachesDirectory.appending(path: "AlignmentAlice.epub")
        #expect(value["bookSHA256"] as? String == (try FileFingerprint.sha256(bookURL)))
        #expect(value["sourceIndexVersion"] as? Int == 2)
        let records = try #require(value["sentences"] as? [[String: Any]])
        let actual = try await PublicationSession.open(file: bookURL)
        #expect(records.count == actual.sentences.count)
        #expect(records.first?["id"] as? String == actual.sentences.first?.id)
        #expect(records.first?["text"] as? String == actual.sentences.first?.originalText)
    }

    @Test("A cancelled EPUB export does not begin source access")
    func cancelledIndex() async throws {
        let job = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await AlignmentSourceExporter.export(.publicAlice)
        }
        await #expect(throws: CancellationError.self) { try await job.value }
    }

}
