import Foundation
#if os(macOS)
import Darwin
#endif
import Testing
import BookSyncAlignment
import BookSyncCore
import BookSyncPublication
@testable import BookSyncStorage
@testable import BookSyncPreparation

private actor FailingOnceProvider: TimedTranscriptionProvider {
    nonisolated let signature = "fixture-v1"
    var calls: [Int] = []
    func transcribe(source: URL, window: TranscriptionWindow, scratchRoot: URL, progress: @escaping @Sendable (TranscriptionStage) async -> Void) async throws -> WindowTranscript {
        calls.append(window.index)
        if window.index == 1 && calls.filter({ $0 == 1 }).count == 1 { throw TranscriptError.invalidData }
        return WindowTranscript(window: window, inputRange: window.decoded, segments: [], analysisSeconds: Double(calls.count))
    }
}

private actor BlockingProvider: TimedTranscriptionProvider {
    nonisolated let signature = "blocked-v1"
    private let entered: AsyncStream<Void>.Continuation
    private let cancelled: AsyncStream<Void>.Continuation?
    private var release: CheckedContinuation<Void, Never>?
    init(entered: AsyncStream<Void>.Continuation, cancelled: AsyncStream<Void>.Continuation? = nil) {
        self.entered = entered
        self.cancelled = cancelled
    }
    func unblock() { release?.resume(); release = nil }
    func transcribe(source: URL, window: TranscriptionWindow, scratchRoot: URL, progress: @escaping @Sendable (TranscriptionStage) async -> Void) async throws -> WindowTranscript {
        if window.index == 1 {
            entered.yield(()); entered.finish()
            let cancelled = self.cancelled
            await withTaskCancellationHandler {
                await withCheckedContinuation { release = $0 }
            } onCancel: {
                cancelled?.yield(())
                cancelled?.finish()
            }
            await progress(.checkpoint)
        }
        return WindowTranscript(window: window, inputRange: window.decoded, segments: [])
    }
}

private final class SpaceSwitch: @unchecked Sendable {
    private let lock = NSLock(); private var low = false
    func exhaust() { lock.lock(); low = true; lock.unlock() }
    func check() throws { lock.lock(); defer { lock.unlock() }; if low { throw PreparationError.lowSpace } }
}
private struct SpaceProvider: TimedTranscriptionProvider {
    let signature = "space-v1"
    let space: SpaceSwitch
    func transcribe(source: URL, window: TranscriptionWindow, scratchRoot: URL, progress: @escaping @Sendable (TranscriptionStage) async -> Void) async throws -> WindowTranscript {
        space.exhaust(); await progress(.analyzing)
        try Task.checkCancellation()
        return WindowTranscript(window: window, inputRange: window.decoded, segments: [])
    }
}

private struct EmptyProvider: TimedTranscriptionProvider {
    let signature = "empty-v1"
    func transcribe(source: URL, window: TranscriptionWindow, scratchRoot: URL, progress: @escaping @Sendable (TranscriptionStage) async -> Void) async throws -> WindowTranscript {
        WindowTranscript(window: window, inputRange: window.decoded, segments: [])
    }
}

private final class StageFault: @unchecked Sendable {
    private let lock = NSLock(); private var fired = false; let stage: String
    init(_ stage: String) { self.stage = stage }
    func check(_ stage: String) throws {
        lock.lock(); defer { lock.unlock() }
        if stage == self.stage && !fired { fired = true; throw PreparationError.invalidArtifact }
    }
}

private actor StartupGate {
    private let entered: AsyncStream<Void>.Continuation
    private var continuation: CheckedContinuation<Void, Never>?
    init(_ entered: AsyncStream<Void>.Continuation) { self.entered = entered }
    func wait() async { entered.yield(()); entered.finish(); await withCheckedContinuation { continuation = $0 } }
    func release() { continuation?.resume(); continuation = nil }
}
private actor Flag {
    private(set) var value = false
    func set() { value = true }
}

private actor TimedResumeProvider: TimedTranscriptionProvider {
    nonisolated let signature = "timed-resume-v1"
    private(set) var calls: [Int] = []
    let text = "amber birds cross quiet fields beneath pale morning skies while sleepy farmers open wooden gates"
    func transcribe(source: URL, window: TranscriptionWindow, scratchRoot: URL, progress: @escaping @Sendable (TranscriptionStage) async -> Void) async throws -> WindowTranscript {
        calls.append(window.index)
        if window.index == 1 && calls.filter({ $0 == 1 }).count == 1 { throw TranscriptError.invalidData }
        guard window.index == 0 else { return WindowTranscript(window: window, inputRange: window.decoded, segments: []) }
        let units = try text.split(separator: " ").enumerated().map { i, word in
            TranscriptUnit(text: String(word), range: try AudioTimeRange(start: 100 + Double(i), end: 100.5 + Double(i)))
        }
        let segment = try TranscriptSegment(text: text, range: AudioTimeRange(start: 100, end: 115), runs: units)
        return WindowTranscript(window: window, inputRange: window.decoded, segments: [segment])
    }
}

@Suite struct PreparationCoordinatorTests {
    @Test func resumeReusesCompletedWindowsAndPreservesSession() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root)
        let staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 600, session: SessionSnapshot(mode: "listening", audioTime: 7), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let provider = FailingOnceProvider()
        let extract: @Sendable (URL, String) async throws -> MatchingSourceProjection = { _, hash in
            let sentences = try HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash)
            return try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: sentences)
        }
        let coordinator = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: extract)
        try await coordinator.start(record.id); await coordinator.wait()
        #expect(try await repository.load(record.id).job.status == "failed")
        let dir = try await repository.processingDirectory(record.id)
        let first = try Data(contentsOf: dir.appendingPathComponent("transcripts/window-0.json"))
        let reopened = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: extract)
        try await reopened.start(record.id); await reopened.wait()
        let final = try await repository.load(record.id)
        #expect(final.job.status == "needsAttention")
        #expect(final.session.audioTime == 7)
        #expect(try Data(contentsOf: dir.appendingPathComponent("transcripts/window-0.json")) == first)
        #expect(await provider.calls == [0, 1, 1])
    }
    @Test func cancelFailedJobRemovesPartialWorkButKeepsSourcesAndSession() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 600, session: SessionSnapshot(mode: "listening", audioTime: 7), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let provider = FailingOnceProvider()
        let extract: @Sendable (URL, String) async throws -> MatchingSourceProjection = { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        }
        let worker = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: extract)
        try await worker.start(record.id); await worker.wait()
        let directory = try await repository.processingDirectory(record.id)
        try await worker.cancel(record.id)
        let result = try await repository.load(record.id)
        #expect(result.job.status == "cancelled")
        #expect(result.session.audioTime == 7)
        #expect(!FileManager.default.fileExists(atPath: directory.path))
        try await repository.verifySources(record.id)
    }
    @Test func pauseJoinsWorkerAndRetainsCompletedCheckpoint() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 600, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        let provider = BlockingProvider(entered: continuation)
        let extract: @Sendable (URL, String) async throws -> MatchingSourceProjection = { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        }
        let worker = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: extract)
        let competitor = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: extract)
        try await worker.start(record.id)
        for await _ in stream { break }
        let pause = Task { try await worker.pause() }
        await #expect(throws: PreparationError.busy) { try await competitor.start(record.id) }
        await provider.unblock()
        try await pause.value
        let result = try await repository.load(record.id)
        #expect(result.job.status == "paused")
        #expect(result.job.completedWindows == 1)
        #expect(result.map == nil)
        let dir = try await repository.processingDirectory(record.id)
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("transcripts/window-0.json").path))
        #expect(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("transcripts/window-1.json").path))
    }
    @Test func lowSpaceDuringWindowPausesWithoutPublishing() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 20, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let space = SpaceSwitch()
        let extract: @Sendable (URL, String) async throws -> MatchingSourceProjection = { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        }
        let worker = PreparationCoordinator(repository: repository, provider: SpaceProvider(space: space), prepareAssets: {}, extract: extract, checkResources: { try space.check() })
        try await worker.start(record.id); await worker.wait()
        let result = try await repository.load(record.id)
        #expect(result.job.status == "paused")
        #expect(result.job.errorCode == "lowSpace")
        #expect(result.map == nil)
        let directory = try await repository.processingDirectory(record.id)
        #expect(!FileManager.default.fileExists(atPath: directory.appendingPathComponent("transcripts/window-0.json").path))
    }
    @Test func publicationFailureResumesFromValidatedAlignmentArtifact() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 20, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let extract: @Sendable (URL, String) async throws -> MatchingSourceProjection = { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        }
        let worker = PreparationCoordinator(repository: repository, provider: EmptyProvider(), prepareAssets: {}, extract: extract)
        await repository.injectMapPointerFailure()
        try await worker.start(record.id); await worker.wait()
        #expect(try await repository.load(record.id).job.status == "failed")
        let directory = try await repository.processingDirectory(record.id)
        let file = directory.appendingPathComponent("alignment.json")
        let artifact = try Data(contentsOf: file)
        try await worker.start(record.id); await worker.wait()
        #expect(try await repository.load(record.id).job.status == "needsAttention")
        #expect(try Data(contentsOf: file) == artifact)
    }
    @Test func missingWindowInvalidatesPreviouslyComputedAlignment() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 20, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let provider = FailingOnceProvider()
        let extract: @Sendable (URL, String) async throws -> MatchingSourceProjection = { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        }
        let worker = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: extract)
        await repository.injectMapPointerFailure()
        try await worker.start(record.id); await worker.wait()
        let directory = try await repository.processingDirectory(record.id), file = directory.appendingPathComponent("alignment.json")
        let old = try Data(contentsOf: file)
        try FileManager.default.removeItem(at: directory.appendingPathComponent("transcripts/window-0.json"))
        try await worker.start(record.id); await worker.wait()
        #expect(try await repository.load(record.id).job.status == "needsAttention")
        #expect(await provider.calls == [0, 0])
        #expect(try Data(contentsOf: file) != old)
    }
    @Test func reopenMarksActiveJobInterruptedWithoutStarting() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 20, session: SessionSnapshot(mode: "listening", audioTime: 5), job: JobSnapshot(status: "preparing", stage: "transcribing", checkpointIdentity: "old", completedWindows: 1, totalWindows: 2))
        let provider = FailingOnceProvider()
        let worker = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: { _, _ in throw PreparationError.invalidArtifact })
        try await worker.recoverInterrupted()
        let recovered = try await repository.load(record.id)
        #expect(recovered.job.status == "interrupted")
        #expect(recovered.job.completedWindows == 1)
        #expect(recovered.session.audioTime == 5)
        #expect(await provider.calls.isEmpty)
        await #expect(throws: PreparationError.incompatible) { try await worker.start(record.id) }
    }
    @Test func corruptSourceAndWindowAreQuarantinedAndRegenerated() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 600, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let provider = FailingOnceProvider()
        let extract: @Sendable (URL, String) async throws -> MatchingSourceProjection = { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        }
        let worker = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: extract)
        try await worker.start(record.id); await worker.wait()
        let dir = try await repository.processingDirectory(record.id)
        try Data("bad".utf8).write(to: dir.appendingPathComponent("source.json"))
        try Data("bad".utf8).write(to: dir.appendingPathComponent("transcripts/window-0.json"))
        try await worker.start(record.id); await worker.wait()
        #expect(try await repository.load(record.id).job.status == "needsAttention")
        #expect(await provider.calls == [0, 1, 0, 1])
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent("quarantine").path).count == 1)
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.appendingPathComponent("transcripts/quarantine").path).count == 1)
    }
    @Test(arguments: [true, false]) func extractionAndAssetFailuresAreRecoverable(extractionFails: Bool) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 20, session: SessionSnapshot(mode: "listening", audioTime: 4), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let extract: @Sendable (URL, String) async throws -> MatchingSourceProjection = { _, hash in
            if extractionFails { throw PreparationError.invalidArtifact }
            return try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        }
        let worker = PreparationCoordinator(repository: repository, provider: EmptyProvider(), prepareAssets: { if !extractionFails { throw PreparationError.assetsMissing } }, extract: extract)
        try await worker.start(record.id); await worker.wait()
        let result = try await repository.load(record.id)
        #expect(result.job.status == (extractionFails ? "failed" : "paused"))
        #expect(result.job.stage == (extractionFails ? "extractingBookText" : "preparingAudio"))
        #expect(result.job.errorCode == (extractionFails ? "preparationFailed" : "assetsMissing"))
        #expect(result.session.audioTime == 4)
        #expect(result.map == nil)
    }
    #if os(macOS)
    @Test(.timeLimit(.minutes(1)), arguments: [false, true])
    #else
    @Test(.timeLimit(.minutes(1)), arguments: [false])
    #endif
    func deletingAnActivePairWaitsForWorkerAndRejectsDirectDeletion(cleanupBlocked: Bool) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 600, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        let (cancelled, cancellation) = AsyncStream<Void>.makeStream()
        let provider = BlockingProvider(entered: continuation, cancelled: cancellation)
        let extract: @Sendable (URL, String) async throws -> MatchingSourceProjection = { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        }
        let worker = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: extract)
        let processing = try await repository.processingDirectory(record.id)
        let live = processing.deletingLastPathComponent()
        let staged = root.appendingPathComponent("Deleted/\(record.id.uuidString)", isDirectory: true)
        #if os(macOS)
        let protectedFile = processing.appendingPathComponent("protected")
        let stagedFile = staged.appendingPathComponent("Processing/protected")
        defer {
            _ = chflags(protectedFile.path, 0)
            _ = chflags(stagedFile.path, 0)
        }
        if cleanupBlocked {
            try Data("held file".utf8).write(to: protectedFile)
            try #require(chflags(protectedFile.path, UInt32(UF_IMMUTABLE)) == 0)
        }
        #endif
        try await worker.start(record.id)
        for await _ in stream { break }
        await #expect(throws: LibraryError.staleRevision) { try await repository.delete(record.id) }
        let deletion = Task { try await worker.delete(record.id) }
        for await _ in cancelled { break }
        #expect(try await repository.load(record.id).job.stage == "transcribing")
        #expect(FileManager.default.fileExists(atPath: live.path))
        await provider.unblock()
        if cleanupBlocked {
            await #expect(throws: LibraryError.deletionCleanupPending) { try await deletion.value }
        } else {
            try await deletion.value
        }
        #expect(try await repository.list().books.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: live.path))
        #expect(FileManager.default.fileExists(atPath: staged.path) == cleanupBlocked)

        // Even when cleanup remains pending, this worker and repository can prepare a different pair.
        let next = try await repository.beginImport()
        try Data("book".utf8).write(to: next.bookURL); try Data("audio".utf8).write(to: next.audioURL)
        let sibling = try await repository.commitImport(next.id, title: "Next", author: nil, format: .mp3, duration: 20, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        try await worker.start(sibling.id)
        await worker.wait()
        #expect(try await repository.load(sibling.id).job.status == "needsAttention")
    }
    @Test func deletingIdlePairDoesNotInterruptAnotherPairsTranscription() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root)
        func importedPair(_ title: String) async throws -> LibraryRecord {
            let staging = try await repository.beginImport()
            try Data("book".utf8).write(to: staging.bookURL)
            try Data("audio".utf8).write(to: staging.audioURL)
            return try await repository.commitImport(staging.id, title: title, author: nil, format: .mp3, duration: 600,
                session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        }
        let active = try await importedPair("Preparing"), idle = try await importedPair("Idle")
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        let provider = BlockingProvider(entered: continuation)
        let worker = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        })
        try await worker.start(active.id)
        for await _ in stream { break }
        let processing = try await repository.processingDirectory(active.id)
        let scratch = processing.appendingPathComponent("scratch/window-1.wav")
        let scratchBytes = Data("in use".utf8)
        try scratchBytes.write(to: scratch)

        await #expect(throws: Never.self) { try await worker.delete(idle.id) }
        #expect(try await repository.list().books.map(\.id) == [active.id])
        #expect(try await repository.load(active.id).job.stage == "transcribing")
        #expect(try await repository.reconcile().isEmpty)
        #expect(try Data(contentsOf: scratch) == scratchBytes)
        await provider.unblock()
        await worker.wait()
        #expect(try await repository.load(active.id).job.status == "needsAttention")
    }

    @Test(arguments: ["aligning", "validating"]) func stageFailureReopensWithPreservedWindows(stage: String) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 20, session: SessionSnapshot(mode: "listening", audioTime: 4), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let fault = StageFault(stage)
        let extract: @Sendable (URL, String) async throws -> MatchingSourceProjection = { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        }
        let first = PreparationCoordinator(repository: repository, provider: EmptyProvider(), prepareAssets: {}, extract: extract, stageBoundary: { try fault.check($0) })
        try await first.start(record.id); await first.wait()
        let failed = try await repository.load(record.id)
        #expect(failed.job.status == "failed")
        #expect(failed.job.stage == stage)
        #expect(failed.map == nil)
        let directory = try await repository.processingDirectory(record.id)
        let checkpoint = directory.appendingPathComponent("transcripts/window-0.json")
        let bytes = try Data(contentsOf: checkpoint)
        let reopened = PreparationCoordinator(repository: repository, provider: EmptyProvider(), prepareAssets: {}, extract: extract, stageBoundary: { try fault.check($0) })
        try await reopened.start(record.id); await reopened.wait()
        let result = try await repository.load(record.id)
        #expect(result.job.status == "needsAttention")
        #expect(result.session.audioTime == 4)
        #expect(try Data(contentsOf: checkpoint) == bytes)
    }
    @Test func clearingCompletedCheckpointsPreservesPublishedMapAndSession() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 20, session: SessionSnapshot(mode: "listening", audioTime: 4), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let extract: @Sendable (URL, String) async throws -> MatchingSourceProjection = { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        }
        let worker = PreparationCoordinator(repository: repository, provider: EmptyProvider(), prepareAssets: {}, extract: extract)
        try await worker.start(record.id); await worker.wait()
        let before = try await repository.load(record.id)
        #expect(before.map != nil)
        try await worker.cancel(record.id)
        let after = try await repository.load(record.id)
        #expect(after.map == before.map)
        #expect(after.job.status == before.job.status)
        #expect(after.job.checkpointIdentity == nil)
        #expect(after.session.audioTime == 4)
    }
    @Test func backgroundDuringStartupJoinsAndNeverStartsWork() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 20, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let (entered, signal) = AsyncStream<Void>.makeStream(), extracted = Flag(), stopped = Flag()
        let gate = StartupGate(signal), provider = FailingOnceProvider()
        let worker = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: { _, _ in await extracted.set(); throw PreparationError.invalidArtifact }, startupBoundary: { await gate.wait() })
        let starting = Task { try? await worker.start(record.id) }
        for await _ in entered { break }
        let pause = Task { try? await worker.pause(reason: "background"); await stopped.set() }
        try await Task.sleep(for: .milliseconds(50))
        #expect(await stopped.value == false)
        await gate.release(); await starting.value; await pause.value
        #expect(await extracted.value == false)
        #expect(await provider.calls.isEmpty)
        #expect(try await repository.load(record.id).job.status != "preparing")
        let claim = UUID(); try await repository.claimPreparation(claim, for: record.id); await repository.releasePreparation(claim)
    }
    @Test(arguments: ["pause", "cancel", "delete"]) func escalationWhilePauseJoins(action: String) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 600, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let (entered, signal) = AsyncStream<Void>.makeStream(), finished = Flag()
        let provider = BlockingProvider(entered: signal)
        let worker = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        })
        try await worker.start(record.id); for await _ in entered { break }
        let pause = Task { try await worker.pause() }
        try await Task.sleep(for: .milliseconds(50))
        let escalation = Task {
            switch action {
            case "delete": try await worker.delete(record.id)
            case "cancel": try await worker.cancel(record.id)
            default: try await worker.pause()
            }
            await finished.set()
        }
        try await Task.sleep(for: .milliseconds(50))
        #expect(await finished.value == false)
        await provider.unblock(); try await pause.value; try await escalation.value
        if action == "delete" { #expect(try await repository.list().books.isEmpty) }
        else if action == "pause" { #expect(try await repository.load(record.id).job.status == "paused") }
        else {
            #expect(try await repository.load(record.id).job.status == "cancelled")
            #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("Books/\(record.id.uuidString)/Processing").path))
        }
    }
    @Test func timedResumePublishesOriginalSpansWithoutDuplicates() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 600, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let text = "amber birds cross quiet fields beneath pale morning skies while sleepy farmers open wooden gates"
        let extract: @Sendable (URL, String) async throws -> MatchingSourceProjection = { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>\(text).</p>", href: "one.xhtml", fingerprint: hash))
        }
        let provider = TimedResumeProvider(), first = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: extract)
        try await first.start(record.id); await first.wait()
        #expect(try await repository.load(record.id).job.status == "failed")
        let directory = try await repository.processingDirectory(record.id), file = directory.appendingPathComponent("transcripts/window-0.json")
        let saved = try Data(contentsOf: file)
        let reopened = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: extract)
        try await reopened.start(record.id); await reopened.wait()
        let result = try await repository.load(record.id)
        #expect(result.job.status == "readyWithGaps")
        let source = try await extract(directory, record.book.sha256)
        let index = try BookAnchorIndex(sentences: source.sentences.map { AlignmentSentence(id: $0.id, chapter: $0.href, words: $0.words) })
        let map = try await repository.loadMap(id: record.id, expected: #require(result.map).provenance, index: index)
        let timed = map.spans.filter { $0.kind == .timedUnit }
        #expect(timed.count == 15)
        #expect(timed.map(\.range.start) == (0..<15).map { 100 + Double($0) })
        #expect(timed.map(\.range.end) == (0..<15).map { 100.5 + Double($0) })
        #expect(Set(timed.map(\.range.start)).count == 15)
        #expect(try Data(contentsOf: file) == saved)
        #expect(await provider.calls == [0, 1, 1])
    }
    @Test func elapsedAdvancesWhileProviderIsBlockedWithoutWrites() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 600, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let (entered, signal) = AsyncStream<Void>.makeStream(), provider = BlockingProvider(entered: signal)
        let worker = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        })
        try await worker.start(record.id); for await _ in entered { break }
        let before = try #require(await worker.elapsed(for: record.id)), revision = try await repository.load(record.id).revision
        try await Task.sleep(for: .milliseconds(150))
        let after = try #require(await worker.elapsed(for: record.id))
        #expect(after >= before + 0.1)
        #expect(try await repository.load(record.id).revision == revision)
        let stop = Task { try await worker.pause() }; await provider.unblock(); try await stop.value
    }
    @Test func stopAfterWorkerInstallationMakesPendingStartThrow() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 600, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let (entered, signal) = AsyncStream<Void>.makeStream(), gate = StartupGate(signal)
        let (providerEntered, providerSignal) = AsyncStream<Void>.makeStream(), provider = BlockingProvider(entered: providerSignal)
        let worker = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        }, startupInstalledBoundary: { await gate.wait() })
        let starting = Task { () -> Bool in
            do { try await worker.start(record.id); return false }
            catch is CancellationError { return true }
            catch { return false }
        }
        for await _ in entered { break }
        for await _ in providerEntered { break }
        let pause = Task { try await worker.pause(reason: "background") }
        try await Task.sleep(for: .milliseconds(50))
        await gate.release(); await provider.unblock()
        #expect(await starting.value)
        try await pause.value
        #expect(try await repository.load(record.id).job.status != "preparing")
    }
    @Test(arguments: [false, true]) func freshPreparationResetsElapsedButResumeRetainsIt(resume: Bool) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 600, session: SessionSnapshot(mode: "listening", audioTime: 4), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        let index = try BookAnchorIndex(sentences: [AlignmentSentence(id: "s", chapter: "one.xhtml", words: ["amber"])])
        let provenance = try AlignmentProvenance(bookSHA256: record.book.sha256, audioSHA256: record.audio.sha256, sourceIndexSignature: "fixture", transcriptionSignature: "fixture", transcriptIdentity: String(repeating: "a", count: 64), audioDuration: 600)
        let map = try AlignmentMap(provenance: provenance, index: index, sentences: [], spans: [])
        let published = try await repository.publishMap(map.encoded(), id: record.id, expectedRevision: record.revision, expected: provenance, index: index)
        let provider = EmptyProvider()
        let identity = try PreparationIdentity(bookSHA256: record.book.sha256, audioSHA256: record.audio.sha256, duration: record.duration, provider: provider.signature, sourceVersion: SourceIndexSnapshot.currentSignature, pipelineVersion: AlignmentPipeline.version)
        let seed = JobSnapshot(status: resume ? "paused" : "readyWithGaps", stage: "validating", pipelineVersion: AlignmentPipeline.version, provider: provider.signature, checkpointIdentity: resume ? identity.digest : "previous", completedWindows: 1, totalWindows: 2, elapsed: 35)
        _ = try await repository.updateJob(record.id, job: seed)
        if resume {
            let directory = try await repository.processingDirectory(record.id)
            let store = try TranscriptCheckpointStore(root: directory.appendingPathComponent("transcripts"), identity: identity.digest)
            let window = try #require(TranscriptionWindows.plan(duration: record.duration).first)
            try await store.write(WindowTranscript(window: window, inputRange: window.decoded, segments: []))
        }
        let (startupEntered, startupSignal) = AsyncStream<Void>.makeStream(), startup = StartupGate(startupSignal)
        let (extractionEntered, extractionSignal) = AsyncStream<Void>.makeStream(), extraction = StartupGate(extractionSignal)
        let worker = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: { _, _ in await extraction.wait(); throw CancellationError() }, startupInstalledBoundary: { await startup.wait() })
        if !resume { try await worker.cancel(record.id) }
        let starting = Task { try await worker.start(record.id) }
        for await _ in startupEntered { break }
        for await _ in extractionEntered { break }
        let started = try await repository.load(record.id)
        #expect(started.job.elapsed == (resume ? 35 : 0))
        #expect(started.map == published.map)
        #expect(started.session.audioTime == 4)
        try await repository.verifySources(record.id)
        let stopping = Task { try await worker.pause() }
        await extraction.release(); await startup.release()
        _ = try? await starting.value; try await stopping.value
    }
}
