import AVFoundation
import AudioToolbox
import BookSyncStorage
import CryptoKit
import Foundation

struct ImportProgress: Sendable {
    let label: String
    let fraction: Double?
}

struct ImportDraft: Sendable {
    let staging: ImportStaging
    let book: SourceFile
    let audio: SourceFile
    let bookName: String
    let audioName: String
    let title: String
    let author: String?
    let format: AudioFormat
    let duration: Double
    let chapterCount: Int?
    let duplicate: LibraryRecord?
}

enum ImportFailure: Error, Equatable {
    case unsupportedBook, unsupportedAudio, noSpace, fileUnavailable, duplicate, existingMissingSource, invalidTitle
}

struct ImportAccess: Sendable {
    let start: @Sendable (URL) -> Bool
    let stop: @Sendable (URL) -> Void
    let capacity: @Sendable (URL) -> Int64?
    static let system = ImportAccess(start: { $0.startAccessingSecurityScopedResource() },
        stop: { $0.stopAccessingSecurityScopedResource() },
        capacity: { try? $0.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage })
}

private final class ImportCoordinator: @unchecked Sendable {
    let value = NSFileCoordinator()
}

@MainActor
final class ImportService {
    private let repository: LibraryRepository
    private let access: ImportAccess
    init(repository: LibraryRepository, access: ImportAccess = .system) { self.repository = repository; self.access = access }

    func prepare(book: URL, audio: URL, progress: @escaping @Sendable (ImportProgress) -> Void) async throws -> ImportDraft {
        let staging = try await repository.beginImport()
        do {
            let access = access
            let copied = Task.detached(priority: .userInitiated) {
                let b = try await Self.copy(book, to: staging.bookURL, access: access, label: "Copying book", progress: progress)
                let a = try await Self.copy(audio, to: staging.audioURL, access: access, label: "Copying audiobook", progress: progress)
                return (b, a)
            }
            let (bookHash, audioHash) = try await withTaskCancellationHandler { try await copied.value } onCancel: { copied.cancel() }
            try Task.checkCancellation()
            progress(ImportProgress(label: "Checking book", fraction: nil))
            let publication: PublicationSession
            do { publication = try await PublicationSession.open(file: staging.bookURL) }
            catch is CancellationError { throw CancellationError() }
            catch { throw ImportFailure.unsupportedBook }
            let title = publication.publication.metadata.title?.trimmingCharacters(in: .whitespacesAndNewlines)
            let authors = Self.boundedAuthor(publication.publication.metadata.authors.map(\.name).joined(separator: ", "))
            try Task.checkCancellation()
            progress(ImportProgress(label: "Checking audiobook", fraction: nil))
            let media = Task.detached(priority: .userInitiated) {
                do { return try await Self.inspectAudio(staging.audioURL) }
                catch is CancellationError { throw CancellationError() }
                catch { if Task.isCancelled { throw CancellationError() }; throw ImportFailure.unsupportedAudio }
            }
            let (format, duration, chapterCount) = try await withTaskCancellationHandler { try await media.value } onCancel: { media.cancel() }
            if format == .m4b && audio.pathExtension.lowercased() != "m4b" { throw ImportFailure.unsupportedAudio }
            try Task.checkCancellation()
            let existing = try await matchingUsableRecord(book: bookHash, audio: audioHash)
            return ImportDraft(staging: staging, book: bookHash, audio: audioHash,
                               bookName: book.lastPathComponent, audioName: audio.lastPathComponent,
                               title: (title?.isEmpty == false ? title! : book.deletingPathExtension().lastPathComponent),
                               author: authors.isEmpty ? nil : authors, format: format, duration: duration, chapterCount: chapterCount, duplicate: existing)
        } catch {
            try? await repository.cancelImport(staging.id)
            throw error
        }
    }

    func discard(_ draft: ImportDraft) async throws { try await repository.cancelImport(draft.staging.id) }

    func commit(_ draft: ImportDraft, title: String, author: String?) async throws -> LibraryRecord {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.utf8.count <= 512, (author?.utf8.count ?? 0) <= 512 else { throw ImportFailure.invalidTitle }
        try Task.checkCancellation()
        guard try await matchingUsableRecord(book: draft.book, audio: draft.audio) == nil else { throw ImportFailure.duplicate }
        try Task.checkCancellation()
        do {
            return try await repository.commitImport(draft.staging.id, title: title, author: author?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
                format: draft.format, duration: draft.duration, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"),
                expectedBook: draft.book, expectedAudio: draft.audio)
        } catch LibraryError.incompatibleArtifact {
            try? await repository.cancelImport(draft.staging.id)
            throw LibraryError.incompatibleArtifact
        }
    }

    private func matchingUsableRecord(book: SourceFile, audio: SourceFile) async throws -> LibraryRecord? {
        let matches = try await repository.list().books.filter { $0.book == book && $0.audio == audio }
        var missing = false
        for record in matches {
            let urls = try await repository.sourceURLs(record.id)
            if FileManager.default.fileExists(atPath: urls.book.path), FileManager.default.fileExists(atPath: urls.audio.path) { return record }
            missing = true
        }
        if missing { throw ImportFailure.existingMissingSource }
        return nil
    }

    nonisolated private static func boundedAuthor(_ text: String) -> String {
        var result = "", count = 0
        for scalar in text.unicodeScalars {
            let length = scalar.utf8.count
            guard count + length <= 512 else { break }
            result.unicodeScalars.append(scalar); count += length
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    nonisolated private static func copy(_ source: URL, to destination: URL, access: ImportAccess, label: String, progress: @escaping @Sendable (ImportProgress) -> Void) async throws -> SourceFile {
        let scoped = access.start(source)
        defer { if scoped { access.stop(source) } }
        progress(ImportProgress(label: "Downloading or opening file", fraction: nil))
        var coordinationError: NSError?
        var result: Result<SourceFile, Error>?
        let coordinator = ImportCoordinator()
        return try await withTaskCancellationHandler {
        try Task.checkCancellation()
        coordinator.value.coordinate(readingItemAt: source, options: [], error: &coordinationError) { url in
            result = Result {
                try Task.checkCancellation()
                let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize
                if let size, let available = access.capacity(destination.deletingLastPathComponent()), Int64(size) > available { throw ImportFailure.noSpace }
                let input = try FileHandle(forReadingFrom: url)
                defer { try? input.close() }
                guard FileManager.default.createFile(atPath: destination.path, contents: nil) else { throw ImportFailure.fileUnavailable }
                let output = try FileHandle(forWritingTo: destination)
                defer { try? output.close() }
                var digest = SHA256(), count: Int64 = 0
                while true {
                    try Task.checkCancellation()
                    let bytes = try input.read(upToCount: 1_048_576) ?? Data()
                    if bytes.isEmpty { break }
                    try output.write(contentsOf: bytes)
                    digest.update(data: bytes); count += Int64(bytes.count)
                    let fraction = size.flatMap { $0 > 0 ? min(1, Double(count) / Double($0)) : nil }
                    progress(ImportProgress(label: label, fraction: fraction))
                }
                guard count > 0 else { throw ImportFailure.fileUnavailable }
                return SourceFile(byteCount: count, sha256: digest.finalize().map { String(format: "%02x", $0) }.joined())
            }
        }
        try Task.checkCancellation()
        if let result { return try result.get() }
        throw coordinationError ?? ImportFailure.fileUnavailable as Error
        } onCancel: { coordinator.value.cancel() }
    }

    nonisolated private static func inspectAudio(_ url: URL) async throws -> (AudioFormat, Double, Int?) {
        try Task.checkCancellation()
        var file: AudioFileID?
        guard AudioFileOpenURL(url as CFURL, .readPermission, 0, &file) == noErr, let file else { throw ImportFailure.unsupportedAudio }
        defer { AudioFileClose(file) }
        var fileType: AudioFileTypeID = 0, size = UInt32(MemoryLayout<AudioFileTypeID>.size)
        guard AudioFileGetProperty(file, kAudioFilePropertyFileFormat, &size, &fileType) == noErr else { throw ImportFailure.unsupportedAudio }
        let format: AudioFormat
        switch fileType {
        case kAudioFileMP3Type: format = .mp3
        case kAudioFileM4AType, kAudioFileM4BType, kAudioFileMPEG4Type: format = .m4b
        default: throw ImportFailure.unsupportedAudio
        }
        let asset = AVURLAsset(url: url, options: [
            AVURLAssetOverrideMIMETypeKey: format == .mp3 ? "audio/mpeg" : "audio/mp4",
            AVURLAssetReferenceRestrictionsKey: NSNumber(value: 0xFFFF)
        ])
        guard try await asset.load(.isPlayable), try await !asset.load(.hasProtectedContent) else { throw ImportFailure.unsupportedAudio }
        let audio = try AVAudioFile(forReading: url)
        defer { audio.close() }
        let rate = audio.processingFormat.sampleRate
        guard audio.length > 0, rate.isFinite, rate > 0 else { throw ImportFailure.unsupportedAudio }
        guard let sample = AVAudioPCMBuffer(pcmFormat: audio.processingFormat, frameCapacity: 1024) else { throw ImportFailure.unsupportedAudio }
        try audio.read(into: sample, frameCount: 1024)
        guard sample.frameLength > 0 else { throw ImportFailure.unsupportedAudio }
        try Task.checkCancellation()
        audio.framePosition = max(0, audio.length - 1024)
        try audio.read(into: sample, frameCount: 1024)
        guard sample.frameLength > 0 else { throw ImportFailure.unsupportedAudio }
        let duration = Double(audio.length) / rate
        guard duration.isFinite, duration > 0 else { throw ImportFailure.unsupportedAudio }
        let locales = (try? await asset.load(.availableChapterLocales)) ?? []
        let chapters: Int? = if let locale = locales.first { (try? await asset.loadChapterMetadataGroups(withTitleLocale: locale, containingItemsWithCommonKeys: []))?.count } else { nil }
        return (format, duration, chapters.flatMap { $0 > 0 ? $0 : nil })
    }
}

private extension String { var nilIfEmpty: String? { isEmpty ? nil : self } }
