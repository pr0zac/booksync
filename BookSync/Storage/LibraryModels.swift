import Foundation
import BookSyncAlignment

public enum LibraryError: Error, Equatable, Sendable {
    case invalidRecord, unsupportedSchema, unsafePath, missingFile, missingSource, missingMap, staleRevision, incompatibleArtifact, resourceLimit
    /// The pair is gone from Books. Its remaining files will be retried during reconciliation.
    case deletionCleanupPending
    /// Reconciliation could not remove a pair's disposable scratch.
    case scratchCleanupPending
}
public enum AudioFormat: String, Codable, Sendable { case mp3, m4b }
public struct SourceFile: Codable, Equatable, Sendable {
    public let byteCount: Int64
    public let sha256: String
    public init(byteCount: Int64, sha256: String) { self.byteCount = byteCount; self.sha256 = sha256 }
}
/// The adopted map and reducer order for the positions saved by the session.
public struct SynchronizationMetadata: Codable, Equatable, Sendable {
    public let mapGeneration: UUID
    public let revision: UInt64
    public let pendingSeekTarget: Double?

    public init(mapGeneration: UUID, revision: UInt64, pendingSeekTarget: Double? = nil) {
        self.mapGeneration = mapGeneration
        self.revision = revision
        self.pendingSeekTarget = pendingSeekTarget
    }
}
public struct SessionSnapshot: Codable, Equatable, Sendable {
    public var mode: String
    public var readerLocator: Data?
    public var sourceAnchor: String?
    public var audioTime: Double?
    public var canonicalSentence: String?
    public var lastTrustedSentence: String?
    public var resumeTime: Double?
    public var lastUsedAt: Date?
    public var readerChapter: String?
    public var readerProgression: Double?
    public var eventRevision: UInt64
    public var synchronization: SynchronizationMetadata?
    public init(mode: String, readerLocator: Data? = nil, sourceAnchor: String? = nil, audioTime: Double? = nil, canonicalSentence: String? = nil, lastTrustedSentence: String? = nil, resumeTime: Double? = nil, eventRevision: UInt64 = 0, synchronization: SynchronizationMetadata? = nil) {
        self.mode = mode; self.readerLocator = readerLocator; self.sourceAnchor = sourceAnchor; self.audioTime = audioTime; self.canonicalSentence = canonicalSentence; self.lastTrustedSentence = lastTrustedSentence; self.resumeTime = resumeTime; self.eventRevision = eventRevision
        self.synchronization = synchronization
    }
}
public struct JobSnapshot: Codable, Equatable, Sendable {
    public var status: String
    public var stage: String
    public var pipelineVersion: String?
    public var provider: String?
    public var checkpointIdentity: String?
    public var completedWindows: Int
    public var totalWindows: Int?
    public var elapsed: Double
    public var errorCode: String?
    public init(status: String, stage: String, pipelineVersion: String? = nil, provider: String? = nil, checkpointIdentity: String? = nil, completedWindows: Int = 0, totalWindows: Int? = nil, elapsed: Double = 0, errorCode: String? = nil) {
        self.status = status; self.stage = stage; self.pipelineVersion = pipelineVersion; self.provider = provider; self.checkpointIdentity = checkpointIdentity; self.completedWindows = completedWindows; self.totalWindows = totalWindows; self.elapsed = elapsed; self.errorCode = errorCode
    }
}
public struct MapReference: Codable, Equatable, Sendable {
    public let generation: UUID
    public let file: SourceFile
    public let provenance: AlignmentProvenance
}
public struct LibraryRecord: Codable, Equatable, Sendable, Identifiable {
    public let schema: Int
    public let id: UUID
    public var revision: UInt64
    public var title: String
    public var author: String?
    public let audioFormat: AudioFormat
    public let duration: Double
    public let book: SourceFile
    public let audio: SourceFile
    public let createdAt: Date
    public var updatedAt: Date
    public var session: SessionSnapshot
    public var job: JobSnapshot
    public var map: MapReference?
}
public struct ImportStaging: Sendable {
    public let id: UUID
    public let bookURL: URL
    public let audioURL: URL
}
public struct LibraryIssue: Equatable, Sendable {
    public let id: UUID?
    public let code: LibraryError
}
public struct LibraryListing: Sendable {
    public let books: [LibraryRecord]
    public let issues: [LibraryIssue]
}
