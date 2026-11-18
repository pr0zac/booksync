import Foundation
import Darwin
import BookSyncCore
import BookSyncAlignment

/// One instance must own a given root within a process.
public actor LibraryRepository {
    private static let deletedDirectory = "Deleted"
    private let root: URL
    private let fm = FileManager.default
    private let maxRecord = 1_048_576
    private let maxMap = 64 * 1_048_576
    private var activeImports: Set<UUID> = []
    private var preparationOwner: (token: UUID, id: UUID)?
    private var failNextMapPointer = false
    func injectMapPointerFailure() { failNextMapPointer = true }
    public init(root: URL? = nil) throws {
        let base = try root ?? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true).appendingPathComponent("BookSyncLibrary", isDirectory: true)
        guard base.isFileURL else { throw LibraryError.unsafePath }
        self.root = base.deletingLastPathComponent().resolvingSymlinksInPath().appendingPathComponent(base.lastPathComponent, isDirectory: true).standardizedFileURL
        try FileManager.default.createDirectory(at: self.root, withIntermediateDirectories: true)
        try Self.checkPath(self.root)
        try Self.policy(self.root, excluded: false)
        for name in ["Books", "Staging", "Scratch", Self.deletedDirectory] {
            let url = self.root.appendingPathComponent(name, isDirectory: true)
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try Self.checkPath(url)
            try Self.policy(url, excluded: name != "Books")
        }
    }
    private static func checkPath(_ url: URL) throws {
        var current = URL(fileURLWithPath: "/", isDirectory: true)
        for part in url.standardizedFileURL.pathComponents.dropFirst() {
            current.appendPathComponent(part)
            var info = stat()
            if lstat(current.path, &info) == 0 && (info.st_mode & S_IFMT) == S_IFLNK {
                if current.path == "/var", (try? FileManager.default.destinationOfSymbolicLink(atPath: current.path)) == "private/var" { continue }
                throw LibraryError.unsafePath
            }
        }
    }
    private static func policy(_ url: URL, excluded: Bool) throws {
        var mutable = url
        var values = URLResourceValues(); values.isExcludedFromBackup = excluded
        try mutable.setResourceValues(values)
        #if os(iOS)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: url.path)
        #endif
    }
    private func path(_ components: String...) throws -> URL {
        var value = root
        for component in components {
            guard !component.isEmpty, component != ".", component != "..", !component.contains("/") else { throw LibraryError.unsafePath }
            value.appendPathComponent(component)
            try Self.checkPath(value)
        }
        return value
    }
    private func atomic(_ data: Data, at destination: URL, excluded: Bool = false) throws {
        try Self.checkPath(destination)
        let temporary = destination.deletingLastPathComponent().appendingPathComponent(".write-" + UUID().uuidString)
        defer { try? fm.removeItem(at: temporary) }
        try data.write(to: temporary, options: .withoutOverwriting)
        try Self.policy(temporary, excluded: excluded)
        try Task.checkCancellation()
        guard rename(temporary.path, destination.path) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    }
    private func read(_ url: URL, limit: Int) throws -> Data {
        try Self.checkPath(url)
        let attributes = try fm.attributesOfItem(atPath: url.path)
        guard (attributes[.type] as? FileAttributeType) == .typeRegular else { throw LibraryError.unsafePath }
        guard let size = attributes[.size] as? NSNumber, size.int64Value <= Int64(limit) else { throw LibraryError.resourceLimit }
        let handle = try FileHandle(forReadingFrom: url); defer { try? handle.close() }
        let data = try handle.read(upToCount: limit + 1) ?? Data()
        guard data.count <= limit else { throw LibraryError.resourceLimit }
        return data
    }
    private func source(_ url: URL) throws -> SourceFile {
        try Self.checkPath(url)
        let attrs = try fm.attributesOfItem(atPath: url.path)
        guard (attrs[.type] as? FileAttributeType) == .typeRegular, let size = attrs[.size] as? NSNumber, size.int64Value > 0 else { throw LibraryError.invalidRecord }
        return SourceFile(byteCount: size.int64Value, sha256: try FileFingerprint.sha256(url))
    }
    private func matchesSource(_ url: URL, expected: SourceFile) throws -> Bool {
        try Self.checkPath(url)
        let attributes = try fm.attributesOfItem(atPath: url.path)
        guard (attributes[.type] as? FileAttributeType) == .typeRegular else { throw LibraryError.unsafePath }
        guard let size = attributes[.size] as? NSNumber, size.int64Value == expected.byteCount else { return false }
        return try FileFingerprint.sha256(url) == expected.sha256
    }
    private func validate(_ r: LibraryRecord) throws {
        func bounded(_ s: String?, _ limit: Int = 512) -> Bool { s.map { !$0.isEmpty && $0.utf8.count <= limit } ?? true }
        func time(_ t: Double?) -> Bool { t.map { $0.isFinite && $0 >= 0 && $0 <= r.duration } ?? true }
        func validSource(_ f: SourceFile) -> Bool { f.byteCount > 0 && f.sha256.utf8.count == 64 && f.sha256.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) } }
        guard r.schema == 1 else { throw LibraryError.unsupportedSchema }
        guard bounded(r.title), bounded(r.author), r.duration.isFinite, r.duration > 0, validSource(r.book), validSource(r.audio),
              ["reading", "listening"].contains(r.session.mode), bounded(r.session.sourceAnchor), bounded(r.session.canonicalSentence), bounded(r.session.lastTrustedSentence), (r.session.readerLocator?.count ?? 0) <= 262_144,
              time(r.session.audioTime), time(r.session.resumeTime), bounded(r.session.readerChapter), r.session.readerProgression.map({ $0.isFinite && (0...1).contains($0) }) ?? true, r.session.lastUsedAt.map({ $0.timeIntervalSince1970.isFinite }) ?? true, ["notPrepared", "queued", "preparing", "paused", "interrupted", "cancelled", "failed", "ready", "readyWithGaps", "needsAttention"].contains(r.job.status), ["notStarted", "extractingBookText", "preparingAudio", "transcribing", "aligning", "validating"].contains(r.job.stage), bounded(r.job.pipelineVersion), bounded(r.job.provider), bounded(r.job.checkpointIdentity), bounded(r.job.errorCode, 64),
              r.job.completedWindows >= 0, r.job.totalWindows.map({ $0 >= r.job.completedWindows }) ?? true, r.job.elapsed.isFinite, r.job.elapsed >= 0,
              r.createdAt.timeIntervalSince1970.isFinite, r.updatedAt.timeIntervalSince1970.isFinite else { throw LibraryError.invalidRecord }
        if let target = r.session.synchronization?.pendingSeekTarget {
            guard r.session.mode == "listening", time(target) else { throw LibraryError.invalidRecord }
        }
        if let map = r.map { guard validSource(map.file), map.file.byteCount <= maxMap, map.provenance.bookSHA256 == r.book.sha256, map.provenance.audioSHA256 == r.audio.sha256, map.provenance.audioDuration == r.duration else { throw LibraryError.invalidRecord } }
    }
    private func record(_ id: UUID) throws -> LibraryRecord {
        let data = try read(path("Books", id.uuidString, "record.json"), limit: maxRecord)
        struct Header: Decodable { let schema: Int }
        guard try JSONDecoder().decode(Header.self, from: data).schema == 1 else { throw LibraryError.unsupportedSchema }
        let r = try JSONDecoder().decode(LibraryRecord.self, from: data)
        guard r.id == id else { throw LibraryError.invalidRecord }; try validate(r); return r
    }
    private func write(_ r: LibraryRecord, to url: URL) throws {
        try validate(r); let data = try JSONEncoder().encode(r)
        guard data.count <= maxRecord else { throw LibraryError.resourceLimit }
        try atomic(data, at: url)
    }
    public func beginImport() throws -> ImportStaging {
        let id = UUID(), dir = try path("Staging", id.uuidString)
        try fm.createDirectory(at: dir, withIntermediateDirectories: false); try Self.policy(dir, excluded: true)
        activeImports.insert(id)
        return ImportStaging(id: id, bookURL: dir.appendingPathComponent("book.epub"), audioURL: dir.appendingPathComponent("audio"))
    }
    public func cancelImport(_ id: UUID) throws { try fm.removeItem(at: path("Staging", id.uuidString)); activeImports.remove(id) }
    public func commitImport(_ id: UUID, title: String, author: String?, format: AudioFormat, duration: Double, session: SessionSnapshot, job: JobSnapshot, expectedBook: SourceFile? = nil, expectedAudio: SourceFile? = nil) throws -> LibraryRecord {
        guard session.synchronization == nil else { throw LibraryError.incompatibleArtifact }
        let dir = try path("Staging", id.uuidString), bookURL = try path("Staging", id.uuidString, "book.epub"), audioURL = try path("Staging", id.uuidString, "audio")
        let book = try source(bookURL), audio = try source(audioURL), now = Date()
        guard (expectedBook == nil || expectedBook == book), (expectedAudio == nil || expectedAudio == audio) else { throw LibraryError.incompatibleArtifact }
        let r = LibraryRecord(schema: 1, id: id, revision: 0, title: title, author: author, audioFormat: format, duration: duration, book: book, audio: audio, createdAt: now, updatedAt: now, session: session, job: job, map: nil)
        try Self.policy(bookURL, excluded: false); try Self.policy(audioURL, excluded: false)
        try write(r, to: dir.appendingPathComponent("record.json")); try Self.policy(dir, excluded: false)
        try Task.checkCancellation()
        let destination = try path("Books", id.uuidString)
        try fm.moveItem(at: dir, to: destination)
        activeImports.remove(id)
        return r
    }
    public func list() throws -> LibraryListing {
        let dir = try path("Books")
        let entries = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
        var books: [LibraryRecord] = [], issues: [LibraryIssue] = []
        for entry in entries {
            guard let id = UUID(uuidString: entry.lastPathComponent) else { issues.append(LibraryIssue(id: nil, code: .invalidRecord)); continue }
            do { books.append(try record(id)) }
            catch { issues.append(LibraryIssue(id: id, code: (error as? LibraryError) ?? .invalidRecord)) }
        }
        return LibraryListing(books: books.sorted { $0.createdAt < $1.createdAt }, issues: issues)
    }
    public func load(_ id: UUID) throws -> LibraryRecord { try record(id) }
    public func update(_ updated: LibraryRecord, expectedRevision: UInt64) throws -> LibraryRecord {
        let current = try record(updated.id)
        guard current.revision == expectedRevision, updated.revision == expectedRevision else { throw LibraryError.staleRevision }
        guard current.schema == updated.schema, current.book == updated.book, current.audio == updated.audio, current.audioFormat == updated.audioFormat, current.duration == updated.duration, current.createdAt == updated.createdAt, current.map == updated.map else { throw LibraryError.invalidRecord }
        if current.session != updated.session, let next = updated.session.synchronization {
            guard current.map?.generation == next.mapGeneration else { throw LibraryError.incompatibleArtifact }
            if let previous = current.session.synchronization,
               previous.mapGeneration == next.mapGeneration, next.revision < previous.revision {
                throw LibraryError.staleRevision
            }
        }
        var next = updated; guard next.revision < UInt64.max else { throw LibraryError.invalidRecord }; next.revision += 1; next.updatedAt = Date()
        try write(next, to: path("Books", next.id.uuidString, "record.json")); return next
    }
    public func updateSession(_ id: UUID, session: SessionSnapshot, expectedEventRevision: UInt64) throws -> LibraryRecord {
        var current = try record(id)
        guard current.session.eventRevision == expectedEventRevision,
              expectedEventRevision < UInt64.max,
              session.eventRevision == expectedEventRevision + 1 else { throw LibraryError.staleRevision }
        current.session = session
        return try update(current, expectedRevision: current.revision)
    }
    public func storageUsage(_ id: UUID) throws -> Int64 {
        _ = try record(id)
        let directory = try path("Books", id.uuidString)
        var pending = [directory], count = 0, total: Int64 = 0
        while let item = pending.popLast() {
            count += 1
            guard count <= 100_000 else { throw LibraryError.resourceLimit }
            try Self.checkPath(item)
            let attrs = try fm.attributesOfItem(atPath: item.path)
            switch attrs[.type] as? FileAttributeType {
            case .typeDirectory:
                let children = try fm.contentsOfDirectory(at: item, includingPropertiesForKeys: nil)
                guard children.count <= 100_000 - count - pending.count else { throw LibraryError.resourceLimit }
                pending.append(contentsOf: children)
            case .typeRegular:
                guard let size = attrs[.size] as? NSNumber, size.int64Value >= 0 else { throw LibraryError.invalidRecord }
                let (sum, overflow) = total.addingReportingOverflow(size.int64Value)
                guard !overflow else { throw LibraryError.resourceLimit }; total = sum
            default: throw LibraryError.unsafePath
            }
        }
        return total
    }
    public func claimPreparation(_ token: UUID, for id: UUID) throws {
        guard preparationOwner == nil else { throw LibraryError.staleRevision }
        _ = try record(id)
        preparationOwner = (token, id)
    }
    public func releasePreparation(_ token: UUID) {
        if preparationOwner?.token == token { preparationOwner = nil }
    }
    public func updateJob(_ id: UUID, job: JobSnapshot, expectedJob: JobSnapshot? = nil) throws -> LibraryRecord {
        var current = try record(id)
        if let expectedJob, current.job != expectedJob { throw LibraryError.staleRevision }
        current.job = job
        return try update(current, expectedRevision: current.revision)
    }
    public func publishMap(_ data: Data, id: UUID, expected: AlignmentProvenance, index: BookAnchorIndex, terminalJob: JobSnapshot, expectedJob: JobSnapshot? = nil) throws -> LibraryRecord {
        guard ["ready", "readyWithGaps", "needsAttention"].contains(terminalJob.status) else { throw LibraryError.invalidRecord }
        let current = try record(id)
        if let expectedJob, current.job != expectedJob { throw LibraryError.staleRevision }
        return try publishMapImpl(data, id: id, expectedRevision: current.revision, expected: expected, index: index, terminalJob: terminalJob)
    }
    /// Durable, regenerable work owned by this pair; removed with the pair.
    public func processingDirectory(_ id: UUID) throws -> URL {
        _ = try record(id)
        let directory = try path("Books", id.uuidString, "Processing")
        try fm.createDirectory(at: directory, withIntermediateDirectories: true)
        try Self.policy(directory, excluded: true)
        return URL(fileURLWithPath: directory.path, isDirectory: true)
    }
    public func verifySources(_ id: UUID) throws {
        let current = try record(id), urls = try sourceURLs(id)
        guard try matchesSource(urls.book, expected: current.book), try matchesSource(urls.audio, expected: current.audio) else { throw LibraryError.incompatibleArtifact }
    }
    public func sourceURLs(_ id: UUID) throws -> (book: URL, audio: URL) {
        _ = try record(id)
        return (try path("Books", id.uuidString, "book.epub"), try path("Books", id.uuidString, "audio"))
    }
    public func publishMap(_ data: Data, id: UUID, expectedRevision: UInt64, expected: AlignmentProvenance, index: BookAnchorIndex) throws -> LibraryRecord {
        try publishMapImpl(data, id: id, expectedRevision: expectedRevision, expected: expected, index: index, terminalJob: nil)
    }
    private func publishMapImpl(_ data: Data, id: UUID, expectedRevision: UInt64, expected: AlignmentProvenance, index: BookAnchorIndex, terminalJob: JobSnapshot?) throws -> LibraryRecord {
        var r = try record(id); guard r.revision == expectedRevision else { throw LibraryError.staleRevision }
        let urls = try sourceURLs(id)
        guard try matchesSource(urls.book, expected: r.book), try matchesSource(urls.audio, expected: r.audio), expected.bookSHA256 == r.book.sha256, expected.audioSHA256 == r.audio.sha256, expected.audioDuration == r.duration else { throw LibraryError.incompatibleArtifact }
        guard data.count <= maxMap else { throw LibraryError.resourceLimit }
        _ = try AlignmentMap.decode(data, expected: expected, index: index)
        let artifacts = try path("Books", id.uuidString, "Artifacts")
        try fm.createDirectory(at: artifacts, withIntermediateDirectories: true); try Self.policy(artifacts, excluded: false)
        let generation = UUID(), file = artifacts.appendingPathComponent(generation.uuidString + ".map")
        try atomic(data, at: file)
        let fingerprint = try source(file)
        r.map = MapReference(generation: generation, file: fingerprint, provenance: expected)
        if let terminalJob { r.job = terminalJob }
        guard r.revision < UInt64.max else { throw LibraryError.invalidRecord }; r.revision += 1; r.updatedAt = Date()
        if failNextMapPointer { failNextMapPointer = false; throw LibraryError.missingFile }
        try write(r, to: path("Books", id.uuidString, "record.json")); return r
    }
    public func loadMap(id: UUID, expected: AlignmentProvenance, index: BookAnchorIndex) throws -> AlignmentMap {
        let r = try record(id); guard let map = r.map, map.provenance == expected else { throw LibraryError.incompatibleArtifact }
        let urls = try sourceURLs(id)
        guard try matchesSource(urls.book, expected: r.book), try matchesSource(urls.audio, expected: r.audio) else { throw LibraryError.incompatibleArtifact }
        let url = try path("Books", id.uuidString, "Artifacts", map.generation.uuidString + ".map")
        let data = try read(url, limit: maxMap)
        guard Int64(data.count) == map.file.byteCount, try matchesSource(url, expected: map.file) else { throw LibraryError.incompatibleArtifact }
        return try AlignmentMap.decode(data, expected: expected, index: index)
    }
    /// Finish pending deletions and reclaim disposable data without interrupting active work.
    public func reconcile() throws -> [LibraryIssue] {
        var issues: [LibraryIssue] = []
        let deleted = try path(Self.deletedDirectory)
        for entry in try fm.contentsOfDirectory(at: deleted, includingPropertiesForKeys: nil) {
            guard let id = UUID(uuidString: entry.lastPathComponent), id.uuidString == entry.lastPathComponent else { continue }
            do {
                try Self.checkPath(entry)
                try fm.removeItem(at: entry)
            } catch {
                issues.append(LibraryIssue(id: id, code: .deletionCleanupPending))
            }
        }
        let staging = try path("Staging")
        for entry in try fm.contentsOfDirectory(at: staging, includingPropertiesForKeys: nil) {
            guard let id = UUID(uuidString: entry.lastPathComponent), !activeImports.contains(id) else { continue }
            try Self.checkPath(entry); try fm.removeItem(at: entry)
        }
        let listing = try list()
        issues += listing.issues
        for r in listing.books {
            if preparationOwner?.id != r.id {
                do {
                    let scratch = try path("Books", r.id.uuidString, "Processing", "scratch")
                    if fm.fileExists(atPath: scratch.path) { try fm.removeItem(at: scratch) }
                } catch {
                    issues.append(LibraryIssue(id: r.id, code: .scratchCleanupPending))
                }
            }
            let bookDirectory = try path("Books", r.id.uuidString)
            for entry in try fm.contentsOfDirectory(at: bookDirectory, includingPropertiesForKeys: nil) {
                let name = entry.lastPathComponent
                if name.hasPrefix(".write-"), UUID(uuidString: String(name.dropFirst(7))) != nil {
                    try Self.checkPath(entry); try fm.removeItem(at: entry)
                }
            }
            let book = try path("Books", r.id.uuidString, "book.epub"), audio = try path("Books", r.id.uuidString, "audio")
            if !fm.fileExists(atPath: book.path) || !fm.fileExists(atPath: audio.path) { issues.append(LibraryIssue(id: r.id, code: .missingSource)) }
            if let map = r.map {
                let file = try path("Books", r.id.uuidString, "Artifacts", map.generation.uuidString + ".map")
                if !fm.fileExists(atPath: file.path) { issues.append(LibraryIssue(id: r.id, code: .missingMap)) }
            }
            let dir = try path("Books", r.id.uuidString, "Artifacts")
            guard fm.fileExists(atPath: dir.path) else { continue }
            for entry in try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
                try Self.checkPath(entry)
                let name = entry.lastPathComponent
                let generation = name.hasSuffix(".map") ? UUID(uuidString: String(name.dropLast(4))) : nil
                if (generation != nil || (name.hasPrefix(".write-") && UUID(uuidString: String(name.dropFirst(7))) != nil)), name != r.map.map({ $0.generation.uuidString + ".map" }) { try fm.removeItem(at: entry) }
            }
        }
        return issues
    }
    public func delete(_ id: UUID, preparationOwner token: UUID? = nil) throws {
        if let owner = preparationOwner, owner.id == id, owner.token != token { throw LibraryError.staleRevision }
        _ = try record(id)
        let live = try path("Books", id.uuidString)
        let deleted = try path(Self.deletedDirectory, id.uuidString)
        // Removing the Books path commits deletion. Worker writes require its record.
        guard renamex_np(live.path, deleted.path, UInt32(RENAME_EXCL)) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        do { try fm.removeItem(at: deleted) }
        catch { throw LibraryError.deletionCleanupPending }
    }
}
