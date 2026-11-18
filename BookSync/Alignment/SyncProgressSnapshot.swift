/// Durable synchronization state. Audio times use the original media timeline.
public struct SyncProgressSnapshot: Codable, Equatable, Sendable {
    public let authority: SyncAuthority
    public let revision: UInt64
    public let readerSentence: String?
    public let audioTime: Double?
    public let mappedSentence: String?
    public let lastTrustedSentence: String?
    public let resumeTime: Double?
    /// Requested position of an unconfirmed seek. The actual time is stored separately.
    public let pendingSeekTarget: Double?

    public init(
        authority: SyncAuthority,
        revision: UInt64,
        readerSentence: String? = nil,
        audioTime: Double? = nil,
        mappedSentence: String? = nil,
        lastTrustedSentence: String? = nil,
        resumeTime: Double? = nil,
        pendingSeekTarget: Double? = nil
    ) {
        self.authority = authority
        self.revision = revision
        self.readerSentence = readerSentence
        self.audioTime = audioTime
        self.mappedSentence = mappedSentence
        self.lastTrustedSentence = lastTrustedSentence
        self.resumeTime = resumeTime
        self.pendingSeekTarget = pendingSeekTarget
    }
}

public enum SyncProgressSnapshotError: Error, Equatable, Sendable {
    case invalidState
}
