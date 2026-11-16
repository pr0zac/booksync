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

public enum SyncAuthority: Equatable, Sendable { case reading, listening }

/// Pure, in-memory coordinator; adapters serialize events and execute effects in order.
public struct SyncProgress: Sendable {
    private let map: AlignmentMap
    public private(set) var authority: SyncAuthority = .reading
    public private(set) var revision: UInt64 = 0
    public private(set) var readerSentence: String?
    public private(set) var audioTime: Double?
    public private(set) var mappedSentence: String?
    public private(set) var following = true
    private var resumeTime: Double?
    private var highlighted: String?
    private var pending: (revision: UInt64, play: Bool)?

    public init(map: AlignmentMap) { self.map = map }

    private mutating func supersede() {
        revision &+= 1
        pending = nil
    }

    private func valid(_ time: Double) -> Bool {
        time.isFinite && time >= 0 && time <= map.provenance.audioDuration
    }

    private mutating func updateAudio(_ time: Double, navigate: Bool) -> [SyncEffect] {
        audioTime = time
        let sentence = map.sentence(at: time)
        mappedSentence = sentence
        var effects: [SyncEffect] = []
        if sentence != highlighted {
            highlighted = sentence
            if let sentence { effects.append(.highlight(sentence)) }
            else { effects.append(.clearHighlight) }
            if let sentence, navigate && following { effects.append(.navigate(sentence)) }
        }
        return effects
    }

    public mutating func handle(_ event: SyncEvent) -> [SyncEffect] {
        switch event {
        case .readerSelection(let sentence):
            let wasListening = authority == .listening
            supersede()
            authority = .reading
            readerSentence = sentence
            mappedSentence = map.time(for: sentence) == nil ? nil : sentence
            resumeTime = map.time(for: sentence)
            following = true
            var effects: [SyncEffect] = wasListening ? [.pause] : []
            if highlighted != nil { highlighted = nil; effects.append(.clearHighlight) }
            return effects
        case .readerUnresolved:
            let wasListening = authority == .listening
            supersede()
            authority = .reading
            readerSentence = nil
            mappedSentence = nil
            resumeTime = nil
            following = true
            var effects: [SyncEffect] = wasListening ? [.pause] : []
            if highlighted != nil { highlighted = nil; effects.append(.clearHighlight) }
            return effects
        case .listen:
            if authority == .listening {
                guard pending == nil else { return [] }
                supersede()
                return [.play]
            }
            supersede()
            guard let time = resumeTime else { return [.unavailable] }
            authority = .listening
            following = true
            pending = (revision, true)
            return [.seek(time: time, revision: revision)]
        case .read(let time):
            supersede()
            authority = .reading
            following = true
            var effects: [SyncEffect] = [.pause]
            if highlighted != nil { highlighted = nil; effects.append(.clearHighlight) }
            guard valid(time) else { resumeTime = nil; mappedSentence = nil; return effects + [.unavailable] }
            audioTime = time
            mappedSentence = map.sentence(at: time)
            guard let sentence = mappedSentence else { resumeTime = nil; return effects + [.unavailable] }
            readerSentence = sentence
            resumeTime = time
            effects.append(.navigate(sentence))
            return effects
        case .audioPosition(let time):
            guard authority == .listening, pending == nil, valid(time) else { return [] }
            return updateAudio(time, navigate: true)
        case .audioSeek(let time, let resumePlaying):
            guard authority == .listening, valid(time) else { return [.unavailable] }
            supersede()
            pending = (revision, resumePlaying)
            return [.seek(time: time, revision: revision)]
        case .pause(let time):
            supersede()
            guard authority == .listening, valid(time) else { return [] }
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
            guard let request = pending, request.revision == completed, revision == completed else { return [] }
            pending = nil
            guard success, valid(time) else { return [.seekFailed] }
            var effects = updateAudio(time, navigate: true)
            if request.play { effects.append(.play) }
            return effects
        }
    }
}
