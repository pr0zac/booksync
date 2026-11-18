import BookSyncAudio
import MediaPlayer
import Synchronization

/// The system command center has one active book, even while that book is paused.
@MainActor final class NowPlayingController {
    enum Action: Sendable {
        case play, pause, toggle
        case skip(Double), seek(Double), rate(Double)
    }

    static let shared = NowPlayingController()
    private let center = MPRemoteCommandCenter.shared()
    private let info = MPNowPlayingInfoCenter.default()
    private var targets: [(command: MPRemoteCommand, token: Any)] = []
    private struct Availability {
        let owner: UUID
        var commandGeneration = UUID()
        var controls = true
        var playToggle = true
    }

    private var handle: ((Action) -> Bool)?
    private nonisolated let availability = Mutex<Availability?>(nil)
    var owner: UUID? { availability.withLock { $0?.owner } }

    func claim(handle: @escaping (Action) -> Bool) -> UUID {
        if let owner { clear(for: owner) }
        let owner = UUID()
        availability.withLock { $0 = Availability(owner: owner) }
        self.handle = handle

        center.skipBackwardCommand.preferredIntervals = [15]
        center.skipForwardCommand.preferredIntervals = [15]
        center.changePlaybackRateCommand.supportedPlaybackRates = AudioPlayer.rates.map { NSNumber(value: $0) }
        for command in [center.previousTrackCommand, center.nextTrackCommand, center.stopCommand,
                        center.seekBackwardCommand, center.seekForwardCommand] {
            command.isEnabled = false
        }

        register(center.playCommand, for: owner) { _ in .play }
        register(center.pauseCommand, for: owner) { _ in .pause }
        register(center.togglePlayPauseCommand, for: owner) { _ in .toggle }
        register(center.skipBackwardCommand, for: owner) { _ in .skip(-15) }
        register(center.skipForwardCommand, for: owner) { _ in .skip(15) }
        register(center.changePlaybackPositionCommand, for: owner) { event in
            (event as? MPChangePlaybackPositionCommandEvent).map { .seek($0.positionTime) }
        }
        register(center.changePlaybackRateCommand, for: owner) { event in
            (event as? MPChangePlaybackRateCommandEvent).map { .rate(Double($0.playbackRate)) }
        }
        return owner
    }

    func publish(for owner: UUID, title: String, author: String?, duration: Double, elapsed: Double, rate: Double) {
        guard self.owner == owner else { return }
        var metadata: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
            MPNowPlayingInfoPropertyPlaybackRate: rate,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue
        ]
        if let author { metadata[MPMediaItemPropertyArtist] = author }
        // The system interpolates elapsed time from this sample and rate.
        info.nowPlayingInfo = metadata
    }

    func clear(for owner: UUID) {
        guard self.owner == owner else { return }
        availability.withLock { $0 = nil }
        handle = nil
        for (command, token) in targets {
            command.removeTarget(token)
            command.isEnabled = false
        }
        targets.removeAll()
        info.nowPlayingInfo = nil
    }

    func setAvailability(for owner: UUID, controls: Bool, playToggle: Bool) {
        let changed = availability.withLock { current in
            guard let state = current, state.owner == owner,
                  state.controls != controls || state.playToggle != playToggle else { return false }
            current?.controls = controls
            current?.playToggle = playToggle
            return true
        }
        if changed {
            center.playCommand.isEnabled = controls && playToggle
            center.togglePlayPauseCommand.isEnabled = controls && playToggle
        }
    }

    func invalidateQueuedCommands(for owner: UUID) {
        availability.withLock { state in
            guard state?.owner == owner else { return }
            state?.commandGeneration = UUID()
        }
    }

    private nonisolated func admittedGeneration(for action: Action, owner: UUID) -> UUID? {
        availability.withLock { state in
            guard let state, state.owner == owner, state.controls else { return nil }
            switch action {
            case .play where !state.playToggle, .toggle where !state.playToggle: return nil
            case .seek(let seconds) where !seconds.isFinite: return nil
            case .rate(let rate) where !AudioPlayer.rates.contains(rate): return nil
            default: return state.commandGeneration
            }
        }
    }

    @discardableResult func perform(_ action: Action, for owner: UUID) -> Bool {
        admit(action, for: owner)?() ?? false
    }

    nonisolated func admit(_ action: Action, for owner: UUID) -> (@MainActor @Sendable () -> Bool)? {
        guard let generation = admittedGeneration(for: action, owner: owner) else { return nil }
        return { [weak self] in
            guard let self, self.admittedGeneration(for: action, owner: owner) == generation else { return false }
            return self.handle?(action) ?? false
        }
    }

    private func register(_ command: MPRemoteCommand, for owner: UUID,
                          action: @escaping @Sendable (MPRemoteCommandEvent) -> Action?) {
        let handler: @Sendable (MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus = { [weak self] event in
            guard let action = action(event), let apply = self?.admit(action, for: owner) else { return .commandFailed }
            if Thread.isMainThread {
                return MainActor.assumeIsolated { apply() ? .success : .commandFailed }
            }
            // MediaPlayer doesn't specify a delivery queue. Check the small
            // availability snapshot here and check again on the main actor.
            DispatchQueue.main.async { _ = apply() }
            return .success
        }
        targets.append((command, command.addTarget(handler: handler)))
        command.isEnabled = true
    }
}
