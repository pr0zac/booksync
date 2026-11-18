import AVFoundation
import Foundation

/// AVAudioSession is process-wide. Finish each system transition before another
/// book can acquire it, even when the original Swift task no longer wants Play.
@MainActor final class ForegroundAudioSession {
    static let shared = ForegroundAudioSession()
    private let transition: (Bool) async throws -> Bool
    private var owner: UUID?
    private var revoked: (() -> Void)?
    private var tail: Task<Bool, Never>?
    private var needsRelease = false

    init(transition: @escaping (Bool) async throws -> Bool = { try await apply(active: $0) }) {
        self.transition = transition
    }

    func acquire(for id: UUID, revoked: @escaping () -> Void) -> Task<Bool, Never> {
        let previousOwner = owner == id ? nil : self.revoked
        owner = id; self.revoked = revoked
        previousOwner?()
        let previous = tail
        let task = Task {
            _ = await previous?.value
            guard owner == id else { return false }
            // Every new explicit Play asks the system to activate. An
            // interruption or a rejected release may have changed native state.
            needsRelease = true
            let acquired = (try? await transition(true)) == true
            return acquired && owner == id
        }
        tail = task
        return task
    }

    @discardableResult func release(_ id: UUID) -> Task<Bool, Never>? {
        guard owner == id else { return nil }
        owner = nil; revoked = nil
        let previous = tail
        let task = Task {
            _ = await previous?.value
            guard owner == nil, needsRelease else { return true }
            let released = (try? await transition(false)) == true
            needsRelease = !released
            return released
        }
        tail = task
        return task
    }

    func waitForTransitions() async { _ = await tail?.value }

    static func observeSystemPauses(_ pause: @escaping @MainActor @Sendable () -> Void) -> [NSObjectProtocol] {
        let center = NotificationCenter.default
        let session = AVAudioSession.sharedInstance()
        let interruption: NSObjectProtocol
        if #available(iOS 27, *) {
            interruption = center.addObserver(forName: AVAudioSession.didBecomeInactiveNotification,
                                              object: session, queue: .main) { note in
                guard let context = note.userInfo?[AVAudioSession.deactivationContextKey] as? AVAudioSession.DeactivationContext,
                      context.source == .system else { return }
                MainActor.assumeIsolated { pause() }
            }
        } else {
            interruption = center.addObserver(forName: AVAudioSession.interruptionNotification,
                                              object: session, queue: .main) { note in
                guard note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt ==
                      AVAudioSession.InterruptionType.began.rawValue else { return }
                MainActor.assumeIsolated { pause() }
            }
        }
        let route = center.addObserver(forName: AVAudioSession.routeChangeNotification,
                                       object: session, queue: .main) { note in
            guard note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt ==
                  AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
            MainActor.assumeIsolated { pause() }
        }
        return [interruption, route]
    }

    private nonisolated static let legacyQueue = DispatchQueue(label: "BookSync.foregroundAudioSession")

    nonisolated static func apply(active: Bool, forceLegacy: Bool = false) async throws -> Bool {
        let session = AVAudioSession.sharedInstance()
        if #available(iOS 27, *), !forceLegacy {
            if active {
                try await onLegacyQueue { try session.setCategory(.playback) }
                return try await session.activate(options: [])
            }
            return try await session.deactivate(options: .notifyOthersOnDeactivation)
        }
        try await onLegacyQueue {
            if active { try session.setCategory(.playback) }
            try session.setActive(active, options: active ? [] : .notifyOthersOnDeactivation)
        }
        return true
    }

    private nonisolated static func onLegacyQueue(_ operation: @escaping @Sendable () throws -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            legacyQueue.async {
                do { try operation(); continuation.resume() }
                catch { continuation.resume(throwing: error) }
            }
        }
    }
}
