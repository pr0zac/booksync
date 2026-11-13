import CryptoKit
import Foundation

public actor TranscriptCheckpointStore {
    private struct Envelope: Codable {
        let schema: Int
        let identity: String
        let index: Int
        let finalized: Bool
        let digest: String
        let payload: Data
    }
    private let root: URL
    public nonisolated let identity: String
    public init(root: URL, identity: String) throws {
        guard root.isFileURL, !identity.isEmpty else { throw TranscriptError.invalidData }
        self.root = root; self.identity = identity
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        var directory = root
        var flags = URLResourceValues(); flags.isExcludedFromBackup = true
        try directory.setResourceValues(flags)
    }

    public nonisolated static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    public func read(_ expected: TranscriptionWindow) throws -> WindowTranscript? {
        try Task.checkCancellation()
        guard expected.index >= 0 else { throw TranscriptError.invalidData }
        let url = root.appending(path: "window-\(expected.index).json")
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 4 * 1024 * 1024 else {
            throw TranscriptError.corruptCheckpoint
        }
        let envelope: Envelope
        do { envelope = try JSONDecoder().decode(Envelope.self, from: Data(contentsOf: url)) }
        catch { throw TranscriptError.corruptCheckpoint }
        guard envelope.schema == 1, envelope.identity == identity else { throw TranscriptError.incompatibleCheckpoint }
        guard envelope.index == expected.index, envelope.finalized,
              Self.digest(envelope.payload) == envelope.digest else { throw TranscriptError.corruptCheckpoint }
        do {
            let value = try JSONDecoder().decode(WindowTranscript.self, from: envelope.payload)
            try value.validate(expected: expected)
            return value
        } catch { throw TranscriptError.corruptCheckpoint }
    }

    /// Preserve damaged bytes for diagnosis, then permit regeneration from the source.
    /// Valid completed output and incompatible identities are never replaced.
    @discardableResult
    public func recoverCorrupt(_ expected: TranscriptionWindow) throws -> Bool {
        do { _ = try read(expected); return false }
        catch TranscriptError.corruptCheckpoint {
            try Task.checkCancellation()
            let directory = root.appending(path: "quarantine")
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: root.appending(path: "window-\(expected.index).json"),
                                             to: directory.appending(path: UUID().uuidString + ".json"))
            return true
        }
    }

    public func write(_ value: WindowTranscript) throws {
        try Task.checkCancellation()
        try value.validate(expected: value.window)
        if let previous = try read(value.window) {
            guard previous == value else { throw TranscriptError.alreadyCompleted }
            return
        }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let payload = try encoder.encode(value)
        guard payload.count <= 2 * 1024 * 1024 else { throw TranscriptError.invalidData }
        let envelope = Envelope(schema: 1, identity: identity, index: value.window.index,
                                finalized: true, digest: Self.digest(payload), payload: payload)
        let data = try encoder.encode(envelope)
        try Task.checkCancellation()
        // Payload, status, identity, and checksum publish in one atomic envelope.
        try data.write(to: root.appending(path: "window-\(value.window.index).json"), options: .atomic)
    }
}
