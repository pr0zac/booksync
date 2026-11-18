import Testing
import Foundation
#if os(macOS)
import Darwin
#endif
import BookSyncCore
import BookSyncAlignment
@testable import BookSyncStorage

@Suite struct LibraryRepositoryTests {
    func root() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString) }
    func pair(_ repository: LibraryRepository, copying originals: (book: URL, audio: URL)? = nil) async throws -> LibraryRecord {
        let stage = try await repository.beginImport()
        if let originals {
            try FileManager.default.copyItem(at: originals.book, to: stage.bookURL)
            try FileManager.default.copyItem(at: originals.audio, to: stage.audioURL)
        } else {
            try Data("book".utf8).write(to: stage.bookURL)
            try Data("audio".utf8).write(to: stage.audioURL)
        }
        return try await repository.commitImport(stage.id, title: "Title", author: "Author", format: .m4b, duration: 20,
            session: SessionSnapshot(mode: "reading", readerLocator: Data("locator".utf8), sourceAnchor: "a", audioTime: 4, canonicalSentence: "s", lastTrustedSentence: "s", resumeTime: 3, eventRevision: 7),
            job: JobSnapshot(status: "paused", stage: "aligning", pipelineVersion: "v1", provider: "provider", checkpointIdentity: "checkpoint", completedWindows: 2, totalWindows: 4, elapsed: 10, errorCode: "paused"))
    }
    func map(_ record: LibraryRecord) throws -> (AlignmentProvenance, BookAnchorIndex, Data) {
        let index = try BookAnchorIndex(sentences: [AlignmentSentence(id: "s", chapter: "c", words: ["one", "two"])])
        let provenance = try AlignmentProvenance(bookSHA256: record.book.sha256, audioSHA256: record.audio.sha256, sourceIndexSignature: "index", transcriptionSignature: "transcription", transcriptIdentity: String(repeating: "a", count: 64), audioDuration: 20)
        let result = try AlignmentMap(provenance: provenance, index: index, sentences: [], spans: [])
        return (provenance, index, try result.encoded())
    }
    @Test func importIsInvisibleUntilCommittedAndReopens() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir)
        let abandoned = try await repo.beginImport()
        #expect(try await repo.list().books.isEmpty)
        try await repo.cancelImport(abandoned.id)
        let saved = try await pair(repo)
        let reopened = try LibraryRepository(root: dir)
        let loaded = try await reopened.load(saved.id)
        #expect(loaded == saved)
        #expect(loaded.session.eventRevision == 7)
        #expect(loaded.job.checkpointIdentity == "checkpoint")
        #expect(try await reopened.list().books.count == 1)
    }
    @Test func invalidImportIsNotVisible() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let stage = try await repo.beginImport()
        try Data("book".utf8).write(to: stage.bookURL)
        await #expect(throws: (any Error).self) {
            try await repo.commitImport(stage.id, title: "x", author: nil, format: .mp3, duration: 3, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted", pipelineVersion: "1", provider: "p"))
        }
        #expect(try await repo.list().books.isEmpty)
    }
    @Test(arguments: [true, false])
    func commitRejectsSameLengthChangedStaging(bookChanged: Bool) async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir), stage = try await repo.beginImport()
        try Data("book".utf8).write(to: stage.bookURL)
        try Data("audio".utf8).write(to: stage.audioURL)
        let book = SourceFile(byteCount: 4, sha256: try FileFingerprint.sha256(stage.bookURL))
        let audio = SourceFile(byteCount: 5, sha256: try FileFingerprint.sha256(stage.audioURL))
        try (bookChanged ? Data("boox".utf8) : Data("audix".utf8)).write(to: bookChanged ? stage.bookURL : stage.audioURL)
        await #expect(throws: LibraryError.incompatibleArtifact) {
            try await repo.commitImport(stage.id, title: "Title", author: nil, format: .mp3, duration: 1,
                session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"),
                expectedBook: book, expectedAudio: audio)
        }
        #expect(try await repo.list().books.isEmpty)
        try await repo.cancelImport(stage.id)
    }
    @Test func jobUpdatePreservesConcurrentSessionAndAtomicPublication() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let original = try await pair(repo)
        let (provenance, index, data) = try map(original)
        let previous = try await repo.publishMap(data, id: original.id, expectedRevision: original.revision, expected: provenance, index: index)
        var sessionUpdate = previous; sessionUpdate.session.audioTime = 9
        _ = try await repo.update(sessionUpdate, expectedRevision: previous.revision)
        let job = JobSnapshot(status: "preparing", stage: "aligning")
        let updated = try await repo.updateJob(original.id, job: job)
        #expect(updated.session.audioTime == 9)
        let terminal = JobSnapshot(status: "readyWithGaps", stage: "validating")
        await repo.injectMapPointerFailure()
        await #expect(throws: LibraryError.missingFile) {
            try await repo.publishMap(data, id: original.id, expected: provenance, index: index, terminalJob: terminal)
        }
        let failed = try await repo.load(original.id)
        #expect(failed.job == job)
        #expect(failed.map == previous.map)
        _ = try await repo.loadMap(id: original.id, expected: provenance, index: index)
        let published = try await repo.publishMap(data, id: original.id, expected: provenance, index: index, terminalJob: terminal)
        #expect(published.job == terminal)
        #expect(published.map != nil)
        #expect(published.session.audioTime == 9)
    }
    @Test func processingDirectoryPersistsAcrossReopenAndIsRemovedWithPair() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let saved = try await pair(repo)
        let processing = try await repo.processingDirectory(saved.id)
        try Data("checkpoint".utf8).write(to: processing.appendingPathComponent("stage"))
        let reopened = try LibraryRepository(root: dir)
        _ = try await reopened.reconcile()
        #expect(try Data(contentsOf: processing.appendingPathComponent("stage")) == Data("checkpoint".utf8))
        #expect(try await reopened.processingDirectory(saved.id) == processing)
        try await reopened.delete(saved.id)
        #expect(!FileManager.default.fileExists(atPath: processing.path))
    }
    @Test func preparationRechecksActualSourceFingerprints() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let saved = try await pair(repo)
        try await repo.verifySources(saved.id)
        let sources = try await repo.sourceURLs(saved.id)
        try Data("audix".utf8).write(to: sources.audio)
        await #expect(throws: LibraryError.incompatibleArtifact) { try await repo.verifySources(saved.id) }
    }
    @Test func staleJobCannotOverwritePauseOrPublish() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let original = try await pair(repo)
        let running = JobSnapshot(status: "preparing", stage: "transcribing", checkpointIdentity: "run-a")
        let paused = JobSnapshot(status: "paused", stage: "transcribing", checkpointIdentity: "run-a")
        _ = try await repo.updateJob(original.id, job: running)
        _ = try await repo.updateJob(original.id, job: paused, expectedJob: running)
        await #expect(throws: LibraryError.staleRevision) {
            try await repo.updateJob(original.id, job: running, expectedJob: running)
        }
        let (provenance, index, data) = try map(original)
        await #expect(throws: LibraryError.staleRevision) {
            try await repo.publishMap(data, id: original.id, expected: provenance, index: index,
                                      terminalJob: JobSnapshot(status: "ready", stage: "validating"), expectedJob: running)
        }
        let current = try await repo.load(original.id)
        #expect(current.job == paused)
        #expect(current.map == nil)
    }
    @Test func staleUpdatesCannotOverwrite() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let original = try await pair(repo)
        var first = original; first.title = "Changed"
        _ = try await repo.update(first, expectedRevision: 0)
        await #expect(throws: LibraryError.staleRevision) { try await repo.update(original, expectedRevision: 0) }
        #expect(try await repo.load(original.id).title == "Changed")
    }
    @Test func mapsRequireActualUnchangedSourcesAndValidBytes() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let r = try await pair(repo); let (p, index, data) = try map(r)
        let published = try await repo.publishMap(data, id: r.id, expectedRevision: 0, expected: p, index: index)
        _ = try await repo.loadMap(id: r.id, expected: p, index: index)
        await repo.injectMapPointerFailure()
        await #expect(throws: LibraryError.missingFile) { try await repo.publishMap(data, id: r.id, expectedRevision: published.revision, expected: p, index: index) }
        #expect(try await repo.load(r.id).map == published.map)
        _ = try await repo.loadMap(id: r.id, expected: p, index: index)
        await #expect(throws: (any Error).self) { try await repo.publishMap(Data("bad".utf8), id: r.id, expectedRevision: published.revision, expected: p, index: index) }
        _ = try await repo.loadMap(id: r.id, expected: p, index: index)
        let urls = try await repo.sourceURLs(r.id); try Data("changed".utf8).write(to: urls.book)
        await #expect(throws: LibraryError.incompatibleArtifact) { try await repo.loadMap(id: r.id, expected: p, index: index) }
    }
    @Test func sameLengthSourceMutationsInvalidateMapByFingerprint() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let r = try await pair(repo); let (p, index, data) = try map(r)
        _ = try await repo.publishMap(data, id: r.id, expectedRevision: 0, expected: p, index: index)
        let urls = try await repo.sourceURLs(r.id)
        try Data("boox".utf8).write(to: urls.book)
        await #expect(throws: LibraryError.incompatibleArtifact) { try await repo.loadMap(id: r.id, expected: p, index: index) }
        try Data("book".utf8).write(to: urls.book)
        _ = try await repo.loadMap(id: r.id, expected: p, index: index)
        try Data("audix".utf8).write(to: urls.audio)
        await #expect(throws: LibraryError.incompatibleArtifact) { try await repo.loadMap(id: r.id, expected: p, index: index) }
    }
    @Test func reconciliationPreservesUnknownRecordsAndRemovesOrphans() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let r = try await pair(repo); let stage = try await repo.beginImport()
        let reopened = try LibraryRepository(root: dir)
        let artifacts = dir.appendingPathComponent("Books/\(r.id.uuidString)/Artifacts")
        try FileManager.default.createDirectory(at: artifacts, withIntermediateDirectories: true)
        let orphan = artifacts.appendingPathComponent(UUID().uuidString + ".map"); try Data("orphan".utf8).write(to: orphan)
        let interrupted = artifacts.deletingLastPathComponent().appendingPathComponent(".write-" + UUID().uuidString)
        try Data("partial".utf8).write(to: interrupted)
        let unknownWrite = artifacts.deletingLastPathComponent().appendingPathComponent(".write-other")
        try Data("other".utf8).write(to: unknownWrite)
        let unknownID = UUID(); let unknown = dir.appendingPathComponent("Books/\(unknownID.uuidString)")
        try FileManager.default.createDirectory(at: unknown, withIntermediateDirectories: true)
        try Data("{\"schema\":2}".utf8).write(to: unknown.appendingPathComponent("record.json"))
        try Data("source".utf8).write(to: unknown.appendingPathComponent("book.epub"))
        let issues = try await reopened.reconcile()
        #expect(issues.contains(LibraryIssue(id: unknownID, code: .unsupportedSchema)))
        #expect(!FileManager.default.fileExists(atPath: stage.bookURL.deletingLastPathComponent().path))
        #expect(!FileManager.default.fileExists(atPath: orphan.path))
        #expect(!FileManager.default.fileExists(atPath: interrupted.path))
        #expect(FileManager.default.fileExists(atPath: unknownWrite.path))
        #expect(FileManager.default.fileExists(atPath: unknown.appendingPathComponent("book.epub").path))
    }
    @Test func reconcileRemovesIdleDecodedScratchButKeepsCheckpointsAndPublishedMap() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir)
        let saved = try await pair(repo)
        let (provenance, index, mapData) = try map(saved)
        let published = try await repo.publishMap(mapData, id: saved.id, expectedRevision: saved.revision, expected: provenance, index: index)
        let processing = try await repo.processingDirectory(saved.id)
        let scratch = processing.appendingPathComponent("scratch", isDirectory: true)
        let transcripts = processing.appendingPathComponent("transcripts", isDirectory: true)
        let checkpoint = transcripts.appendingPathComponent("window-0.json")
        let bytes = Data("completed window".utf8)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: false)
        try FileManager.default.createDirectory(at: transcripts, withIntermediateDirectories: false)
        try Data("decoded audio".utf8).write(to: scratch.appendingPathComponent("window-1.wav"))
        try bytes.write(to: checkpoint)
        let usageBefore = try await repo.storageUsage(saved.id)

        #expect(try await repo.reconcile().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: scratch.path))
        #expect(try await repo.storageUsage(saved.id) == usageBefore - Int64(Data("decoded audio".utf8).count))
        #expect(try Data(contentsOf: checkpoint) == bytes)
        #expect(try await repo.load(saved.id) == published)
        #expect(try await repo.loadMap(id: saved.id, expected: provenance, index: index).provenance == provenance)
    }

    @Test func reconcileReportsSymlinkedScratchWithoutAffectingOtherPairs() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir)
        let affected = try await pair(repo)
        let sibling = try await pair(repo)
        let siblingSources = try await repo.sourceURLs(sibling.id)
        let siblingDirectory = siblingSources.book.deletingLastPathComponent()
        let scratch = try await repo.processingDirectory(affected.id).appendingPathComponent("scratch", isDirectory: true)
        let siblingScratch = try await repo.processingDirectory(sibling.id).appendingPathComponent("scratch", isDirectory: true)
        try FileManager.default.createDirectory(at: siblingScratch, withIntermediateDirectories: false)
        try FileManager.default.createSymbolicLink(at: scratch, withDestinationURL: siblingDirectory)

        let issues = try await repo.reconcile()
        #expect(issues == [LibraryIssue(id: affected.id, code: .scratchCleanupPending)])
        #expect(try await repo.list().books == [affected, sibling])
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: scratch.path) == siblingDirectory.path)
        #expect(!FileManager.default.fileExists(atPath: siblingScratch.path))
        #expect(try Data(contentsOf: siblingSources.book) == Data("book".utf8))
        #expect(try Data(contentsOf: siblingSources.audio) == Data("audio".utf8))
    }

    @Test func reconcileFinishesInterruptedDeletionWithoutRecreatingPair() async throws {
        let workspace = root(); defer { try? FileManager.default.removeItem(at: workspace) }
        let dir = workspace.appendingPathComponent("Library", isDirectory: true)
        let files = workspace.appendingPathComponent("Files", isDirectory: true)
        try FileManager.default.createDirectory(at: files, withIntermediateDirectories: true)
        let originals = (book: files.appendingPathComponent("original.epub"), audio: files.appendingPathComponent("original.m4b"))
        let bookBytes = Data("original EPUB".utf8), audioBytes = Data("original audiobook".utf8)
        try bookBytes.write(to: originals.book)
        try audioBytes.write(to: originals.audio)
        let deleted: LibraryRecord, sibling: LibraryRecord
        let staged: URL
        let terminalJob = JobSnapshot(status: "readyWithGaps", stage: "validating")
        do {
            let repo = try LibraryRepository(root: dir)
            let victim = try await pair(repo, copying: originals)
            let (provenance, index, data) = try map(victim)
            deleted = try await repo.publishMap(data, id: victim.id, expectedRevision: victim.revision, expected: provenance, index: index)
            await repo.injectMapPointerFailure()
            await #expect(throws: LibraryError.missingFile) {
                try await repo.publishMap(data, id: victim.id, expected: provenance, index: index, terminalJob: terminalJob, expectedJob: deleted.job)
            }
            #expect(try await repo.load(victim.id) == deleted)
            sibling = try await pair(repo)
            let cleanup = dir.appendingPathComponent("Deleted", isDirectory: true)
            try FileManager.default.createDirectory(at: cleanup, withIntermediateDirectories: true)
            staged = cleanup.appendingPathComponent(deleted.id.uuidString, isDirectory: true)
            let live = dir.appendingPathComponent("Books/\(deleted.id.uuidString)", isDirectory: true)
            // Simulate interruption after the rename and during recursive removal.
            try FileManager.default.moveItem(at: live, to: staged)
            let artifacts = staged.appendingPathComponent("Artifacts", isDirectory: true)
            let mapFiles = try FileManager.default.contentsOfDirectory(atPath: artifacts.path).filter { $0.hasSuffix(".map") }
            #expect(mapFiles.count == 2)
            let publishedMap = try #require(deleted.map)
            #expect(mapFiles.contains(publishedMap.generation.uuidString + ".map"))
            try FileManager.default.removeItem(at: staged.appendingPathComponent("record.json"))
        }

        let repo = try LibraryRepository(root: dir)
        let siblingURLs = try await repo.sourceURLs(sibling.id)
        let siblingRecord = siblingURLs.book.deletingLastPathComponent().appendingPathComponent("record.json")
        let siblingRecordBytes = try Data(contentsOf: siblingRecord)
        #expect(try await repo.list().books.map(\.id) == [sibling.id])
        let (provenance, index, data) = try map(deleted)
        await #expect(throws: (any Error).self) {
            try await repo.publishMap(data, id: deleted.id, expected: provenance, index: index, terminalJob: terminalJob, expectedJob: deleted.job)
        }
        var session = deleted.session; session.eventRevision += 1
        await #expect(throws: (any Error).self) {
            try await repo.updateSession(deleted.id, session: session, expectedEventRevision: deleted.session.eventRevision)
        }
        #expect(try await repo.reconcile().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: staged.path))
        #expect(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("Books/\(deleted.id.uuidString)").path))
        #expect(try await repo.list().books == [sibling])
        #expect(try Data(contentsOf: siblingRecord) == siblingRecordBytes)
        #expect(try Data(contentsOf: siblingURLs.book) == Data("book".utf8))
        #expect(try Data(contentsOf: siblingURLs.audio) == Data("audio".utf8))
        #expect(try Data(contentsOf: originals.book) == bookBytes)
        #expect(try Data(contentsOf: originals.audio) == audioBytes)
    }

    #if os(macOS)
    @Test func deleteRemovesLibraryEntryBeforeUnlinkingFiles() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir)
        let saved = try await pair(repo)
        let processing = try await repo.processingDirectory(saved.id)
        let protectedFile = processing.appendingPathComponent("protected")
        let staged = dir.appendingPathComponent("Deleted/\(saved.id.uuidString)", isDirectory: true)
        let stagedFile = staged.appendingPathComponent("Processing/protected")
        let bytes = Data("fixture".utf8)
        try bytes.write(to: protectedFile)
        try #require(chflags(protectedFile.path, UInt32(UF_IMMUTABLE)) == 0)
        defer {
            _ = chflags(protectedFile.path, 0)
            _ = chflags(stagedFile.path, 0)
        }

        await #expect(throws: LibraryError.deletionCleanupPending) { try await repo.delete(saved.id) }
        #expect(!FileManager.default.fileExists(atPath: processing.deletingLastPathComponent().path))
        #expect(try await repo.list().books.isEmpty)
        #expect(try Data(contentsOf: stagedFile) == bytes)
        #expect(try await repo.reconcile() == [LibraryIssue(id: saved.id, code: .deletionCleanupPending)])
        try #require(chflags(stagedFile.path, 0) == 0)
        #expect(try await repo.reconcile().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: staged.path))
    }
    #endif

    @Test func symlinkedStagingSourceIsRejected() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let stage = try await repo.beginImport()
        try FileManager.default.createSymbolicLink(at: stage.bookURL, withDestinationURL: URL(fileURLWithPath: "/etc/hosts"))
        try Data("audio".utf8).write(to: stage.audioURL)
        await #expect(throws: LibraryError.unsafePath) {
            try await repo.commitImport(stage.id, title: "x", author: nil, format: .mp3, duration: 3, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted", pipelineVersion: "1", provider: "p"))
        }
    }
    @Test func cancellationBeforePublicationLeavesNoVisibleEntry() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let stage = try await repo.beginImport()
        try Data("book".utf8).write(to: stage.bookURL); try Data("audio".utf8).write(to: stage.audioURL)
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await repo.commitImport(stage.id, title: "x", author: nil, format: .mp3, duration: 3, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted", pipelineVersion: "1", provider: "p"))
        }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(try await repo.list().books.isEmpty)
    }
    @Test func corruptOrMissingMapAndRecordNeverReturnAUsableMap() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let r = try await pair(repo); let (p, index, data) = try map(r)
        let published = try await repo.publishMap(data, id: r.id, expectedRevision: 0, expected: p, index: index)
        let mapFile = dir.appendingPathComponent("Books/\(r.id.uuidString)/Artifacts/\(try #require(published.map).generation.uuidString).map")
        try Data("corrupt".utf8).write(to: mapFile)
        await #expect(throws: (any Error).self) { try await repo.loadMap(id: r.id, expected: p, index: index) }
        try FileManager.default.removeItem(at: mapFile)
        await #expect(throws: (any Error).self) { try await repo.loadMap(id: r.id, expected: p, index: index) }
        let recordFile = dir.appendingPathComponent("Books/\(r.id.uuidString)/record.json")
        try Data("invalid".utf8).write(to: recordFile)
        #expect(try await repo.list().issues.contains(LibraryIssue(id: r.id, code: .invalidRecord)))
        try FileManager.default.removeItem(at: recordFile)
        #expect(try await repo.list().issues.contains(LibraryIssue(id: r.id, code: .invalidRecord)))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("Books/\(r.id.uuidString)/book.epub").path))
    }
    @Test func incompatibleProvenanceIsRejected() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let r = try await pair(repo); let (p, index, data) = try map(r)
        _ = try await repo.publishMap(data, id: r.id, expectedRevision: 0, expected: p, index: index)
        let incompatible = try AlignmentProvenance(bookSHA256: r.book.sha256, audioSHA256: r.audio.sha256, sourceIndexSignature: "other", transcriptionSignature: "transcription", transcriptIdentity: String(repeating: "a", count: 64), audioDuration: 20)
        await #expect(throws: LibraryError.incompatibleArtifact) { try await repo.loadMap(id: r.id, expected: incompatible, index: index) }
    }

    @Test func queuedAndInterruptedJobsSurviveReopen() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); var saved = try await pair(repo)
        for status in ["queued", "interrupted"] {
            saved.job.status = status
            saved = try await repo.update(saved, expectedRevision: saved.revision)
            let reopened = try LibraryRepository(root: dir)
            #expect(try await reopened.load(saved.id).job.status == status)
        }
    }
    @Test func rejectsUnknownModesAndJobStatuses() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let r = try await pair(repo)
        var invalid = r; invalid.session.mode = "unknown"
        await #expect(throws: LibraryError.invalidRecord) { try await repo.update(invalid, expectedRevision: 0) }
        invalid = r; invalid.job.status = "unknown"
        await #expect(throws: LibraryError.invalidRecord) { try await repo.update(invalid, expectedRevision: 0) }
    }
    @Test func reconcileReportsMissingSourcesAndMapAndKeepsActiveImports() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let r = try await pair(repo); let (p, index, data) = try map(r)
        let published = try await repo.publishMap(data, id: r.id, expectedRevision: 0, expected: p, index: index)
        let stage = try await repo.beginImport()
        let unknown = dir.appendingPathComponent("Staging/unknown")
        try FileManager.default.createDirectory(at: unknown, withIntermediateDirectories: true)
        try FileManager.default.removeItem(at: dir.appendingPathComponent("Books/\(r.id.uuidString)/audio"))
        try FileManager.default.removeItem(at: dir.appendingPathComponent("Books/\(r.id.uuidString)/Artifacts/\(try #require(published.map).generation.uuidString).map"))
        let issues = try await repo.reconcile()
        #expect(issues.contains(LibraryIssue(id: r.id, code: .missingSource)))
        #expect(issues.contains(LibraryIssue(id: r.id, code: .missingMap)))
        #expect(FileManager.default.fileExists(atPath: stage.bookURL.deletingLastPathComponent().path))
        #expect(FileManager.default.fileExists(atPath: unknown.path))
        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("Books/\(r.id.uuidString)/book.epub").path))
    }

    #if os(iOS)
    @Test func backupAndProtectionPoliciesApplyBeforePublication() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let stage = try await repo.beginImport()
        let cleanup = dir.appendingPathComponent("Deleted", isDirectory: true)
        let cleanupValues = try cleanup.resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(cleanupValues.isExcludedFromBackup == true)
        let cleanupAttributes = try FileManager.default.attributesOfItem(atPath: cleanup.path)
        #if targetEnvironment(simulator)
        if let protection = cleanupAttributes[.protectionKey] as? FileProtectionType {
            #expect(protection == .completeUntilFirstUserAuthentication)
        }
        #else
        #expect(cleanupAttributes[.protectionKey] as? FileProtectionType == .completeUntilFirstUserAuthentication)
        #endif
        let stagingValues = try stage.bookURL.deletingLastPathComponent().resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(stagingValues.isExcludedFromBackup == true)
        try Data("book".utf8).write(to: stage.bookURL); try Data("audio".utf8).write(to: stage.audioURL)
        let saved = try await repo.commitImport(stage.id, title: "x", author: nil, format: .mp3, duration: 3, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted", pipelineVersion: "1", provider: "p"))
        let processing = try await repo.processingDirectory(saved.id)
        #expect(try processing.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
        let urls = try await repo.sourceURLs(saved.id)
        let values = try urls.book.resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(values.isExcludedFromBackup == false)
        let attributes = try FileManager.default.attributesOfItem(atPath: urls.book.path)
        #if targetEnvironment(simulator)
        if let protection = attributes[.protectionKey] as? FileProtectionType {
            #expect(protection == .completeUntilFirstUserAuthentication)
        }
        #else
        #expect(attributes[.protectionKey] as? FileProtectionType == .completeUntilFirstUserAuthentication)
        #endif
    }
    #endif

    @Test func sessionCASPreservesJobMapAndIndependentPositionsAcrossReopen() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let original = try await pair(repo)
        let (provenance, index, data) = try map(original)
        let published = try await repo.publishMap(data, id: original.id, expectedRevision: original.revision, expected: provenance, index: index)
        let job = JobSnapshot(status: "preparing", stage: "aligning")
        _ = try await repo.updateJob(original.id, job: job)
        var session = original.session
        let priorAudioTime = session.audioTime
        let openedAt = Date(timeIntervalSince1970: 1000)
        session.mode = "reading"; session.readerLocator = Data("location".utf8)
        session.readerChapter = "Chapter 2"; session.readerProgression = 0.25
        session.lastUsedAt = openedAt; session.eventRevision += 1
        let saved = try await repo.updateSession(original.id, session: session, expectedEventRevision: original.session.eventRevision)
        #expect(saved.job == job)
        #expect(saved.map == published.map)
        #expect(saved.session.audioTime == priorAudioTime)
        await #expect(throws: LibraryError.staleRevision) {
            try await repo.updateSession(original.id, session: session, expectedEventRevision: original.session.eventRevision)
        }
        let reopened = try await LibraryRepository(root: dir).load(original.id)
        #expect(reopened.session.lastUsedAt == openedAt)
        #expect(reopened.session.readerLocator == Data("location".utf8))
        #expect(reopened.session.readerProgression == 0.25)
    }
    @Test func synchronizationMetadataSurvivesSessionRoundtrip() throws {
        let input = Data(#"{"mode":"listening","eventRevision":3,"synchronization":{"mapGeneration":"00000000-0000-0000-0000-000000000011","revision":3,"pendingSeekTarget":12.75}}"#.utf8)
        let decoded = try JSONDecoder().decode(SessionSnapshot.self, from: input)
        let output = try JSONEncoder().encode(decoded)
        let dictionary = try #require(JSONSerialization.jsonObject(with: output) as? [String: Any])
        #expect(dictionary["synchronization"] != nil)
    }

    @Test func olderSessionAndStorageUsage() async throws {
        let legacy = Data("{\"mode\":\"reading\",\"eventRevision\":0}".utf8)
        let session = try JSONDecoder().decode(SessionSnapshot.self, from: legacy)
        #expect(session.lastUsedAt == nil)
        #expect(session.readerChapter == nil)
        #expect(session.readerProgression == nil)
        #expect(session.synchronization == nil)
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let saved = try await pair(repo)
        let processing = try await repo.processingDirectory(saved.id)
        try Data(repeating: 0, count: 13).write(to: processing.appendingPathComponent("data"))
        let bookDir = dir.appendingPathComponent("Books/\(saved.id.uuidString)")
        let recordSize = try #require((FileManager.default.attributesOfItem(atPath: bookDir.appendingPathComponent("record.json").path)[.size] as? NSNumber)?.int64Value)
        #expect(try await repo.storageUsage(saved.id) == recordSize + 4 + 5 + 13)
        try FileManager.default.createSymbolicLink(at: processing.appendingPathComponent("link"), withDestinationURL: URL(fileURLWithPath: "/etc/hosts"))
        await #expect(throws: LibraryError.unsafePath) { try await repo.storageUsage(saved.id) }
    }

    @Test func synchronizedSessionCASPreservesJobMapAndActualPosition() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir)
        let original = try await pair(repo)
        let (provenance, index, data) = try map(original)
        let published = try await repo.publishMap(data, id: original.id, expectedRevision: original.revision, expected: provenance, index: index)
        let generation = try #require(published.map?.generation)
        let job = JobSnapshot(status: "preparing", stage: "aligning")
        _ = try await repo.updateJob(original.id, job: job)

        var session = original.session
        session.mode = "listening"
        session.audioTime = 4.25
        session.canonicalSentence = nil
        session.resumeTime = nil
        session.synchronization = SynchronizationMetadata(mapGeneration: generation, revision: 3, pendingSeekTarget: 12.75)
        session.eventRevision = 8
        let saved = try await repo.updateSession(original.id, session: session, expectedEventRevision: 7)
        #expect(saved.session == session)
        #expect(saved.job == job)
        #expect(saved.map == published.map)

        await #expect(throws: LibraryError.staleRevision) {
            try await repo.updateSession(original.id, session: session, expectedEventRevision: 7)
        }
        session.eventRevision = 9
        session.audioTime = 12.5
        session.synchronization = SynchronizationMetadata(mapGeneration: generation, revision: 3)
        _ = try await repo.updateSession(original.id, session: session, expectedEventRevision: 8)
        let reopened = try await LibraryRepository(root: dir).load(original.id)
        #expect(reopened.session == session)
        #expect(reopened.job == job)
        #expect(reopened.map == published.map)
    }

    @Test(arguments: [-0.1, 20.1, .infinity, .nan] as [Double])
    func synchronizedSessionRejectsInvalidPendingTarget(_ target: Double) async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir)
        let original = try await pair(repo)
        let (provenance, index, data) = try map(original)
        let published = try await repo.publishMap(data, id: original.id, expectedRevision: original.revision, expected: provenance, index: index)
        let generation = try #require(published.map?.generation)
        var session = original.session
        session.mode = "listening"
        session.eventRevision = 8
        session.synchronization = SynchronizationMetadata(mapGeneration: generation, revision: 1, pendingSeekTarget: target)
        await #expect(throws: LibraryError.invalidRecord) {
            try await repo.updateSession(original.id, session: session, expectedEventRevision: 7)
        }
        #expect(try await repo.load(original.id).session == original.session)
    }

    @Test func mapReplacementKeepsOldRecordAndAllowsFreshAdoptionRevision() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir)
        let original = try await pair(repo)
        let (provenance, index, data) = try map(original)
        let published = try await repo.publishMap(data, id: original.id, expectedRevision: original.revision, expected: provenance, index: index)
        let generation = try #require(published.map?.generation)

        var session = original.session
        session.eventRevision = 8
        session.synchronization = SynchronizationMetadata(mapGeneration: generation, revision: 12)
        let saved = try await repo.updateSession(original.id, session: session, expectedEventRevision: 7)

        var regressed = session
        regressed.eventRevision = 9
        regressed.synchronization = SynchronizationMetadata(mapGeneration: generation, revision: 11)
        await #expect(throws: LibraryError.staleRevision) {
            try await repo.updateSession(original.id, session: regressed, expectedEventRevision: 8)
        }

        let replacement = try await repo.publishMap(data, id: original.id, expectedRevision: saved.revision, expected: provenance, index: index)
        let nextGeneration = try #require(replacement.map?.generation)
        #expect(nextGeneration != generation)
        let reopened = try await LibraryRepository(root: dir).load(original.id)
        #expect(reopened.session == session)
        #expect(reopened.map == replacement.map)

        let job = JobSnapshot(status: "preparing", stage: "aligning")
        let jobOnly = try await repo.updateJob(original.id, job: job)
        #expect(jobOnly.job == job)
        #expect(jobOnly.session == session)
        #expect(jobOnly.map == replacement.map)

        var cleared = session
        cleared.eventRevision = 9
        cleared.synchronization = nil
        let independent = try await repo.updateSession(original.id, session: cleared, expectedEventRevision: 8)
        #expect(independent.session == cleared)
        #expect(independent.job == job)

        session.eventRevision = 10
        session.synchronization = SynchronizationMetadata(mapGeneration: nextGeneration, revision: 1)
        let adopted = try await repo.updateSession(original.id, session: session, expectedEventRevision: 9)
        #expect(adopted.session == session)
        #expect(adopted.map == replacement.map)
    }

    @Test(arguments: [true, false])
    func replacementMapRejectsSupersededSessionWrites(hasAdoption: Bool) async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir)
        let original = try await pair(repo)
        let (provenance, index, data) = try map(original)
        let first = try await repo.publishMap(data, id: original.id, expectedRevision: original.revision, expected: provenance, index: index)
        let earlierGeneration = try #require(first.map?.generation)
        var loaded = first
        if hasAdoption {
            var adopted = first.session
            adopted.eventRevision += 1
            adopted.synchronization = SynchronizationMetadata(mapGeneration: earlierGeneration, revision: 12)
            loaded = try await repo.updateSession(original.id, session: adopted, expectedEventRevision: first.session.eventRevision)
        }
        let replacement = try await repo.publishMap(data, id: original.id, expectedRevision: loaded.revision, expected: provenance, index: index)
        #expect(replacement.session.eventRevision == loaded.session.eventRevision)

        var stale = loaded.session
        stale.eventRevision += 1
        stale.synchronization = SynchronizationMetadata(mapGeneration: earlierGeneration, revision: 13)
        await #expect(throws: LibraryError.incompatibleArtifact) {
            try await repo.updateSession(original.id, session: stale, expectedEventRevision: loaded.session.eventRevision)
        }
        #expect(try await repo.load(original.id) == replacement)
    }

    @Test func synchronizedSessionRejectsUnpublishedMapGeneration() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir)
        let original = try await pair(repo)
        let (provenance, index, data) = try map(original)
        let published = try await repo.publishMap(data, id: original.id, expectedRevision: original.revision, expected: provenance, index: index)
        var session = published.session
        session.eventRevision += 1
        session.synchronization = SynchronizationMetadata(mapGeneration: UUID(), revision: 1)
        await #expect(throws: LibraryError.incompatibleArtifact) {
            try await repo.updateSession(original.id, session: session, expectedEventRevision: published.session.eventRevision)
        }
        #expect(try await repo.load(original.id) == published)
    }

    @Test func newImportRejectsSynchronizationWithoutMap() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir)
        let stage = try await repo.beginImport()
        try Data("book".utf8).write(to: stage.bookURL)
        try Data("audio".utf8).write(to: stage.audioURL)
        let session = SessionSnapshot(mode: "reading", synchronization: SynchronizationMetadata(mapGeneration: UUID(), revision: 1))
        await #expect(throws: LibraryError.incompatibleArtifact) {
            try await repo.commitImport(stage.id, title: "Title", author: nil, format: .m4b, duration: 20,
                session: session, job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        }
        #expect(try await repo.list().books.isEmpty)
    }

    @Test func sessionRejectsInvalidProgressAndRevision() async throws {
        let dir = root(); defer { try? FileManager.default.removeItem(at: dir) }
        let repo = try LibraryRepository(root: dir); let original = try await pair(repo)
        var session = original.session
        session.eventRevision += 1; session.readerProgression = 1.1
        await #expect(throws: LibraryError.invalidRecord) {
            try await repo.updateSession(original.id, session: session, expectedEventRevision: original.session.eventRevision)
        }
        session.readerProgression = 0.5; session.eventRevision += 1
        await #expect(throws: LibraryError.staleRevision) {
            try await repo.updateSession(original.id, session: session, expectedEventRevision: original.session.eventRevision)
        }
        #expect(try await repo.load(original.id).session == original.session)
    }

}
