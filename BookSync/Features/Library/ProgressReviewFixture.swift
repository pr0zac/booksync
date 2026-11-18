#if DEBUG
import BookSyncAlignment
import BookSyncCore
import BookSyncPublication
import BookSyncStorage
import Foundation

/// Artificial positions in generated tones for native switching tests.
@MainActor enum ProgressReviewFixture {
    static let title = "BookSync Switch Test"
    static let bookHash = "b1879ba6f67e9dfbab0646f0aded078d6b2bbd27fed2ff2b97efb8841b8983a1"
    static let audioHash = "0e6f6e4fdd488937c72c916854b282e8c87287397fd5e02581f4525e02a6fd3e"

    enum Scenario {
        case switching, lowConfidence, mismatch

        var signature: String {
            switch self {
            case .switching: "generated-tone-test"
            case .lowConfidence: "generated-tone-test-low-confidence"
            case .mismatch: "generated-tone-test-mismatch"
            }
        }
    }

    static func seed(book: URL, audio: URL, in repository: LibraryRepository,
                     scenario: Scenario = .switching) async throws -> LibraryRecord {
        guard try book.resourceValues(forKeys: [.fileSizeKey]).fileSize == 2_008,
              try audio.resourceValues(forKeys: [.fileSizeKey]).fileSize == 240_404,
              try FileFingerprint.sha256(book) == bookHash, try FileFingerprint.sha256(audio) == audioHash else {
            throw LibraryError.incompatibleArtifact
        }
        let service = ImportService(repository: repository)
        let draft = try await service.prepare(book: book, audio: audio) { _ in }
        let record: LibraryRecord
        if let existing = draft.duplicate {
            try await service.discard(draft)
            guard existing.title == title else { throw LibraryError.incompatibleArtifact }
            if scenario == .switching, existing.map?.provenance.transcriptionSignature == scenario.signature,
               existing.job.status == "readyWithGaps" { return existing }
            record = existing
        } else {
            record = try await service.commit(draft, title: title, author: nil)
        }
        let publication = try await PublicationSession.open(file: book)
        let index = try BookAnchorIndex(sentences: publication.sentences.map(AlignmentSentence.init))
        guard let first = index.sentences.first,
              let second = index.sentences.first(where: { $0.chapter != first.chapter }) else { throw LibraryError.invalidRecord }
        let provenance = try AlignmentProvenance(bookSHA256: bookHash, audioSHA256: audioHash,
            sourceIndexSignature: SourceIndexSnapshot.currentSignature, transcriptionSignature: scenario.signature,
            transcriptIdentity: audioHash, audioDuration: record.duration)
        var timings: [SentenceTiming] = [], spans: [AudioSentenceSpan] = []
        let matched = scenario == .mismatch ? [] : [(first, 8.0, 26.0), (second, 32.0, 53.0)]
        for (sentence, start, end) in matched {
            let data = try JSONSerialization.data(withJSONObject: ["sentenceID": sentence.id, "start": start,
                "totalWords": sentence.words.count, "matchedWords": sentence.words.count])
            timings.append(try JSONDecoder().decode(SentenceTiming.self, from: data))
            spans.append(AudioSentenceSpan(sentenceID: sentence.id, range: try AudioTimeRange(start: start, end: end)))
        }
        let map = try AlignmentMap(provenance: provenance, index: index, sentences: timings, spans: spans)
        var session = record.session
        session.sourceAnchor = scenario == .lowConfidence ? index.sentences.dropFirst().first?.id : first.id
        session.readerLocator = nil
        session.readerChapter = nil
        session.readerProgression = nil
        session.synchronization = nil
        session.canonicalSentence = nil
        session.lastTrustedSentence = nil
        session.resumeTime = nil
        session.mode = "reading"
        session.audioTime = 39
        session.eventRevision += 1
        _ = try await repository.updateSession(record.id, session: session, expectedEventRevision: record.session.eventRevision)
        return try await repository.publishMap(map.encoded(), id: record.id, expected: provenance, index: index,
            terminalJob: JobSnapshot(status: scenario == .mismatch ? "needsAttention" : "readyWithGaps", stage: "validating", pipelineVersion: AlignmentPipeline.version,
                                     provider: provenance.transcriptionSignature, checkpointIdentity: provenance.transcriptIdentity))
    }
}
#endif
