import AudioToolbox
import BookSyncCore
import BookSyncStorage
import Foundation
import Testing
@testable import BookSync

private final class ImportFixtureToken: NSObject {}
private final class CopyGate: @unchecked Sendable {
    let entered = DispatchSemaphore(value: 0), resume = DispatchSemaphore(value: 0)
    func waitForEntry() -> Bool { entered.wait(timeout: .now() + 10) == .success }
}
private final class AccessCounts: @unchecked Sendable {
    let lock = NSLock()
    private var acquired = 0, released = 0
    func start(_ url: URL) -> Bool { lock.lock(); defer { lock.unlock() }; acquired += 1; return true }
    func stop(_ url: URL) { lock.lock(); defer { lock.unlock() }; released += 1 }
    func values() -> (Int, Int) { lock.lock(); defer { lock.unlock() }; return (acquired, released) }
}

@Suite(.serialized) @MainActor
struct ImportServiceTests {
    func fixture(_ name: String, _ ext: String) throws -> URL {
        try #require(Bundle(for: ImportFixtureToken.self).url(forResource: name, withExtension: ext))
    }

    @Test(arguments: ["mp3", "m4b"])
    func validPairPersistsAndDuplicateIsDetected(ext: String) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        do {
        let repo = try LibraryRepository(root: root)
        _ = try await repo.reconcile()
        let book = try fixture("SourceMapping3", "epub"), audio = try fixture("AudioPulses", ext)
        let originalBook = try Data(contentsOf: book), originalAudio = try Data(contentsOf: audio)
        let service = ImportService(repository: repo)
        let draft = try await service.prepare(book: book, audio: audio) { _ in }
        #expect(!draft.title.isEmpty)
        #expect(draft.duration > 0)
        #expect(draft.format.rawValue == ext)
        #expect(draft.duplicate == nil)
        let record = try await service.commit(draft, title: draft.title, author: draft.author)
        #expect(draft.book.sha256 == (try FileFingerprint.sha256(book)))
        #expect(draft.audio.sha256 == (try FileFingerprint.sha256(audio)))
        #expect(record.book.sha256 == draft.book.sha256)
        #expect(record.audio.sha256 == draft.audio.sha256)
        #expect(try Data(contentsOf: book) == originalBook)
        #expect(try Data(contentsOf: audio) == originalAudio)
        let duplicate = try await service.prepare(book: book, audio: audio) { _ in }
        #expect(duplicate.duplicate?.id == record.id)
        try await service.discard(duplicate)
        }
        let reopened = try LibraryRepository(root: root)
        #expect(try await reopened.list().books.count == 1)
    }

    @Test func rejectsCorruptAudioAndCleansStaging() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = try LibraryRepository(root: root)
        let bad = root.appendingPathComponent("bad.mp3")
        try Data("not audio".utf8).write(to: bad)
        let service = ImportService(repository: repo)
        do { _ = try await service.prepare(book: fixture("SourceMapping3", "epub"), audio: bad) { _ in }; Issue.record("Expected rejection") } catch {}
        #expect(try await repo.list().books.isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Staging").path).isEmpty)
    }
    @Test func changedAudioIsNewAndInvalidBookIsRejected() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = try LibraryRepository(root: root)
        let service = ImportService(repository: repo)
        let book = try fixture("SourceMapping3", "epub"), audio = try fixture("AudioPulses", "mp3")
        let first = try await service.prepare(book: book, audio: audio) { _ in }
        _ = try await service.commit(first, title: first.title, author: first.author)
        let changed = root.appendingPathComponent("changed.mp3")
        var bytes = try Data(contentsOf: audio); bytes.append(contentsOf: [0, 0, 0, 0])
        try bytes.write(to: changed)
        let next = try await service.prepare(book: book, audio: changed) { _ in }
        #expect(next.duplicate == nil)
        try await service.discard(next)
        let otherBook = try await service.prepare(book: fixture("SourceMapping2", "epub"), audio: audio) { _ in }
        #expect(otherBook.duplicate == nil)
        try await service.discard(otherBook)
        let invalid = root.appendingPathComponent("bad.epub")
        try Data("not a book".utf8).write(to: invalid)
        do { _ = try await service.prepare(book: invalid, audio: audio) { _ in }; Issue.record("Expected rejection") } catch {}
        #expect(try await repo.list().books.count == 1)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Staging").path).isEmpty)
    }

    @Test func cancelledImportLeavesNoEntry() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = try LibraryRepository(root: root)
        let service = ImportService(repository: repo)
        let book = try fixture("SourceMapping3", "epub"), audio = try fixture("AudioPulses", "mp3")
        let task = Task { try await service.prepare(book: book, audio: audio) { _ in } }
        task.cancel()
        do { _ = try await task.value; Issue.record("Expected cancellation") } catch is CancellationError {} catch { Issue.record("Unexpected failure") }
        #expect(try await repo.list().books.isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Staging").path).isEmpty)
    }



    @Test func insufficientSpaceReleasesAccessAndCleansStaging() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = try LibraryRepository(root: root), counts = AccessCounts()
        let access = ImportAccess(start: { counts.start($0) }, stop: { counts.stop($0) }, capacity: { _ in 0 })
        let service = ImportService(repository: repo, access: access)
        do { _ = try await service.prepare(book: fixture("SourceMapping3", "epub"), audio: fixture("AudioPulses", "mp3")) { _ in }; Issue.record("Expected low space") }
        catch ImportFailure.noSpace {} catch { Issue.record("Unexpected error") }
        let values = counts.values()
        #expect(values.0 == 1 && values.1 == 1)
        #expect(try await repo.list().books.isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Staging").path).isEmpty)
    }

    @Test func cancellationDuringCopyReleasesScopeAndCleansPartialFile() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = try LibraryRepository(root: root), counts = AccessCounts(), gate = CopyGate()
        let access = ImportAccess(start: { counts.start($0) }, stop: { counts.stop($0) }, capacity: { _ in nil })
        let service = ImportService(repository: repo, access: access)
        let book = try fixture("SourceMapping3", "epub"), audio = try fixture("AudioPulses", "mp3")
        let task = Task {
            try await service.prepare(book: book, audio: audio) { progress in
                if progress.label == "Copying book" { gate.entered.signal(); gate.resume.wait() }
            }
        }
        let entered = await Task.detached { gate.waitForEntry() }.value
        #expect(entered)
        let cancelling = Task.detached { task.cancel() }
        try await Task.sleep(for: .milliseconds(50))
        gate.resume.signal()
        await cancelling.value
        do { _ = try await task.value; Issue.record("Expected cancellation") } catch is CancellationError {} catch { Issue.record("Unexpected error") }
        let values = counts.values()
        #expect(values.0 == 1 && values.1 == 1)
        #expect(try await repo.list().books.isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Staging").path).isEmpty)
    }

    @Test func rejectsPlainM4ASelection() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = try LibraryRepository(root: root), service = ImportService(repository: repo)
        let audio = root.appendingPathComponent("ordinary.m4a")
        try FileManager.default.copyItem(at: fixture("AudioPulses", "m4b"), to: audio)
        do { _ = try await service.prepare(book: fixture("SourceMapping3", "epub"), audio: audio) { _ in }; Issue.record("Expected unsupported format") }
        catch ImportFailure.unsupportedAudio {} catch { Issue.record("Unexpected error") }
        #expect(try await repo.list().books.isEmpty)
    }

    @Test(arguments: [true, false])
    func mutatedStagingIsRejectedAndCleaned(bookChanged: Bool) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = try LibraryRepository(root: root), service = ImportService(repository: repo)
        let book = try fixture("SourceMapping3", "epub"), audio = try fixture("AudioPulses", "mp3")
        let originalBook = try Data(contentsOf: book), originalAudio = try Data(contentsOf: audio)
        let draft = try await service.prepare(book: book, audio: audio) { _ in }
        let changed = bookChanged ? draft.staging.bookURL : draft.staging.audioURL
        let file = try FileHandle(forUpdating: changed)
        try file.seek(toOffset: 0); try file.write(contentsOf: Data([0])); try file.close()
        await #expect(throws: LibraryError.incompatibleArtifact) {
            try await service.commit(draft, title: draft.title, author: draft.author)
        }
        #expect(try await repo.list().books.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: draft.staging.bookURL.deletingLastPathComponent().path))
        #expect(try Data(contentsOf: book) == originalBook)
        #expect(try Data(contentsOf: audio) == originalAudio)
    }

    @Test func missingSourceNeedsAttentionAndIsNotOfferedAsDuplicate() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let book = try fixture("SourceMapping3", "epub"), audio = try fixture("AudioPulses", "mp3")
        let id: UUID
        do {
            let repo = try LibraryRepository(root: root), service = ImportService(repository: repo)
            let draft = try await service.prepare(book: book, audio: audio) { _ in }
            let record = try await service.commit(draft, title: draft.title, author: draft.author)
            id = record.id
            let duplicate = try await service.prepare(book: book, audio: audio) { _ in }
            #expect(duplicate.duplicate?.id == id)
            try FileManager.default.removeItem(at: (try await repo.sourceURLs(id)).book)
            await #expect(throws: ImportFailure.existingMissingSource) {
                try await service.commit(duplicate, title: duplicate.title, author: duplicate.author)
            }
            try await service.discard(duplicate)
        }
        let model = LibraryModel(root: root)
        await model.start()
        #expect(model.books.contains { $0.id == id })
        #expect(model.needsAttention(id))
        #expect(model.error != nil)
        await model.refresh()
        #expect(model.needsAttention(id))
        let repo = try #require(model.repository)
        let service = ImportService(repository: repo)
        await #expect(throws: ImportFailure.existingMissingSource) {
            try await service.prepare(book: book, audio: audio) { _ in }
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Staging").path).isEmpty)
    }

}


@Suite(.serialized) @MainActor
struct MPEG4AudiobookImportTests {
    @Test("Native MPEG-4 audio imports only with an M4B selection", arguments: ["m4b", "m4a", "mp4"])
    func nativeMPEG4ContainerRequiresAudiobookSelection(ext: String) async throws {
        let bundle = Bundle(for: ImportFixtureToken.self)
        let book = try #require(bundle.url(forResource: "SourceMapping3", withExtension: "epub"))
        let fixture = try #require(bundle.url(forResource: "AudioPulses", withExtension: "m4b"))
        var bytes = try Data(contentsOf: fixture)
        try #require(bytes.count >= 16)
        try #require(Data(bytes[4..<8]) == Data("ftyp".utf8))
        let headerSize = bytes.prefix(4).reduce(0) { ($0 << 8) | Int($1) }
        try #require(headerSize >= 16 && headerSize <= bytes.count && headerSize.isMultiple(of: 4))
        bytes.replaceSubrange(8..<12, with: Data("isom".utf8))
        for offset in stride(from: 16, to: headerSize, by: 4) {
            let brand = Data(bytes[offset..<offset + 4])
            if brand == Data("M4A ".utf8) || brand == Data("M4B ".utf8) {
                bytes.replaceSubrange(offset..<offset + 4, with: Data("mp41".utf8))
            }
        }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = try LibraryRepository(root: root)
        let audio = root.appendingPathComponent("generated.\(ext)")
        try bytes.write(to: audio)
        var file: AudioFileID?
        let opened = AudioFileOpenURL(audio as CFURL, .readPermission, 0, &file)
        #expect(opened == noErr)
        let native = try #require(file)
        defer { AudioFileClose(native) }
        var type: AudioFileTypeID = 0, size = UInt32(MemoryLayout<AudioFileTypeID>.size)
        #expect(AudioFileGetProperty(native, kAudioFilePropertyFileFormat, &size, &type) == noErr)
        #expect(type == kAudioFileMPEG4Type)
        let service = ImportService(repository: repo)
        if ext == "m4b" {
            let draft = try await service.prepare(book: book, audio: audio) { _ in }
            #expect(draft.format == .m4b)
            #expect(abs(draft.duration - 4) < 0.1)
            #expect(draft.audio.sha256 == (try FileFingerprint.sha256(audio)))
            try await service.discard(draft)
        } else {
            await #expect(throws: ImportFailure.unsupportedAudio) {
                _ = try await service.prepare(book: book, audio: audio) { _ in }
            }
        }
        #expect(try Data(contentsOf: audio) == bytes)
        #expect(try await repo.list().books.isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Staging").path).isEmpty)
    }
}
