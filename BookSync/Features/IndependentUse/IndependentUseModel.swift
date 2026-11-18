import AVFoundation
import BookSyncAudio
import BookSyncStorage
import Foundation
import ReadiumNavigator
import ReadiumShared
import UIKit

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
    var beforeNextWrite: (() async -> Void)?

    init(id: UUID, repository: LibraryRepository, session: SessionSnapshot) {
        self.id = id; self.repository = repository; self.session = session
    }
    private func enqueue(_ change: (inout SessionSnapshot) -> Void) {
        guard accepting, session.eventRevision < UInt64.max else { return }
        let expected = session.eventRevision
        change(&session); session.eventRevision += 1
        let snapshot = session, previous = tail, repository = repository, id = id
        let barrier = beforeNextWrite
        beforeNextWrite = nil
        tail = Task { [weak self] in
            if let previous, !(await previous.value) { return false }
            await barrier?()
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
    func flush() async -> Bool { await tail?.value ?? true }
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
    private var closeDeadline: ContinuousClock.Instant?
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
    // Test barrier for the next accepted snapshot, after native confirmation.
    func beforeNextSessionWrite(_ barrier: @escaping () async -> Void) {
        writer?.beforeNextWrite = barrier
    }
    private var session: PublicationSession?
    @Published private(set) var readerPreferences: ReaderPreferences
    @Published private(set) var chapters: [ReaderChapter] = []
    private let preferencesStore: ReaderPreferencesStore
    private var readerAnchor: String?
    private var readerIntent = UUID()
    private var explicitReaderCommand: UUID?
    @Published private(set) var savedSentenceFeedback: UUID?
    private var feedbackExpiry: Task<Void, Never>?
    private var layoutRequest = UUID()
    private var rawContentsAnchor: Link?
    private var lastLayoutError: String?
    private var pendingRestore: String?
    private var readerSaveTask: Task<Void, Never>?
    private var readerSaveToken = UUID()
    private var readerSavePending = false
    private var readerCaptureFailed = false
    private let player = AudioPlayer()
    private let playerPreferences: PlayerPreferencesStore
    var beforeSeekDelivery: (() async -> Void)?
    private var canSampleAudio = false
    private let activationFailure = "Unable to start audio playback. Try Play again."
    private let releaseFailure = "Audio is paused, but the audio session could not be released."
    private let seekFailure = "Unable to seek. Choose a position to try again."
    private var periodicSave: Task<Void, Never>?
    private var seekTask: Task<Bool, Never>?
    private var seekToken = UUID()
    private var seekTarget: Double?
    private var notifications: [NSObjectProtocol] = []
    private var generation = UUID()
    private let audioSession: ForegroundAudioSession
    private var playIntent: UUID?
    private var sessionAcquired = false
    private var seekSucceeded = true
    @Published private(set) var startingPlayback = false
    @Published private(set) var duration = 0.0
    @Published private(set) var audioTitle = ""
    @Published private(set) var audioChapters: [AudioChapter] = []
    @Published private(set) var loadingChapters = false
    @Published private(set) var chaptersUnavailable = false
    @Published private(set) var playbackRate = 1.0
    @Published private(set) var seeking = false
    @Published private(set) var rateNotice: String?

    init(id: UUID, mode: IndependentUseMode, repository: LibraryRepository,
         preferencesStore: ReaderPreferencesStore = ReaderPreferencesStore(),
         playerPreferences: PlayerPreferencesStore = PlayerPreferencesStore(),
         audioSession: ForegroundAudioSession = .shared,
         captureSentence: @escaping (PublicationSession, EPUBNavigatorViewController, PublicationSession.Viewport) async -> String? = { await $0.firstFullyVisibleSentence(in: $1, at: $2) }) {
        self.id = id; self.mode = mode; self.repository = repository; self.captureSentence = captureSentence
        self.playerPreferences = playerPreferences; self.audioSession = audioSession
        self.preferencesStore = preferencesStore; readerPreferences = preferencesStore.load()
    }
    func open() async {
        let token = generation
        while let handoff = Self.handoffs[handoffKey] {
            let saved = await handoff.task.value
            guard generation == token, !Task.isCancelled else { return }
            if Self.handoffs[handoffKey]?.token == handoff.token { Self.handoffs.removeValue(forKey: handoffKey) }
            if !saved { message = "The previous position could not be fully saved. Check your position." }
        }
        closingTask = nil; closeDeadline = nil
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
                    // Restore EPUB IDs through the same checked path as Contents.
                    // Readium's raw-fragment jump cannot safely handle every ID.
                    if let id = locator.locations.fragments.first {
                        var target = URLComponents()
                        target.fragment = id
                        if let encoded = target.percentEncodedFragment {
                            rawContentsAnchor = Link(href: locator.href.string + "#" + encoded)
                        }
                        initial = locator.copy(locations: { $0.fragments = [] })
                    } else { initial = locator }
                }
                chapters = ReaderChapter.contents(session.publication.manifest.tableOfContents)
                let style = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.traitCollection.userInterfaceStyle ?? .light
                let navigator = try session.makeNavigator(initialLocation: initial, preferences: readerPreferences.epub(for: style),
                    editingActions: EditingAction.defaultActions + [ReaderHostController.continueAction])
                pendingRestore = record.session.sourceAnchor.flatMap { id in session.sentences.contains(where: { $0.id == id }) ? id : nil }
                readerAnchor = pendingRestore
                session.onUserBrowse = { [weak self] in
                    self?.dismissSavedSentenceFeedback()
                    self?.readerIntent = UUID(); self?.explicitReaderCommand = nil; self?.pendingRestore = nil
                }
                session.onUserPageTurn = { [weak self] locator in self?.save(locator) }
                session.onUserSettled = { [weak self] in self?.save() }
                session.onUserMoveUnresolved = { [weak self] in self?.readerCaptureFailed = true }
                self.session = session; self.navigator = navigator
            } else {
                player.onFailure = { [weak self] in
                    guard let self, self.generation == token else { return }
                    self.playbackFailed()
                }
                let speed = playerPreferences.loadRate()
                try await player.open(url: urls.audio, mimeType: record.audioFormat == .mp3 ? "audio/mpeg" : "audio/mp4",
                                      durationLimit: record.duration, initialTime: record.session.audioTime ?? 0, rate: speed)
                guard generation == token, !Task.isCancelled else { return }
                guard player.position != nil else { throw AudioPlayer.Failure.unavailable }
                audioTitle = record.title
                duration = player.duration
                audioReady = true; canSampleAudio = true
                readPlayerState()
                updateRateNotice(preferred: speed)
                player.onChange = { [weak self] in
                    guard let self, self.generation == token else { return }
                    self.readPlayerState()
                }
                player.onEnd = { [weak self] in
                    guard let self, self.generation == token else { return }
                    self.pause()
                }
                installAudioSessionObservers()
            }
            guard generation == token, !Task.isCancelled else { return }
            self.writer = writer; writer.opened(mode); loading = false
        } catch {
            guard generation == token, !Task.isCancelled else { return }
            loading = false; message = mode == .reading ? "Unable to open this book." : "Unable to open this audiobook. Return to the library and import a playable MP3 or M4B."
        }
    }
    private typealias ReaderPosition = (data: Data, chapter: String?, progression: Double?)

    private func saveRawPosition(_ locator: Locator, anchor: String? = nil) -> ReaderPosition? {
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
        writer?.readingPosition(data, chapter: chapter, progression: progression, sourceAnchor: anchor)
        readerAnchor = anchor; rawContentsAnchor = nil
        return (data, chapter, progression)
    }

    private func save(_ locator: Locator? = nil, chapter: (target: PublicationSession.ChapterTarget, link: Link)? = nil) {
        guard let session, let navigator, let confirmed = chapter?.target.viewport ?? session.confirmedViewport else { return }
        cancelReaderSave()
        // Explicit page controls already have the locator, so persist it immediately.
        let knownPosition = (chapter?.target.locator ?? locator).flatMap { saveRawPosition($0) }
        if let chapter {
            guard knownPosition != nil else { readerCaptureFailed = true; return }
            rawContentsAnchor = chapter.link
        }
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
                        let anchor: String?
                        var rawOnly = false
                        if let chapter {
                            if let verified = try? await session.position(at: chapter.target, in: navigator) {
                                anchor = verified.1; rawOnly = anchor == nil
                            } else { anchor = nil }
                        } else {
                            anchor = await captureSentence(session, navigator, confirmed)
                        }
                        let current = await session.viewport(in: navigator)
                        guard let self, self.readerSaveToken == token else { return }
                        if current == confirmed, anchor != nil || rawOnly {
                            if let anchor {
                                self.writer?.readingPosition(position.data, chapter: position.chapter,
                                                             progression: position.progression, sourceAnchor: anchor)
                                self.readerAnchor = anchor; self.rawContentsAnchor = nil
                            }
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
        guard let session, let navigator else { return }
        let token = readerIntent, layout = layoutRequest, anchor = pendingRestore
        pendingRestore = nil
        do {
            try await session.waitForAppearance(readerPreferences, style: navigator.traitCollection.userInterfaceStyle,
                    in: navigator, whileCurrent: { self.readerIntent == token && self.layoutRequest == layout })
            guard readerIntent == token, layoutRequest == layout else { return }
            if let anchor {
                try await session.restoreReaderAnchor(anchor, in: navigator, origin: .restoration,
                                                      whileCurrent: { self.readerIntent == token })
            } else if let rawContentsAnchor {
                try await session.openChapter(rawContentsAnchor, in: navigator)
            } else if let initial = await session.firstFullyVisibleSentence(in: navigator), readerIntent == token, layoutRequest == layout {
                readerAnchor = initial
            }
        } catch is CancellationError {} catch {
            if token == readerIntent { message = "Unable to restore the saved passage." }
        }
    }

    func setReaderPreferences(_ preferences: ReaderPreferences) async {
        guard preferences.isSupported else { return }
        await refreshReaderLayout(preferences: preferences)
    }

    func refreshReaderLayout(preferences requested: ReaderPreferences? = nil) async {
        guard let session, let navigator, closingTask == nil else { return }
        dismissSavedSentenceFeedback()
        let layout = UUID(), user = readerIntent
        layoutRequest = layout
        func current() -> Bool {
            layoutRequest == layout && readerIntent == user && closingTask == nil && !Task.isCancelled
        }
        func failure(_ text: String) { lastLayoutError = text; message = text }
        let deadline = ContinuousClock.now + .seconds(3)
        while explicitReaderCommand != nil || session.hasPendingUserMove || readerSavePending {
            guard current() else { return }
            guard ContinuousClock.now < deadline else { failure("Unable to change layout while saving this page."); return }
            try? await Task.sleep(for: .milliseconds(40))
        }
        guard current() else { return }
        var anchor = readerAnchor
        let raw = rawContentsAnchor
        if anchor == nil, raw == nil { anchor = await session.firstFullyVisibleSentence(in: navigator) }
        guard current() else { return }
        readerAnchor = anchor
        session.cancelNavigation()
        let previous = readerPreferences, preferences = requested ?? previous
        let style = navigator.traitCollection.userInterfaceStyle
        navigator.submitPreferences(preferences.epub(for: style))
        if requested != nil { readerPreferences = preferences; preferencesStore.save(preferences) }
        do {
            try await session.waitForAppearance(preferences, style: style, in: navigator, whileCurrent: current)
        } catch {
            if current() {
                navigator.submitPreferences(previous.epub(for: style))
                readerPreferences = previous; preferencesStore.save(previous)
                failure("Unable to apply this appearance. Try again.")
            }
            return
        }
        do {
            if let anchor, current() {
                try await session.restoreReaderAnchor(anchor, in: navigator, origin: .layout, whileCurrent: current)
            } else if let raw, current() {
                try await session.openChapter(raw, in: navigator)
            }
            if current(), let lastLayoutError, message == lastLayoutError { message = nil; self.lastLayoutError = nil }
        } catch {
            if current() { failure("Unable to restore this passage after changing layout.") }
        }
    }

    private enum ExplicitReaderCommand { case contents(Link), selection }

    @discardableResult func navigateToChapter(_ chapter: ReaderChapter) -> Task<Void, Never> {
        guard let link = chapter.link else { return Task {} }
        return beginReaderCommand(.contents(link))
    }

    @discardableResult func continueFromSelection() -> Task<Void, Never> {
        beginReaderCommand(.selection)
    }

    // Register at native activation, before Back or a trait callback can run.
    // Both actions use the same three-second close handoff as settled page turns.
    private func beginReaderCommand(_ command: ExplicitReaderCommand) -> Task<Void, Never> {
        guard let session, let navigator, closingTask == nil else { return Task {} }
        dismissSavedSentenceFeedback()
        let token = UUID(), layout = layoutRequest
        readerIntent = token; explicitReaderCommand = token; pendingRestore = nil
        session.cancelNavigation()
        return Task { [self] in
            defer {
                if explicitReaderCommand == token { explicitReaderCommand = nil }
                if case .selection = command, savedSentenceFeedback != token {
                    session.clearSavedSelection(token, in: navigator)
                }
            }
            guard readerIntent == token else { return }
            let locator: Locator, anchor: String
            do {
                switch command {
                case let .contents(link):
                    let target = try await session.openChapter(link, in: navigator)
                    guard readerIntent == token else { return }
                    // Once the target is verified it is a confirmed user page.
                    // Its raw locator and pending exact capture survive no-op
                    // input; a newly confirmed page replaces this same capture.
                    save(chapter: (target, link))
                    if !readerCaptureFailed { message = nil }
                    await readerSaveTask?.value
                    _ = await writer?.flush()
                    return
                case .selection:
                    guard let selected = await session.selectedPosition(in: navigator, feedbackToken: token) else {
                        throw PublicationSessionError.unresolvedSource("selection")
                    }
                    (locator, anchor) = selected
                }
                guard readerIntent == token else { return }
                cancelReaderSave()
                guard saveRawPosition(locator, anchor: anchor) != nil else {
                    readerCaptureFailed = true
                    return
                }
                readerCaptureFailed = false
                let saved = await writer?.flush() == true
                guard readerIntent == token else { return }
                guard saved else {
                    readerCaptureFailed = true
                    message = "Unable to save position. Reopen this book to try again."
                    return
                }
                navigator.clearSelection()
                message = nil
                guard closingTask == nil, layoutRequest == layout else { return }
                // The bookmark is complete. Closing need not wait for the visual cue.
                explicitReaderCommand = nil
                savedSentenceFeedback = token
                UIAccessibility.post(notification: .announcement, argument: "Reading position saved.")
                feedbackExpiry = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(3))
                    guard !Task.isCancelled, self?.savedSentenceFeedback == token else { return }
                    self?.dismissSavedSentenceFeedback()
                }
                await session.markSavedSelection(token, in: navigator)
            } catch {
                guard readerIntent == token else { return }
                if closingTask != nil { readerCaptureFailed = true }
                switch command {
                case .contents: message = "Unable to open this contents entry."
                case .selection: message = "Select text within one visible sentence to continue."
                }
            }
        }
    }
    func dismissSavedSentenceFeedback() {
        guard let token = savedSentenceFeedback else { return }
        feedbackExpiry?.cancel(); feedbackExpiry = nil
        savedSentenceFeedback = nil
        if let session, let navigator { session.clearSavedSelection(token, in: navigator) }
    }

    @discardableResult func page(_ forward: Bool) -> Task<Bool, Never>? {
        guard let session, let navigator else { return nil }
        dismissSavedSentenceFeedback()
        readerIntent = UUID(); explicitReaderCommand = nil; pendingRestore = nil
        return Task { await session.turnPage(forward: forward, in: navigator) }
    }
    func togglePlayback() {
        guard audioReady, closingTask == nil else { return }
        if playIntent != nil { pause(); return }
        guard !seeking, canSampleAudio else { return }
        let intent = UUID()
        playIntent = intent; startingPlayback = true
        let acquisition = audioSession.acquire(for: intent) { [weak self] in self?.pause() }
        if time >= duration - 0.05 { seekAudio(to: 0) }
        Task { [weak self] in
            let acquired = await acquisition.value
            guard let self, self.playIntent == intent else { return }
            guard acquired else {
                self.pause()
                self.message = self.activationFailure
                return
            }
            if self.message == self.activationFailure || self.message == self.releaseFailure { self.message = nil }
            self.sessionAcquired = true
            self.startPlaybackIfReady()
        }
    }

    private func startPlaybackIfReady() {
        guard playIntent != nil, sessionAcquired, audioReady, !seeking, canSampleAudio, closingTask == nil else { return }
        startingPlayback = false
        if !player.playing { player.play() }
        guard player.playing, periodicSave == nil else { return }
        periodicSave = Task { [weak self] in
            let clock = ContinuousClock()
            var deadline = clock.now + .seconds(4)
            while !Task.isCancelled {
                do { try await clock.sleep(until: deadline) } catch { return }
                guard let self, self.playing, !Task.isCancelled else { return }
                if !self.seeking { self.saveAudio() }
                deadline += .seconds(4)
                if deadline < clock.now { deadline = clock.now + .seconds(4) }
            }
        }
    }

    func pause() {
        let intent = playIntent
        playIntent = nil; sessionAcquired = false; startingPlayback = false
        periodicSave?.cancel(); periodicSave = nil
        player.pause(); playing = false
        if let intent, let release = audioSession.release(intent) {
            let token = generation
            Task { [weak self] in
                guard !(await release.value), let self, self.generation == token, self.playIntent == nil,
                      self.audioReady, self.closingTask == nil, self.message == nil else { return }
                self.message = self.releaseFailure
            }
        }
        if audioReady, seeking || !canSampleAudio {
            writer?.audioPosition(time)
        } else { saveAudio() }
    }

    private func saveAudio() {
        guard audioReady, canSampleAudio, !seeking, let value = player.position else { return }
        time = value; writer?.audioPosition(value)
    }

    private func readPlayerState() {
        playing = player.playing
        playbackRate = player.rate
        audioChapters = player.chapters
        loadingChapters = player.loadingChapters
        chaptersUnavailable = player.chaptersUnavailable
        if canSampleAudio, !seeking, let value = player.position { time = value }
    }

    private func updateRateNotice(preferred: Double) {
        rateNotice = preferred == player.rate ? nil : "This speed is unavailable for this audiobook. Using 1×."
    }

    func setPlaybackRate(_ rate: Double) {
        guard audioReady, closingTask == nil, AudioPlayer.rates.contains(rate) else { return }
        playerPreferences.save(rate: rate)
        player.setRate(rate)
        updateRateNotice(preferred: rate)
    }

    @discardableResult func skipAudio(_ seconds: Double) -> Task<Bool, Never>? {
        seekAudio(to: (seekTarget ?? (canSampleAudio ? player.position : nil) ?? time) + seconds)
    }

    @discardableResult func seekAudio(to seconds: Double) -> Task<Bool, Never>? {
        guard seconds.isFinite, audioReady, closingTask == nil else { return nil }
        let target = min(duration, max(0, seconds)), token = UUID()
        if canSampleAudio, let baseline = player.position { time = baseline }
        seekToken = token; seekTarget = target; seeking = true; canSampleAudio = false; seekSucceeded = false
        let nativeSeek = player.beginSeek(to: target)
        seekTask?.cancel()
        let task = Task { [self] in
            let completed = await nativeSeek.value
            await beforeSeekDelivery?()
            guard seekToken == token, closeDeadline.map({ ContinuousClock.now < $0 }) ?? true else { return false }
            seeking = false; seekTarget = nil
            guard completed, !Task.isCancelled, let value = player.position, let writer else {
                pause()
                message = seekFailure
                return false
            }
            if message == seekFailure { message = nil }
            canSampleAudio = true; seekSucceeded = true; time = value
            writer.audioPosition(value)
            startPlaybackIfReady()
            return await writer.flush()
        }
        seekTask = task
        return task
    }

    func playbackFailed() {
        // Invalidate before any suspended seek result can overwrite the
        // terminal recovery message or publish a requested target.
        seekToken = UUID(); seekTask?.cancel(); seekTask = nil
        seekSucceeded = !seeking; seeking = false; seekTarget = nil
        canSampleAudio = false
        pause()
        audioReady = false
        message = "Playback failed. Reopen the audiobook or import a playable copy."
    }

    private func installAudioSessionObservers() {
        let token = generation
        let center = NotificationCenter.default
        notifications.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt, raw == AVAudioSession.InterruptionType.began.rawValue else { return }
            Task { @MainActor in guard let self, self.generation == token else { return }; self.pause() }
        })
        notifications.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt, raw == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
            Task { @MainActor in guard let self, self.generation == token else { return }; self.pause() }
        })
    }
    // Called synchronously by onDisappear, before another destination can open.
    @discardableResult func beginClose() -> Task<Bool, Never> {
        if let closingTask { return closingTask }
        let deadline = ContinuousClock.now + .seconds(3)
        closeDeadline = deadline
        dismissSavedSentenceFeedback()
        let key = handoffKey, token = UUID(), previous = Self.handoffs[key]?.task
        generation = UUID(); layoutRequest = UUID()
        if explicitReaderCommand == nil { readerIntent = UUID() }
        session?.beginClosing(preservingExplicitCommand: explicitReaderCommand != nil)
        pause()
        notifications.forEach(NotificationCenter.default.removeObserver); notifications.removeAll()
        player.onChange = nil; player.onFailure = nil; player.onEnd = nil
        // Cancel an in-progress open immediately. An accepted seek can still
        // supply its actual result within this destination's close deadline.
        if !seeking { player.stop() }
        // The UI result has its own deadline. The ordered drain below stays
        // installed until every accepted repository write has actually settled.
        let (results, completion) = AsyncStream<Bool>.makeStream(bufferingPolicy: .bufferingOldest(1))
        let result = Task { var iterator = results.makeAsyncIterator(); return await iterator.next() ?? false }
        var captured: Bool?
        func sealCapture() -> Bool {
            if let captured { return captured }
            let audioComplete = !seeking && seekSucceeded
            let captureComplete = session?.hasPendingUserMove != true && !readerSavePending && explicitReaderCommand == nil && !readerCaptureFailed
            seekToken = UUID(); seekTask?.cancel(); seekTask = nil; seeking = false; seekTarget = nil
            player.stop(); audioReady = false
            readerIntent = UUID(); explicitReaderCommand = nil
            if let navigator { session?.detach(from: navigator) }
            session?.onUserPageTurn = nil; session?.onUserSettled = nil; session?.onUserBrowse = nil
            session?.onUserMoveUnresolved = nil
            cancelReaderSave(); pendingRestore = nil
            navigator = nil; session = nil
            let saved = audioComplete && captureComplete
            captured = saved
            return saved
        }
        let timeout = Task {
            do { try await ContinuousClock().sleep(until: deadline) } catch { return }
            _ = sealCapture()
            completion.yield(false); completion.finish()
        }
        let drain = Task { [self] in
            while (seeking || session?.hasPendingUserMove == true || readerSavePending || explicitReaderCommand != nil) && ContinuousClock.now < deadline {
                try? await ContinuousClock().sleep(until: min(deadline, .now + .milliseconds(50)))
            }
            let captureComplete = sealCapture()
            let writer = self.writer; self.writer = nil
            let written = await writer?.close() ?? true
            let previousSucceeded = await previous?.value ?? true
            let finished = previousSucceeded && captureComplete && written && ContinuousClock.now < deadline
            completion.yield(finished); completion.finish(); timeout.cancel()
            let succeeded = await result.value
            if succeeded, Self.handoffs[key]?.token == token { Self.handoffs.removeValue(forKey: key) }
            return succeeded
        }
        closingTask = result
        Self.handoffs[key] = Handoff(repository: repository, token: token, task: drain)
        return result
    }
    func close() async { _ = await beginClose().value }
}
