import BookSyncStorage
import Foundation

// Each queued snapshot follows the prior event. A failed or stale write stops the
// queue; an older event is never rebased onto another session's newer progress.
@MainActor
final class IndependentSessionWriter {
    private let id: UUID
    private let repository: LibraryRepository
    private(set) var session: SessionSnapshot
    private var tail: Task<Bool, Never>?
    private var accepting = true
    var onFailure: (() -> Void)?
    var beforeNextWrite: (() async -> Void)?

    init(id: UUID, repository: LibraryRepository, session: SessionSnapshot) {
        self.id = id; self.repository = repository; self.session = session
    }
    func enqueue(_ change: (inout SessionSnapshot) -> Void) {
        guard accepting else { return }
        guard session.eventRevision < UInt64.max else {
            onFailure?()
            tail = Task { [previous = tail] in _ = await previous?.value; return false }
            return
        }
        let expected = session.eventRevision
        change(&session); session.eventRevision += 1
        let snapshot = session, previous = tail, repository = repository, id = id
        let barrier = beforeNextWrite
        beforeNextWrite = nil
        tail = Task { [weak self] in
            if let previous, !(await previous.value) { return false }
            await barrier?()
            do {
                _ = try await repository.updateSession(id, session: snapshot, expectedEventRevision: expected)
                return true
            } catch {
                self?.onFailure?()
                return false
            }
        }
    }
    func opened(_ mode: IndependentUseMode) {
        enqueue {
            $0.synchronization = nil
            $0.canonicalSentence = nil
            $0.lastTrustedSentence = nil
            $0.resumeTime = nil
            $0.mode = mode == .reading ? "reading" : "listening"
            $0.lastUsedAt = Date()
        }
    }
    func readingPosition(_ data: Data, chapter: String?, progression: Double?, sourceAnchor: String? = nil) {
        enqueue { $0.readerLocator = data; $0.readerChapter = chapter; $0.readerProgression = progression; $0.sourceAnchor = sourceAnchor }
    }
    func audioPosition(_ time: Double) {
        guard time.isFinite, time >= 0 else { return }
        enqueue { $0.audioTime = time }
    }
    func flush() async -> Bool { await tail?.value ?? true }
    @discardableResult func close() async -> Bool {
        accepting = false
        return await tail?.value ?? true
    }
}
