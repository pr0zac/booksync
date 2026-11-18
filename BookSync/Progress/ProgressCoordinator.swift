import BookSyncAlignment
import BookSyncPublication
import BookSyncStorage
import Foundation

enum RecoveryPosition: Equatable {
    case audio(Double)
    case reading(String)
}

struct RecoveryPassage: Equatable {
    let sentence: String
    let time: Double
}

/// The selected, validated generation and its pure progress state for this book owner.
struct ProgressCoordinator {
    let map: AlignmentMap
    let generation: UUID
    private(set) var progress: SyncProgress
    private(set) var adopted: Bool
    let clearBeforeAdoption: Bool
    private var unresolvedRawAnchor: String?

    static func eligible(_ record: LibraryRecord) -> Bool {
        record.map != nil && ["ready", "readyWithGaps"].contains(record.job.status)
    }

    @MainActor static func load(record: LibraryRecord, publication: PublicationSession,
                                repository: LibraryRepository) async throws -> Self {
        guard eligible(record), let reference = record.map else { throw LibraryError.incompatibleArtifact }
        let saved = reference.provenance
        let expected = try AlignmentProvenance(bookSHA256: record.book.sha256, audioSHA256: record.audio.sha256,
            sourceIndexSignature: SourceIndexSnapshot.currentSignature, transcriptionSignature: saved.transcriptionSignature,
            transcriptIdentity: saved.transcriptIdentity, audioDuration: record.duration)
        let sentences = publication.sentences
        let index = try await Task.detached {
            try BookAnchorIndex(sentences: sentences.map(AlignmentSentence.init))
        }.value
        let map = try await repository.loadMap(id: record.id, expected: expected, index: index)
        let current = try await repository.load(record.id)
        guard current.map?.generation == reference.generation, eligible(current),
              current.session.eventRevision == record.session.eventRevision else { throw LibraryError.staleRevision }
        return try Self(map: map, generation: reference.generation, saved: record.session)
    }

    init(map: AlignmentMap, generation: UUID, saved: SessionSnapshot) throws {
        self.map = map
        self.generation = generation
        let anchor = saved.sourceAnchor.flatMap { map.time(for: $0) != nil || map.unmatchedSentenceIDs.contains($0) ? $0 : nil }
        unresolvedRawAnchor = anchor == nil ? saved.sourceAnchor : nil
        if let metadata = saved.synchronization, metadata.mapGeneration == generation,
           let authority = SyncAuthority(rawValue: saved.mode),
           let restored = try? SyncProgress(map: map, restoring: .init(authority: authority, revision: metadata.revision,
            readerSentence: anchor, audioTime: saved.audioTime, mappedSentence: saved.canonicalSentence,
            lastTrustedSentence: saved.lastTrustedSentence, resumeTime: saved.resumeTime, pendingSeekTarget: metadata.pendingSeekTarget)) {
            progress = restored
            adopted = true
            clearBeforeAdoption = false
        } else {
            progress = try SyncProgress(map: map, independentReaderSentence: anchor, independentAudioTime: saved.audioTime)
            adopted = false
            clearBeforeAdoption = saved.synchronization != nil
        }
    }

    mutating func adoptReading(_ anchor: String?) {
        _ = progress.adoptReading(anchor)
        if progress.readerSentence != nil { unresolvedRawAnchor = nil }
        adopted = true
    }

    mutating func adoptListening(_ time: Double) {
        _ = progress.adoptAudio(time)
        adopted = true
    }

    @discardableResult mutating func handle(_ event: SyncEvent) -> [SyncEffect] {
        let effects = progress.handle(event)
        if event == .readerUnresolved || progress.readerSentence != nil { unresolvedRawAnchor = nil }
        return effects
    }

    func nearbyPassage(at position: RecoveryPosition, in source: [IndexedSentence]) -> RecoveryPassage? {
        switch position {
        case .audio(let time):
            guard time.isFinite, (0...map.provenance.audioDuration).contains(time), map.sentence(at: time) == nil else { return nil }
            // Validated sentence starts are strictly increasing. Find the next
            // start, then compare it with its immediate predecessor.
            let timings = map.sentences
            var lower = 0, upper = timings.count
            while lower < upper {
                let middle = (lower + upper) / 2
                if timings[middle].start < time { lower = middle + 1 } else { upper = middle }
            }
            let next = lower < timings.count ? timings[lower] : nil
            let previous = lower > 0 ? timings[lower - 1] : nil
            let nextDistance = next.map { $0.start - time } ?? .infinity
            let previousDistance = previous.map { time - $0.start } ?? .infinity
            guard min(nextDistance, previousDistance) <= 30,
                  let timing = nextDistance <= previousDistance ? next : previous else { return nil }
            return RecoveryPassage(sentence: timing.sentenceID, time: timing.start)
        case .reading(let anchor):
            guard map.time(for: anchor) == nil, let index = source.firstIndex(where: { $0.id == anchor }) else { return nil }
            let resource = source[index].href
            for offset in 1...5 {
                for neighbor in [index + offset, index - offset] where source.indices.contains(neighbor) {
                    let sentence = source[neighbor]
                    if sentence.href == resource, let time = map.time(for: sentence.id) {
                        return RecoveryPassage(sentence: sentence.id, time: time)
                    }
                }
            }
            return nil
        }
    }

    func write(to session: inout SessionSnapshot) {
        guard adopted else { return }
        let state = progress.snapshot
        session.mode = state.authority.rawValue
        session.sourceAnchor = state.readerSentence ?? unresolvedRawAnchor
        session.audioTime = state.audioTime
        session.canonicalSentence = state.mappedSentence
        session.lastTrustedSentence = state.lastTrustedSentence
        session.resumeTime = state.resumeTime
        session.synchronization = .init(mapGeneration: generation, revision: state.revision,
                                        pendingSeekTarget: state.pendingSeekTarget)
    }
}
