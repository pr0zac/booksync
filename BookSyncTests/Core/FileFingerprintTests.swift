import CryptoKit
import Foundation
import Testing
@testable import BookSyncCore

struct FileFingerprintTests {
    @Test("Streaming fingerprints include complete chunks and the partial final chunk")
    func chunks() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        var data = Data(repeating: 0x5a, count: 2 * 1_048_576)
        data.append(Data("a distinct tail".utf8))
        try data.write(to: url)
        let expected = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        #expect(try FileFingerprint.sha256(url) == expected)
    }
    @Test("Fingerprinting rejects remote URLs before any file access")
    func localOnly() throws {
        let remote = try #require(URL(string: "https://example.invalid/book.epub"))
        #expect(throws: FileFingerprint.Failure.fileURLRequired) { try FileFingerprint.sha256(remote) }
    }
    @Test("A cancelled fingerprint job does not open its source")
    func cancellation() async throws {
        let job = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try FileFingerprint.sha256(URL(fileURLWithPath: "/unavailable/source"))
        }
        await #expect(throws: CancellationError.self) { try await job.value }
    }
}
