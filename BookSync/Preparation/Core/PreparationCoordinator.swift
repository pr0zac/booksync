import Foundation
import BookSyncAlignment
import BookSyncCore
import BookSyncPublication
import BookSyncStorage

public enum PreparationError: Error, Sendable { case busy, incompatible, thermal, lowSpace, assetsMissing, invalidArtifact }

/// One coordinator owns one foreground run. Durable output lives under the pair.
public actor PreparationCoordinator {
    private struct ArtifactEnvelope: Codable {
        let identity: String
        let digest: String
        let payload: Data
    }
    private let repository: LibraryRepository
    private let provider: any TimedTranscriptionProvider
    private let prepareAssets: @Sendable () async throws -> Void
    private let extract: @Sendable (URL, String) async throws -> MatchingSourceProjection
    private let checkResources: @Sendable () throws -> Void
    private let stageBoundary: @Sendable (String) throws -> Void
    private let startupBoundary: @Sendable () async -> Void
    private let startupInstalledBoundary: @Sendable () async -> Void
    private enum StopAction: Int { case pause, cancel, delete }
    private var startup: Task<Void, Error>?
    private var startupGeneration: UUID?
    private var stopping: Task<Void, Error>?
    private var stopAction: StopAction = .pause
    private var stopReason = "paused"
    private var stoppedStarts: Set<UUID> = []
    private var task: Task<Void, Never>?
    private var token: UUID?
    private var currentJob: JobSnapshot?
    private var activeID: UUID?
    private var started: Date?
    private var resourceFailure: PreparationError?

    public init(repository: LibraryRepository, provider: any TimedTranscriptionProvider,
                prepareAssets: @escaping @Sendable () async throws -> Void,
                extract: @escaping @Sendable (URL, String) async throws -> MatchingSourceProjection,
                checkResources: @escaping @Sendable () throws -> Void = {},
                stageBoundary: @escaping @Sendable (String) throws -> Void = { _ in },
                startupBoundary: @escaping @Sendable () async -> Void = {},
                startupInstalledBoundary: @escaping @Sendable () async -> Void = {}) {
        self.repository = repository; self.provider = provider; self.prepareAssets = prepareAssets
        self.extract = extract; self.checkResources = checkResources; self.stageBoundary = stageBoundary; self.startupBoundary = startupBoundary; self.startupInstalledBoundary = startupInstalledBoundary
    }
    public func start(_ id: UUID) async throws {
        guard token == nil, startup == nil, task == nil, stopping == nil else { throw PreparationError.busy }
        let generation = UUID()
        // Publish pending ownership before the first suspension so foreground
        // loss and cancellation can join startup as well as the worker.
        token = generation; activeID = id; started = nil; resourceFailure = nil
        let pending = Task { try await self.begin(id, generation: generation) }
        startup = pending; startupGeneration = generation
        do {
            try await pending.value
            if startupGeneration == generation { startup = nil; startupGeneration = nil }
            if stoppedStarts.remove(generation) != nil { throw CancellationError() }
        } catch {
            stoppedStarts.remove(generation)
            if startupGeneration == generation { startup = nil; startupGeneration = nil }
            if token == generation, stopping == nil {
                token = nil; activeID = nil
                await repository.releasePreparation(generation)
            }
            throw error
        }
    }
    private func begin(_ id: UUID, generation: UUID) async throws {
        do { try await repository.claimPreparation(generation, for: id) } catch { throw PreparationError.busy }
        try checkStartup(generation)
        await startupBoundary()
        try checkStartup(generation)
        let record = try await repository.load(id)
        try checkStartup(generation)
        let windows = try TranscriptionWindows.plan(duration: record.duration)
        let identity = try PreparationIdentity(bookSHA256: record.book.sha256, audioSHA256: record.audio.sha256, duration: record.duration, provider: provider.signature, sourceVersion: SourceIndexSnapshot.currentSignature, pipelineVersion: AlignmentPipeline.version)
        if let old = record.job.checkpointIdentity, old != identity.digest, !["notPrepared", "cancelled"].contains(record.job.status) { throw PreparationError.incompatible }
        var job = record.job
        if job.checkpointIdentity == nil || ["notPrepared", "cancelled"].contains(job.status) { job.elapsed = 0 }
        job.status = "preparing"; job.stage = "extractingBookText"; job.provider = provider.signature
        job.pipelineVersion = AlignmentPipeline.version; job.checkpointIdentity = identity.digest
        job.completedWindows = 0; job.totalWindows = windows.count; job.errorCode = nil
        _ = try await repository.updateJob(id, job: job, expectedJob: record.job)
        try checkStartup(generation)
        currentJob = job; started = Date()
        task = Task { await self.execute(id: id, generation: generation, identity: identity, windows: windows) }
        await startupInstalledBoundary()
    }
    private func checkStartup(_ generation: UUID) throws {
        try Task.checkCancellation()
        guard token == generation else { throw CancellationError() }
    }
    public func wait() async { _ = try? await startup?.value; await task?.value }
    public func elapsed(for id: UUID) -> Double? {
        guard activeID == id, token != nil, let job = currentJob, let started else { return nil }
        return job.elapsed + max(0, Date().timeIntervalSince(started))
    }
    public func pause(reason: String = "paused") async throws { try await stop(cancel: false, reason: reason) }
    public func cancel() async throws { try await stop(cancel: true, reason: "cancelled") }
    public func delete(_ id: UUID) async throws {
        if activeID == id { try await stop(cancel: true, reason: "cancelled", delete: true); return }
        guard task == nil else { throw PreparationError.busy }
        let owner = UUID()
        do { try await repository.claimPreparation(owner, for: id) } catch { throw PreparationError.busy }
        do { try await repository.delete(id, preparationOwner: owner); await repository.releasePreparation(owner) }
        catch { await repository.releasePreparation(owner); throw error }
    }
    public func cancel(_ id: UUID) async throws {
        if activeID == id { try await cancel(); return }
        guard task == nil else { throw PreparationError.busy }
        let owner = UUID()
        do { try await repository.claimPreparation(owner, for: id) } catch { throw PreparationError.busy }
        do {
            let record = try await repository.load(id)
            guard ["paused", "interrupted", "failed", "cancelled", "ready", "readyWithGaps", "needsAttention"].contains(record.job.status) else { throw PreparationError.incompatible }
            let directory = try await repository.processingDirectory(id)
            try FileManager.default.removeItem(at: directory)
            var job = record.job
            if record.map == nil || !["ready", "readyWithGaps", "needsAttention"].contains(record.job.status) { job.status = "cancelled" }
            job.errorCode = nil; job.checkpointIdentity = nil
            job.completedWindows = 0; job.totalWindows = nil
            _ = try await repository.updateJob(id, job: job, expectedJob: record.job)
            await repository.releasePreparation(owner)
        } catch { await repository.releasePreparation(owner); throw error }
    }
    private func stop(cancel: Bool, reason: String, delete: Bool = false) async throws {
        let requested: StopAction = delete ? .delete : (cancel ? .cancel : .pause)
        if let stopping {
            if requested.rawValue > stopAction.rawValue { stopAction = requested }
            try await stopping.value
            return
        }
        guard let generation = token, let id = activeID else { return }
        stopAction = requested; stopReason = reason
        if startup != nil { stoppedStarts.insert(generation) }
        token = nil; startup?.cancel(); task?.cancel()
        let join = Task { try await self.finishStop(id: id, generation: generation) }
        stopping = join
        try await join.value
    }
    private func finishStop(id: UUID, generation: UUID) async throws {
        _ = try? await startup?.value
        await task?.value
        var owns = true
        do {
            while true {
                let action = stopAction
                let record = try await repository.load(id)
                if action == .delete {
                    try await repository.delete(id, preparationOwner: generation)
                } else if action == .cancel {
                    let directory = try await repository.processingDirectory(id)
                    try FileManager.default.removeItem(at: directory)
                    var job = record.job
                    if record.map == nil || !["ready", "readyWithGaps", "needsAttention"].contains(job.status) { job.status = "cancelled" }
                    job.errorCode = nil; job.checkpointIdentity = nil; job.completedWindows = 0; job.totalWindows = nil
                    updateElapsed(&job)
                    _ = try await repository.updateJob(id, job: job, expectedJob: record.job)
                    currentJob = job
                } else if !["ready", "readyWithGaps", "needsAttention"].contains(record.job.status) {
                    var job = record.job; job.status = "paused"; job.errorCode = stopReason
                    updateElapsed(&job)
                    _ = try await repository.updateJob(id, job: job, expectedJob: record.job)
                    currentJob = job
                }
                if stopAction.rawValue > action.rawValue { continue }
                await repository.releasePreparation(generation); owns = false
                if stopAction.rawValue > action.rawValue {
                    try await repository.claimPreparation(generation, for: id); owns = true
                    continue
                }
                activeID = nil; task = nil
                if startupGeneration == generation { startup = nil; startupGeneration = nil }
                stopping = nil
                return
            }
        } catch {
            if owns { await repository.releasePreparation(generation) }
            activeID = nil; task = nil
            if startupGeneration == generation { startup = nil; startupGeneration = nil }
            stopping = nil
            throw error
        }
    }
    /// Persisted active jobs are exposed as interrupted, never restarted automatically.
    public func recoverInterrupted() async throws {
        for record in try await repository.list().books where ["queued", "preparing"].contains(record.job.status) {
            var job = record.job; job.status = "interrupted"; job.errorCode = "interrupted"
            _ = try await repository.updateJob(record.id, job: job, expectedJob: record.job)
        }
    }
    private func updateElapsed(_ job: inout JobSnapshot) {
        if let started { job.elapsed += max(0, Date().timeIntervalSince(started)); self.started = Date() }
    }
    private func setStage(_ stage: String, generation: UUID) async throws {
        guard token == generation, let id = activeID, var job = currentJob else { throw CancellationError() }
        try Task.checkCancellation(); try checkResources()
        job.stage = stage; updateElapsed(&job)
        _ = try await repository.updateJob(id, job: job, expectedJob: currentJob)
        guard token == generation else { throw CancellationError() }
        currentJob = job
        try stageBoundary(stage)
    }
    private func progress(_ index: Int, stage: TranscriptionStage, generation: UUID) async {
        guard token == generation else { return }
        do { try checkResources() }
        catch let error as PreparationError { resourceFailure = error; task?.cancel(); return }
        catch { task?.cancel(); return }
        guard stage == .checkpoint || stage == .reused, let id = activeID, var job = currentJob else { return }
        job.completedWindows = max(job.completedWindows, index + 1); updateElapsed(&job)
        do {
            _ = try await repository.updateJob(id, job: job, expectedJob: currentJob)
            if token == generation { currentJob = job }
        } catch { task?.cancel() }
    }
    private func quarantine(_ url: URL) throws {
        let dir = url.deletingLastPathComponent().appendingPathComponent("quarantine", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: url, to: dir.appendingPathComponent(UUID().uuidString + ".json"))
    }
    private func artifact(at url: URL, identity: String, quarantineMismatch: Bool = false) throws -> Data? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? Int.max
        guard size <= 90 * 1_048_576 else { try quarantine(url); return nil }
        let envelope: ArtifactEnvelope
        do { envelope = try JSONDecoder().decode(ArtifactEnvelope.self, from: Data(contentsOf: url)) }
        catch { try quarantine(url); return nil }
        if envelope.identity != identity {
            if quarantineMismatch { try quarantine(url); return nil }
            throw PreparationError.incompatible
        }
        guard envelope.payload.count <= 64 * 1_048_576, TranscriptCheckpointStore.digest(envelope.payload) == envelope.digest else {
            try quarantine(url); return nil
        }
        return envelope.payload
    }
    private func saveArtifact(_ payload: Data, at url: URL, identity: String) throws {
        guard payload.count <= 64 * 1_048_576 else { throw PreparationError.invalidArtifact }
        let data = try JSONEncoder().encode(ArtifactEnvelope(identity: identity, digest: TranscriptCheckpointStore.digest(payload), payload: payload))
        try Task.checkCancellation(); try data.write(to: url, options: .atomic)
    }
    private func source(at directory: URL, identity: PreparationIdentity, book: URL) async throws -> MatchingSourceProjection {
        let url = directory.appendingPathComponent("source.json")
        if let payload = try artifact(at: url, identity: identity.digest) {
            do {
                let value = try JSONDecoder().decode(MatchingSourceProjection.self, from: payload)
                guard value.bookSHA256 == identity.bookSHA256, value.sourceIndexSignature == identity.sourceVersion else { throw PreparationError.incompatible }
                return value
            } catch PreparationError.incompatible { throw PreparationError.incompatible }
            catch { try quarantine(url) }
        }
        let value = try await extract(book, identity.bookSHA256)
        guard value.bookSHA256 == identity.bookSHA256, value.sourceIndexSignature == identity.sourceVersion else { throw PreparationError.incompatible }
        try saveArtifact(JSONEncoder().encode(value), at: url, identity: identity.digest)
        return value
    }
    private func alignment(at directory: URL, identity: PreparationIdentity, index: BookAnchorIndex, provenance: AlignmentProvenance, store: TranscriptCheckpointStore) async throws -> AlignmentMap {
        let url = directory.appendingPathComponent("alignment.json")
        let windows = try TranscriptionWindows.plan(duration: identity.duration)
        var fingerprints = identity.digest + (try FileFingerprint.sha256(directory.appendingPathComponent("source.json")))
        for window in windows {
            guard try await store.read(window) != nil else { throw AlignmentError.incompleteTranscript }
            fingerprints += try FileFingerprint.sha256(directory.appendingPathComponent("transcripts/window-\(window.index).json"))
        }
        let alignmentIdentity = TranscriptCheckpointStore.digest(Data(fingerprints.utf8))
        if let payload = try artifact(at: url, identity: alignmentIdentity, quarantineMismatch: true) {
            do { return try AlignmentMap.decode(payload, expected: provenance, index: index) }
            catch { try quarantine(url) }
        }
        let result = try await AlignmentPipeline.run(index: index, provenance: provenance, store: store)
        try saveArtifact(result.map.encoded(), at: url, identity: alignmentIdentity)
        return result.map
    }
    private func execute(id: UUID, generation: UUID, identity: PreparationIdentity, windows: [TranscriptionWindow]) async {
        do {
            try await repository.verifySources(id); try checkResources(); try Task.checkCancellation()
            let urls = try await repository.sourceURLs(id), directory = try await repository.processingDirectory(id)
            let scratch = directory.appendingPathComponent("scratch", isDirectory: true)
            if FileManager.default.fileExists(atPath: scratch.path) { try FileManager.default.removeItem(at: scratch) }
            try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
            let value = try await source(at: directory, identity: identity, book: urls.book)
            try await setStage("preparingAudio", generation: generation)
            try await prepareAssets(); try Task.checkCancellation()
            let store = try TranscriptCheckpointStore(root: directory.appendingPathComponent("transcripts"), identity: identity.digest)
            for window in windows { _ = try await store.recoverCorrupt(window) }
            try await setStage("transcribing", generation: generation)
            _ = try await CheckpointedTranscription.run(source: urls.audio, windows: windows, store: store, provider: provider, scratchRoot: scratch) { index, stage in
                await self.progress(index, stage: stage, generation: generation)
            }
            try await setStage("aligning", generation: generation)
            let index = try BookAnchorIndex(sentences: value.sentences.map { AlignmentSentence(id: $0.id, chapter: $0.href, words: $0.words) })
            let provenance = try AlignmentProvenance(bookSHA256: identity.bookSHA256, audioSHA256: identity.audioSHA256, sourceIndexSignature: identity.sourceVersion, transcriptionSignature: identity.provider, transcriptIdentity: identity.digest, audioDuration: identity.duration)
            let map = try await alignment(at: directory, identity: identity, index: index, provenance: provenance, store: store)
            try await setStage("validating", generation: generation)
            guard token == generation, var terminal = currentJob else { throw CancellationError() }
            terminal.status = map.spans.isEmpty ? "needsAttention" : (map.gaps.isEmpty && map.unmatchedSentenceIDs.isEmpty ? "ready" : "readyWithGaps")
            terminal.completedWindows = windows.count; terminal.errorCode = nil; updateElapsed(&terminal)
            _ = try await repository.publishMap(try map.encoded(), id: id, expected: provenance, index: index, terminalJob: terminal, expectedJob: currentJob)
            currentJob = terminal
            try? FileManager.default.removeItem(at: scratch)
        } catch {
            if token == generation, var job = currentJob {
                let reason: any Error = resourceFailure ?? error
                switch reason {
                case PreparationError.assetsMissing: job.status = "paused"; job.errorCode = "assetsMissing"
                case PreparationError.thermal: job.status = "paused"; job.errorCode = "thermal"
                case PreparationError.lowSpace: job.status = "paused"; job.errorCode = "lowSpace"
                case PreparationError.incompatible: job.status = "failed"; job.errorCode = "incompatible"
                default: job.status = "failed"; job.errorCode = "preparationFailed"
                }
                updateElapsed(&job)
                let expected = currentJob, repository = repository, final = job
                let saved = await Task.detached { try? await repository.updateJob(id, job: final, expectedJob: expected) }.value
                if saved != nil { currentJob = final }
            }
        }
        if token == generation {
            token = nil; activeID = nil
            await repository.releasePreparation(generation); task = nil
        }
    }
}
