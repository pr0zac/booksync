import CryptoKit
import Foundation

public enum FileFingerprint {
    public enum Failure: Error { case fileURLRequired }
    public static func sha256(_ url: URL) throws -> String {
        try Task.checkCancellation()
        guard url.isFileURL else { throw Failure.fileURLRequired }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var digest = SHA256()
        while true {
            try Task.checkCancellation()
            let data = try handle.read(upToCount: 1_048_576) ?? Data()
            if data.isEmpty { break }
            digest.update(data: data)
        }
        return digest.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
