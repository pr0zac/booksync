import AVFoundation
import BookSyncStorage
import Foundation
import ReadiumNavigator
import ReadiumShared

struct IndependentAudioSaveCadence {
    private var baseline: Double
    init(start: Double) { baseline = start }
    mutating func shouldSave(at time: Double) -> Bool {
        guard abs(time - baseline) >= 5 else { return false }
        baseline = time
        return true
    }
}

// Each queued snapshot follows the prior event. A failed or stale write stops the
// queue; an older event is never rebased onto another session's newer progress.
@MainActor
final class IndependentSessionWriter {
    private let id: UUID
    private let repository: LibraryRepository
    private var session: SessionSnapshot
    private var tail: Task<Bool, Never>?
    private var accepting = true
    var onFailure: (() -> Void)?

    init(id: UUID, repository: LibraryRepository, session: SessionSnapshot) {
        self.id = id; self.repository = repository; self.session = session
    }
    private func enqueue(_ change: (inout SessionSnapshot) -> Void) {
        guard accepting, session.eventRevision < UInt64.max else { return }
        let expected = session.eventRevision
        change(&session); session.eventRevision += 1
        let snapshot = session, previous = tail, repository = repository, id = id
        tail = Task { [weak self] in
            if let previous, !(await previous.value) { return false }
            do {
                _ = try await repository.updateSession(id, session: snapshot, expectedEventRevision: expected)
                return true
            } catch {
                self?.onFailure?()
                return false
            }
        }
    }
    func opened(_ mode: IndependentUseMode) {
        enqueue { $0.mode = mode == .reading ? "reading" : "listening"; $0.lastUsedAt = Date() }
    }
    func readingPosition(_ data: Data, chapter: String?, progression: Double?, sourceAnchor: String? = nil) {
        enqueue { $0.readerLocator = data; $0.readerChapter = chapter; $0.readerProgression = progression; $0.sourceAnchor = sourceAnchor }
    }
    func audioPosition(_ time: Double) {
        guard time.isFinite, time >= 0 else { return }
        enqueue { $0.audioTime = time }
    }
    @discardableResult func close() async -> Bool {
        accepting = false
        return await tail?.value ?? true
    }
}

@MainActor
final class IndependentUseModel: ObservableObject {
    private struct HandoffKey: Hashable { let repository: ObjectIdentifier; let id: UUID }
    private struct Handoff {
        // Keep the identity alive while a failed handoff waits to be reported.
        let repository: LibraryRepository
        let token: UUID
        let task: Task<Bool, Never>
    }
    private static var handoffs: [HandoffKey: Handoff] = [:]
    private var handoffKey: HandoffKey { HandoffKey(repository: ObjectIdentifier(repository), id: id) }
    private var closingTask: Task<Bool, Never>?
    @Published var loading = true
    @Published var message: String?
    @Published var navigator: EPUBNavigatorViewController?
    @Published var playing = false
    @Published var audioReady = false
    @Published var time = 0.0
    private let id: UUID
    private let mode: IndependentUseMode
    private let repository: LibraryRepository
    private let captureSentence: (PublicationSession, EPUBNavigatorViewController, PublicationSession.Viewport) async -> String?
    private var writer: IndependentSessionWriter?
    private var session: PublicationSession?
    private var pendingRestore: String?
    private var readerSaveTask: Task<Void, Never>?
    private var readerSaveToken = UUID()
    private var readerSavePending = false
    private var readerCaptureFailed = false
    private var player: AVPlayer?
    private var observer: Any?
    private var notifications: [NSObjectProtocol] = []
    private var itemStatus: NSKeyValueObservation?
    private var generation = UUID()
    private var cadence = IndependentAudioSaveCadence(start: 0)
    private var duration = 0.0
    private var ownsAudioSession = false

    init(id: UUID, mode: IndependentUseMode, repository: LibraryRepository,
         captureSentence: @escaping (PublicationSession, EPUBNavigatorViewController, PublicationSession.Viewport) async -> String? = { await $0.firstFullyVisibleSentence(in: $1, at: $2) }) {
        self.id = id; self.mode = mode; self.repository = repository; self.captureSentence = captureSentence
    }
    func open() async {
        let token = generation
        if let handoff = Self.handoffs[handoffKey] {
            let saved = await handoff.task.value
            guard generation == token, !Task.isCancelled else { return }
            if Self.handoffs[handoffKey]?.token == handoff.token { Self.handoffs.removeValue(forKey: handoffKey) }
            if !saved { message = "The previous position could not be fully saved. Check your position." }
        }
        closingTask = nil
        do {
            let record = try await repository.load(id)
            let urls = try await repository.sourceURLs(id)
            guard generation == token, !Task.isCancelled else { return }
            duration = record.duration
            let writer = IndependentSessionWriter(id: id, repository: repository, session: record.session)
            writer.onFailure = { [weak self] in
                guard let self, self.generation == token else { return }
                self.message = "Unable to save position. Reopen this book to try again."
            }
            if mode == .reading {
                let session = try await PublicationSession.open(file: urls.book)
                guard generation == token, !Task.isCancelled else { return }
                var initial: Locator?
                if let data = record.session.readerLocator, let string = String(data: data, encoding: .utf8),
                   let json = try? JSONValue(jsonString: string), let locator = try? Locator(json: json, warnings: nil),
                   session.publication.readingOrder.contains(where: { $0.href == locator.href.string }) {
                    initial = locator
                }
                let navigator = try session.makeNavigator(initialLocation: initial)
                pendingRestore = record.session.sourceAnchor.flatMap { id in session.sentences.contains(where: { $0.id == id }) ? id : nil }
                session.onUserBrowse = { [weak self] in
                    self?.pendingRestore = nil
                }
                session.onUserPageTurn = { [weak self] locator in self?.save(locator) }
                session.onUserSettled = { [weak self] in self?.save() }
                session.onUserMoveUnresolved = { [weak self] in self?.readerCaptureFailed = true }
                self.session = session; self.navigator = navigator
            } else {
                let asset = AVURLAsset(url: urls.audio, options: [
                    AVURLAssetOverrideMIMETypeKey: record.audioFormat == .mp3 ? "audio/mpeg" : "audio/mp4",
                    AVURLAssetReferenceRestrictionsKey: NSNumber(value: 0xFFFF)
                ])
                guard try await asset.load(.isPlayable) else { throw LibraryError.missingSource }
                guard generation == token, !Task.isCancelled else { return }
                let item = AVPlayerItem(asset: asset)
                let player = AVPlayer(playerItem: item)
                // A seek issued before the player item is ready can be rejected.
                // Never publish or save a zero position as a successful restore.
                for _ in 0..<100 {
                    if item.status != .unknown { break }
                    try await Task.sleep(for: .milliseconds(50))
                    guard generation == token, !Task.isCancelled else { return }
                }
                guard item.status == .readyToPlay else { throw LibraryError.missingSource }
                if let saved = record.session.audioTime, saved > 0 {
                    let restored = await player.seek(to: CMTime(seconds: min(saved, record.duration), preferredTimescale: 60000), toleranceBefore: .zero, toleranceAfter: .zero)
                    guard generation == token, !Task.isCancelled else { return }
                    guard restored else { throw LibraryError.missingSource }
                }
                self.player = player
                time = player.currentTime().seconds.isFinite ? max(0, player.currentTime().seconds) : 0
                cadence = IndependentAudioSaveCadence(start: time)
                installObservers(player: player, item: item)
                audioReady = true
            }
            guard generation == token, !Task.isCancelled else { return }
            self.writer = writer; writer.opened(mode); loading = false
        } catch {
            guard generation == token, !Task.isCancelled else { return }
            loading = false; message = mode == .reading ? "Unable to open this book." : "Unable to open this audiobook."
        }
    }
    private typealias ReaderPosition = (data: Data, chapter: String?, progression: Double?)

    private func saveRawPosition(_ locator: Locator) -> ReaderPosition? {
        guard let string = try? locator.jsonString(), let data = string.data(using: .utf8) else { return nil }
        // The precise element locator deliberately has no chapter or total
        // progression. Read display metadata from Readium's current location,
        // only when it describes the same publication resource.
        let current = navigator?.currentLocation.flatMap { $0.href.string == locator.href.string ? $0 : nil }
        let progression = current?.locations.totalProgression.flatMap { $0.isFinite && (0...1).contains($0) ? $0 : nil }
        func title(in links: [Link]) -> String? {
            for link in links {
                if link.href.split(separator: "#", maxSplits: 1).first.map(String.init) == locator.href.string,
                   let title = link.title, !title.isEmpty { return title }
                if let nested = title(in: link.children) { return nested }
            }
            return nil
        }
        let foundTitle = current?.title ?? session.map { title(in: $0.publication.manifest.tableOfContents) } ?? nil
        let chapter = foundTitle.flatMap { !$0.isEmpty && $0.utf8.count <= 512 ? $0 : nil }
        guard data.count <= 262_144 else { message = "Unable to save this reading position."; return nil }
        writer?.readingPosition(data, chapter: chapter, progression: progression)
        return (data, chapter, progression)
    }

    private func save(_ locator: Locator? = nil) {
        guard let session, let navigator, let confirmed = session.confirmedViewport else { return }
        cancelReaderSave()
        // Explicit page controls already have the locator, so persist it immediately.
        let knownPosition = locator.flatMap(saveRawPosition)
        let token = readerSaveToken, captureSentence = captureSentence
        readerSavePending = true; readerCaptureFailed = false
        // Register both WebKit lookups before yielding to Back or a new user move.
        readerSaveTask = Task { [weak self, weak session, weak navigator] in
            guard let session, let navigator, self?.readerSaveToken == token else { return }
            var position = knownPosition
            while self?.readerSaveToken == token {
                let request = session.navigationRequest
                // A subsequent gesture may temporarily move off this page and
                // return to it. Keep the confirmed capture through that gesture.
                if !session.hasPendingUserMove, await session.viewport(in: navigator) == confirmed {
                    if position == nil {
                        let visible = await navigator.firstVisibleElementLocator()
                        guard self?.readerSaveToken == token else { return }
                        if let visible, await session.viewport(in: navigator) == confirmed,
                           session.navigationRequest == request, self?.readerSaveToken == token {
                            position = self?.saveRawPosition(visible)
                        }
                    }
                    if let position {
                        let anchor = await captureSentence(session, navigator, confirmed)
                        let current = await session.viewport(in: navigator)
                        guard let self, self.readerSaveToken == token else { return }
                        if let anchor, current == confirmed {
                            self.writer?.readingPosition(position.data, chapter: position.chapter,
                                                         progression: position.progression, sourceAnchor: anchor)
                            self.readerSavePending = false
                            return
                        }
                    }
                }
                guard self?.readerSaveToken == token else { return }
                guard session.hasPendingUserMove || session.navigationRequest != request else { break }
                try? await Task.sleep(for: .milliseconds(50))
            }
            guard let self, self.readerSaveToken == token else { return }
            self.readerCaptureFailed = true
            self.readerSavePending = false
        }
    }
    private func cancelReaderSave() {
        readerSaveToken = UUID(); readerSaveTask?.cancel(); readerSaveTask = nil; readerSavePending = false
    }
    func restore() async {
        guard let anchor = pendingRestore, let session, let navigator else { return }
        pendingRestore = nil
        let token = generation
        do { try await session.go(to: anchor, in: navigator, origin: .restoration) }
        catch is CancellationError { return }
        catch {
            guard generation == token, !Task.isCancelled else { return }
            message = "Unable to restore the saved passage."
        }
    }
    func page(_ forward: Bool) {
        guard let session, let navigator else { return }
        pendingRestore = nil
        Task { _ = await session.turnPage(forward: forward, in: navigator) }
    }
    func togglePlayback() {
        guard let player else { return }
        if player.rate != 0 { pause() }
        else {
            do {
                let audio = AVAudioSession.sharedInstance()
                try audio.setCategory(.playback); try audio.setActive(true); ownsAudioSession = true
                player.play(); playing = true
            } catch { message = "Unable to start audio playback." }
        }
    }
    func pause() {
        player?.pause(); playing = false; saveAudio()
    }
    private func saveAudio() {
        guard let player else { return }
        let value = player.currentTime().seconds
        guard value.isFinite, value >= 0 else { return }
        time = min(value, duration); writer?.audioPosition(time)
    }
    private func installObservers(player: AVPlayer, item: AVPlayerItem) {
        let token = generation
        observer = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 1, preferredTimescale: 600), queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self, self.generation == token, time.seconds.isFinite else { return }
                self.time = max(0, time.seconds)
                if self.playing && self.cadence.shouldSave(at: self.time) { self.saveAudio() }
            }
        }
        let center = NotificationCenter.default
        notifications.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt, raw == AVAudioSession.InterruptionType.began.rawValue else { return }
            Task { @MainActor in guard let self, self.generation == token else { return }; self.pause() }
        })
        notifications.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt, raw == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
            Task { @MainActor in guard let self, self.generation == token else { return }; self.pause() }
        })
        notifications.append(center.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in Task { @MainActor in guard let self, self.generation == token else { return }; self.pause() } })
        itemStatus = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in guard let self, self.generation == token else { return }; self.pause(); self.message = "Unable to play this audiobook." }
        }
    }
    // Called synchronously by onDisappear, before another destination can open.
    @discardableResult func beginClose() -> Task<Bool, Never> {
        if let closingTask { return closingTask }
        let key = handoffKey, token = UUID(), previous = Self.handoffs[key]?.task
        generation = UUID()
        session?.beginClosing()
        pause()
        if let observer, let player { player.removeTimeObserver(observer) }
        observer = nil; notifications.forEach(NotificationCenter.default.removeObserver); notifications.removeAll(); itemStatus = nil
        player?.currentItem?.cancelPendingSeeks(); player?.replaceCurrentItem(with: nil); player = nil; audioReady = false
        if ownsAudioSession { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation); ownsAudioSession = false }
        let task = Task { [self] in
            let previousSucceeded = await previous?.value ?? true
            // WebKit can stop responding while its view is disappearing. Bound
            // the join and invalidate its callback before allowing a new open.
            let deadline = ContinuousClock.now + .seconds(3)
            while (session?.hasPendingUserMove == true || readerSavePending) && ContinuousClock.now < deadline {
                try? await Task.sleep(for: .milliseconds(50))
            }
            let captureComplete = session?.hasPendingUserMove != true && !readerSavePending && !readerCaptureFailed
            if let navigator { session?.detach(from: navigator) }
            session?.onUserPageTurn = nil; session?.onUserSettled = nil; session?.onUserBrowse = nil
            session?.onUserMoveUnresolved = nil
            cancelReaderSave(); pendingRestore = nil
            navigator = nil; session = nil
            let writer = self.writer; self.writer = nil
            let written = await writer?.close() ?? true
            let succeeded = previousSucceeded && captureComplete && written
            if succeeded, Self.handoffs[key]?.token == token { Self.handoffs.removeValue(forKey: key) }
            return succeeded
        }
        closingTask = task
        Self.handoffs[key] = Handoff(repository: repository, token: token, task: task)
        return task
    }
    func close() async { _ = await beginClose().value }
}
