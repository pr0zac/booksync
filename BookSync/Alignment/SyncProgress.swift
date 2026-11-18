/// Inputs from the reader/player adapter. Reader selections are genuine user intent;
/// programmatic navigation and layout callbacks must use their separate cases.
public enum SyncEvent: Equatable, Sendable {
    case readerSelection(String)
    /// A genuine user page change with no resolvable sentence.
    case readerUnresolved
    case listen
    /// The adapter pauses the player and supplies its actual original-media time.
    case read(pausedTime: Double)
    case audioPosition(Double)
    /// User audio seek; `resumePlaying` reflects whether playback should continue.
    case audioSeek(time: Double, resumePlaying: Bool)
    case pause(actualTime: Double)
    case browse
    case returnToNarration
    case readerMovedProgrammatically
    case layoutChanged
    case seekCompleted(revision: UInt64, success: Bool, actualTime: Double)
}

public enum SyncEffect: Equatable, Sendable {
    case pause, play
    case seek(time: Double, revision: UInt64)
    case highlight(String), clearHighlight, navigate(String)
    case unavailable, seekFailed
}

public enum SyncAuthority: String, Codable, Equatable, Sendable { case reading, listening }

/// Pure coordinator. Adapters serialize events and execute effects in order.
public struct SyncProgress: Sendable {
    private let map: AlignmentMap
    private let unmatchedSentences: Set<String>
    public private(set) var authority: SyncAuthority = .reading
    public private(set) var revision: UInt64 = 0
    public private(set) var readerSentence: String?
    public private(set) var audioTime: Double?
    public private(set) var mappedSentence: String?
    public private(set) var following = true
    private var lastTrustedSentence: String?
    private var resumeTime: Double?
    private var highlighted: String?
    private var pending: PendingSeek?

    private enum PendingSeek: Sendable {
        case issued(target: Double, play: Bool)
        case unconfirmed(target: Double)

        var target: Double {
            switch self {
            case .issued(let target, _), .unconfirmed(let target): target
            }
        }
    }

    public init(map: AlignmentMap) {
        self.map = map
        unmatchedSentences = Set(map.unmatchedSentenceIDs)
    }

    /// Seeds the two raw positions before the user chooses a synchronization authority.
    public init(
        map: AlignmentMap,
        independentReaderSentence: String?,
        independentAudioTime: Double?
    ) throws {
        self.init(map: map)
        guard independentReaderSentence.map(knows) ?? true, independentAudioTime.map(valid) ?? true else {
            throw SyncProgressSnapshotError.invalidState
        }
        readerSentence = independentReaderSentence
        audioTime = independentAudioTime
    }

    /// Restores positions without emitting effects or accepting a previous process's seek completion.
    public init(map: AlignmentMap, restoring snapshot: SyncProgressSnapshot) throws {
        self.init(map: map)
        try validate(snapshot)
        authority = snapshot.authority
        revision = snapshot.revision
        readerSentence = snapshot.readerSentence
        audioTime = snapshot.audioTime
        mappedSentence = snapshot.mappedSentence
        lastTrustedSentence = snapshot.lastTrustedSentence
        resumeTime = snapshot.resumeTime
        pending = snapshot.pendingSeekTarget.map { .unconfirmed(target: $0) }
    }

    public var snapshot: SyncProgressSnapshot {
        SyncProgressSnapshot(
            authority: authority,
            revision: revision,
            readerSentence: readerSentence,
            audioTime: audioTime,
            mappedSentence: mappedSentence,
            lastTrustedSentence: lastTrustedSentence,
            resumeTime: resumeTime,
            pendingSeekTarget: pending?.target
        )
    }

    /// Adopts a saved reading anchor without changing the independently saved audio time.
    public mutating func adoptReading(_ sentence: String?) -> [SyncEffect] {
        selectReading(sentence, reportUnavailable: true)
    }

    /// Adopts a saved audio time without seeking, playing, or replacing the saved reader anchor.
    public mutating func adoptAudio(_ time: Double) -> [SyncEffect] {
        guard valid(time), supersede() else { return [.unavailable] }
        authority = .listening
        following = true
        let effects = updateAudio(time, navigate: false)
        return mappedSentence == nil ? effects + [.unavailable] : effects
    }

    private mutating func supersede() -> Bool {
        guard revision < UInt64.max else { return false }
        revision += 1
        pending = nil
        return true
    }

    /// Stopping cannot issue another seek, so exhaustion must not leave an old one armed.
    private mutating func supersedeForStop() {
        if !supersede() { pending = nil }
    }

    private func valid(_ time: Double) -> Bool {
        time.isFinite && time >= 0 && time <= map.provenance.audioDuration
    }

    private func knows(_ sentence: String) -> Bool {
        map.time(for: sentence) != nil || unmatchedSentences.contains(sentence)
    }

    private func validate(_ snapshot: SyncProgressSnapshot) throws {
        guard [snapshot.audioTime, snapshot.resumeTime, snapshot.pendingSeekTarget].compactMap({ $0 }).allSatisfy(valid),
              snapshot.readerSentence.map(knows) ?? true,
              snapshot.lastTrustedSentence.map({ map.time(for: $0) != nil }) ?? true,
              snapshot.mappedSentence.map({ $0 == snapshot.lastTrustedSentence }) ?? true,
              snapshot.pendingSeekTarget == nil || snapshot.authority == .listening else {
            throw SyncProgressSnapshotError.invalidState
        }
        if let resume = snapshot.resumeTime {
            // A reader-derived position stays current until a native position is accepted.
            guard snapshot.authority == .reading || snapshot.pendingSeekTarget != nil,
                  let sentence = snapshot.mappedSentence,
                  let start = map.time(for: sentence),
                  snapshot.readerSentence == sentence,
                  resume == start || (resume == snapshot.audioTime && map.sentence(at: resume) == sentence) else {
                throw SyncProgressSnapshotError.invalidState
            }
        } else {
            let audioSentence = snapshot.audioTime.flatMap { map.sentence(at: $0) }
            guard snapshot.mappedSentence == (snapshot.authority == .listening ? audioSentence : nil) else {
                throw SyncProgressSnapshotError.invalidState
            }
        }
    }

    private mutating func updateMapping(_ sentence: String?) {
        mappedSentence = sentence
        if let sentence { lastTrustedSentence = sentence }
    }

    private mutating func updateAudio(_ time: Double, navigate: Bool) -> [SyncEffect] {
        audioTime = time
        resumeTime = nil
        let sentence = map.sentence(at: time)
        updateMapping(sentence)
        var effects: [SyncEffect] = []
        if sentence != highlighted {
            highlighted = sentence
            if let sentence { effects.append(.highlight(sentence)) }
            else { effects.append(.clearHighlight) }
            if let sentence, navigate && following { effects.append(.navigate(sentence)) }
        }
        return effects
    }

    private mutating func selectReading(_ sentence: String?, reportUnavailable: Bool) -> [SyncEffect] {
        guard sentence.map(knows) ?? true else { return [.unavailable] }
        let wasListening = authority == .listening
        if wasListening {
            supersedeForStop()
        } else if !supersede() {
            return [.unavailable]
        }
        authority = .reading
        readerSentence = sentence
        resumeTime = sentence.flatMap { map.time(for: $0) }
        updateMapping(resumeTime == nil ? nil : sentence)
        following = true
        var effects: [SyncEffect] = wasListening ? [.pause] : []
        if highlighted != nil { highlighted = nil; effects.append(.clearHighlight) }
        if reportUnavailable, mappedSentence == nil { effects.append(.unavailable) }
        return effects
    }

    private mutating func issueSeek(to target: Double, play: Bool) -> [SyncEffect] {
        pending = .issued(target: target, play: play)
        return [.seek(time: target, revision: revision)]
    }

    public mutating func handle(_ event: SyncEvent) -> [SyncEffect] {
        switch event {
        case .readerSelection(let sentence):
            return selectReading(sentence, reportUnavailable: false)
        case .readerUnresolved:
            return selectReading(nil, reportUnavailable: false)
        case .listen:
            if authority == .listening {
                switch pending {
                case .issued:
                    return []
                case .unconfirmed(let target):
                    guard supersede() else { return [.unavailable] }
                    return issueSeek(to: target, play: true)
                case nil:
                    guard supersede() else { return [.unavailable] }
                    return [.play]
                }
            }
            guard supersede(), let time = resumeTime else { return [.unavailable] }
            authority = .listening
            following = true
            return issueSeek(to: time, play: true)
        case .read(let time):
            guard valid(time) else { return [.unavailable] }
            supersedeForStop()
            authority = .reading
            following = true
            var effects: [SyncEffect] = [.pause]
            if highlighted != nil { highlighted = nil; effects.append(.clearHighlight) }
            audioTime = time
            updateMapping(map.sentence(at: time))
            guard let sentence = mappedSentence else { resumeTime = nil; return effects + [.unavailable] }
            readerSentence = sentence
            resumeTime = time
            effects.append(.navigate(sentence))
            return effects
        case .audioPosition(let time):
            guard authority == .listening, pending == nil, valid(time) else { return [] }
            return updateAudio(time, navigate: true)
        case .audioSeek(let time, let resumePlaying):
            guard authority == .listening, valid(time), supersede() else { return [.unavailable] }
            return issueSeek(to: time, play: resumePlaying)
        case .pause(let time):
            guard valid(time) else { return [] }
            supersedeForStop()
            guard authority == .listening else { return [] }
            return updateAudio(time, navigate: true)
        case .browse:
            guard authority == .listening else { return [] }
            following = false
            return []
        case .returnToNarration:
            guard authority == .listening else { return [] }
            guard pending == nil, let sentence = mappedSentence else { return [.unavailable] }
            following = true
            return [.navigate(sentence)]
        case .readerMovedProgrammatically, .layoutChanged:
            return []
        case .seekCompleted(let completed, let success, let time):
            guard case .issued(let target, let play) = pending, revision == completed else { return [] }
            guard success, valid(time) else {
                pending = .unconfirmed(target: target)
                return [.seekFailed]
            }
            pending = nil
            var effects = updateAudio(time, navigate: true)
            if play { effects.append(.play) }
            return effects
        }
    }
}
