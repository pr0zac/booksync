import BookSyncCore
import Foundation
import Testing

struct PreparationIdentityTests {
    func identity(book: String = String(repeating: "a", count: 64), audio: String = String(repeating: "b", count: 64), duration: Double = 600, provider: String = "provider-v1", source: String = "source-v1", pipeline: String = "pipeline-v1") throws -> PreparationIdentity {
        try PreparationIdentity(bookSHA256: book, audioSHA256: audio, duration: duration, provider: provider, sourceVersion: source, pipelineVersion: pipeline)
    }
    @Test func bindsAllInputsAndPlan() throws {
        let base = try identity()
        #expect(base.digest == (try identity()).digest)
        #expect(base.digest != (try identity(book: String(repeating: "c", count: 64))).digest)
        #expect(base.digest != (try identity(audio: String(repeating: "c", count: 64))).digest)
        #expect(base.digest != (try identity(duration: 601)).digest)
        #expect(base.digest != (try identity(provider: "provider-v2")).digest)
        #expect(base.digest != (try identity(source: "source-v2")).digest)
        #expect(base.digest != (try identity(pipeline: "pipeline-v2")).digest)
        #expect(base.windowLength == 300 && base.windowContext == 5)
        #expect(throws: TranscriptError.invalidData) { try identity(duration: 0) }
        #expect(throws: TranscriptError.invalidData) { try identity(book: "bad") }
    }
}
