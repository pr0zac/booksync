import AVFoundation
import BookSyncAlignment
import BookSyncAudio
import BookSyncStorage
import Foundation
import ReadiumNavigator
import ReadiumShared
import UIKit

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
    private struct OpenSession { weak var model: IndependentUseModel? }
    private static var openSessions: [ObjectIdentifier: OpenSession] = [:]
    private static var deletingPairs: Set<HandoffKey> = []
    private var handoffKey: HandoffKey { HandoffKey(repository: ObjectIdentifier(repository), id: id) }
    var closingTask: Task<Bool, Never>?
    private var closeDeadline: ContinuousClock.Instant?
    @Published var loading = true
    @Published var message: String?
    @Published var navigator: EPUBNavigatorViewController?
    @Published var playing = false
    @Published var audioReady = false
    @Published var time = 0.0
    private let id: UUID
    let mode: IndependentUseMode
    let experimental: Bool
    @Published var coordinator: ProgressCoordinator? {
        didSet {
            if oldValue?.progress.authority == .listening && coordinator?.progress.authority != .listening {
                clearNowPlaying()
            }
        }
    }
    @Published var fullPlayer = false {
        didSet {
            guard fullPlayer != oldValue else { return }
            if !fullPlayer && canSampleAudio && coordinator?.progress.authority == .listening { readPlayerState() }
            else { reconcileNarration() }
        }
    }
    @Published var unavailableSwitch: UnavailableSwitch?
    @Published var pendingListen = false
    @Published var switchingReader = false {
        didSet {
            guard switchingReader != oldValue else { return }
            refreshRemoteCommands()
            reconcileNarration()
        }
    }
    @Published var independentMode: IndependentUseMode?
    let detailsEntryIntent: UUID
    var switchIntent: UUID
    @Published private(set) var readerMounted = false
    private let narrationFollower = NarrationFollower()
    private var readerSceneActive = true
    private(set) var refreshingReaderLayout = false
    private var returnToNarrationTask: Task<Void, Never>?
    private var savedReaderUnresolvable = false
    var queuedPage: UUID?
    private var opening = false
    var entered = false
    var writingFailed = false
    private(set) var failedSwitchIntent: UUID?
    var recoveryReadBaseline: (intent: UUID, session: SessionSnapshot)?
    private let repository: LibraryRepository
    private let captureSentence: (PublicationSession, EPUBNavigatorViewController, PublicationSession.Viewport) async -> String?
    var writer: IndependentSessionWriter?
    // Test barrier for the next accepted snapshot, after native confirmation.
    func beforeNextSessionWrite(_ barrier: @escaping () async -> Void) {
        writer?.beforeNextWrite = barrier
    }
    var session: PublicationSession?
    @Published private(set) var readerPreferences: ReaderPreferences
    @Published private(set) var chapters: [ReaderChapter] = []
    private let preferencesStore: ReaderPreferencesStore
    var readerAnchor: String?
    var readerIntent = UUID()
    var explicitReaderCommand: UUID?
    @Published private(set) var savedSentenceFeedback: UUID?
    private var feedbackExpiry: Task<Void, Never>?
    private(set) var layoutRequest = UUID()
    var rawContentsAnchor: Link?
    var savedRawLocator: Locator?
    private var lastLayoutError: String?
    private var pendingRestore: String?
    private var readerSaveTask: Task<Void, Never>?
    private var readerSaveToken = UUID()
    var readerSavePending = false
    var readerCaptureFailed = false
    let player = AudioPlayer()
    private let playerPreferences: PlayerPreferencesStore
    var mappedReadLocator: (EPUBNavigatorViewController) async -> Locator? = { await $0.firstVisibleElementLocator() }
    var beforeSeekDelivery: (() async -> Void)?
    var canSampleAudio = false
    private let activationFailure = "Unable to start audio playback. Try Play again."
    private let releaseFailure = "Audio is paused, but the audio session could not be released."
    private let seekFailure = "Unable to seek. Choose a position to try again."
    private var periodicSave: Task<Void, Never>?
    private var seekTask: Task<Bool, Never>?
    private var seekToken = UUID()
    private var seekTarget: Double?
    private let nowPlaying = NowPlayingController.shared
    private var nowPlayingOwner: UUID?
    private var audioAuthor: String?
    private var generation = UUID()
    private let audioSession: ForegroundAudioSession
    private var audioSessionObservers: [NSObjectProtocol] = []
    private var playIntent: UUID?
    private var sessionAcquired = false
    var seekSucceeded = true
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
         experimental: Bool = false, preferencesStore: ReaderPreferencesStore = ReaderPreferencesStore(),
         playerPreferences: PlayerPreferencesStore = PlayerPreferencesStore(),
         audioSession: ForegroundAudioSession = .shared,
         captureSentence: @escaping (PublicationSession, EPUBNavigatorViewController, PublicationSession.Viewport) async -> String? = { await $0.firstFullyVisibleSentence(in: $1, at: $2) }) {
        let entry = UUID()
        detailsEntryIntent = entry
        switchIntent = entry
        self.id = id; self.mode = mode; self.experimental = experimental
        self.fullPlayer = mode == .listening; self.repository = repository; self.captureSentence = captureSentence
        self.playerPreferences = playerPreferences; self.audioSession = audioSession
        self.preferencesStore = preferencesStore; readerPreferences = preferencesStore.load()
    }
    func open() async {
        guard !opening, !experimental || loading else { return }
        opening = true
        defer { opening = false }
        let token = generation
        while !Self.deletingPairs.contains(handoffKey), let handoff = Self.handoffs[handoffKey] {
            let saved = await handoff.task.value
            guard generation == token, !Task.isCancelled else { return }
            if Self.handoffs[handoffKey]?.token == handoff.token { Self.handoffs.removeValue(forKey: handoffKey) }
            if !saved { message = "The previous position could not be fully saved. Check your position." }
        }
        guard !Self.deletingPairs.contains(handoffKey) else {
            loading = false
            message = "This book is being deleted. Return to the library."
            return
        }
        // Register after the previous close has removed its session.
        Self.openSessions = Self.openSessions.filter { $0.value.model != nil }
        Self.openSessions[ObjectIdentifier(self)] = OpenSession(model: self)
        closingTask = nil; closeDeadline = nil
        do {
            let record = try await repository.load(id)
            let urls = try await repository.sourceURLs(id)
            guard generation == token, !Task.isCancelled else { return }
            duration = record.duration
            let writer = IndependentSessionWriter(id: id, repository: repository, session: record.session)
            writer.onFailure = { [weak self] in
                guard let self, self.generation == token else { return }
                self.writingFailed = true
                if self.coordinator != nil {
                    self.failedSwitchIntent = self.switchIntent
                    self.invalidateSwitch()
                    self.stopTransport()
                    self.clearNowPlaying()
                    self.reconcileNarration()
                }
                self.message = "Unable to save position. Reopen this book to try again."
            }
            if mode == .reading || experimental {
                do {
                    let publication = try await PublicationSession.open(file: urls.book)
                    guard generation == token, !Task.isCancelled else { return }
                    try configureReader(publication, snapshot: record.session)
                    if experimental {
                        let loaded = try? await ProgressCoordinator.load(record: record, publication: publication, repository: repository)
                        guard generation == token, !Task.isCancelled else { return }
                        coordinator = loaded
                        if let loaded, loaded.adopted { fullPlayer = loaded.progress.authority == .listening }
                    }
                } catch {
                    if mode == .reading { throw error }
                }
            }
            guard generation == token, !Task.isCancelled else { return }
            if experimental && coordinator == nil {
                independentMode = mode
                message = "Synchronization is unavailable. Use this position independently or retry preparation in Book Details."
            }
            if mode == .listening || coordinator != nil {
                do {
                    try await configurePlayer(url: urls.audio, record: record, token: token)
                } catch {
                    guard mode == .reading, navigator != nil else { throw error }
                    coordinator = nil
                    independentMode = .reading
                    fullPlayer = false
                    message = "Audio is unavailable. You can still read this book independently."
                }
            }
            guard generation == token, !Task.isCancelled else { return }
            self.writer = writer
            if coordinator == nil { writer.opened(mode) }
            loading = false
            reconcileNarration()
        } catch {
            guard generation == token, !Task.isCancelled else { return }
            readerIntent = UUID()
            pendingRestore = nil
            if let navigator { session?.detach(from: navigator) }
            navigator = nil
            session = nil
            coordinator = nil
            fullPlayer = mode == .listening
            loading = false; message = mode == .reading ? "Unable to open this book." : "Unable to open this audiobook. Return to the library and import a playable MP3 or M4B."
        }
    }
    private func configurePlayer(url: URL, record: LibraryRecord, token: UUID) async throws {
        player.onFailure = { [weak self] in
            guard let self, self.generation == token else { return }
            self.playbackFailed()
        }
        let speed = playerPreferences.loadRate()
        try await player.open(url: url, mimeType: record.audioFormat == .mp3 ? "audio/mpeg" : "audio/mp4",
                              durationLimit: record.duration, initialTime: record.session.audioTime ?? 0, rate: speed)
        guard generation == token, !Task.isCancelled else { return }
        guard player.position != nil else { throw AudioPlayer.Failure.unavailable }
        audioTitle = record.title
        audioAuthor = record.author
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
        audioSessionObservers = ForegroundAudioSession.observeSystemPauses { [weak self] in
            guard let self, self.generation == token else { return }
            if self.playIntent != nil || self.pendingListen { self.pause() }
            // Discard remote starts admitted before the safety pause settled.
            if let owner = self.nowPlayingOwner { self.nowPlaying.invalidateQueuedCommands(for: owner) }
        }
    }

    private func configureReader(_ session: PublicationSession, snapshot: SessionSnapshot) throws {
        var initial: Locator?
        if let data = snapshot.readerLocator, let string = String(data: data, encoding: .utf8),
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
        savedRawLocator = initial
        chapters = ReaderChapter.contents(session.publication.manifest.tableOfContents)
        let style = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.traitCollection.userInterfaceStyle ?? .light
        let navigator = try session.makeNavigator(initialLocation: initial, preferences: readerPreferences.epub(for: style),
            editingActions: EditingAction.defaultActions + [ReaderHostController.continueAction])
        pendingRestore = snapshot.sourceAnchor.flatMap { id in session.sentences.contains(where: { $0.id == id }) ? id : nil }
        readerAnchor = pendingRestore
        savedReaderUnresolvable = pendingRestore == nil && initial == nil && (snapshot.sourceAnchor != nil || snapshot.readerLocator != nil)
        session.onUserBrowse = { [weak self] in
            self?.readerInputBegan()
            self?.dismissSavedSentenceFeedback()
            self?.readerIntent = UUID(); self?.explicitReaderCommand = nil; self?.pendingRestore = nil
        }
        if experimental {
            session.awaitUserNavigation = { [weak self] in
                guard let self else { return false }
                return await self.narrationFollower.waitForNavigationSettlement()
            }
        }
        session.onUserPageTurn = { [weak self] locator in self?.save(locator) }
        session.onUserSettled = { [weak self] in self?.save() }
        session.onUserMoveUnresolved = { [weak self] in self?.readerCaptureFailed = true }
        self.session = session; self.navigator = navigator
    }

    private typealias ReaderPosition = (data: Data, chapter: String?, progression: Double?)

    func chapterTitle(for resource: String) -> String? {
        func title(in links: [Link]) -> String? {
            for link in links {
                if link.href.split(separator: "#", maxSplits: 1).first.map(String.init) == resource,
                   let title = link.title, !title.isEmpty, title.utf8.count <= 512 { return title }
                if let nested = title(in: link.children) { return nested }
            }
            return nil
        }
        return session.flatMap { title(in: $0.publication.manifest.tableOfContents) }
    }

    private func saveRawPosition(_ locator: Locator, anchor: String? = nil, chapterTitle: String? = nil) -> ReaderPosition? {
        guard let string = try? locator.jsonString(), let data = string.data(using: .utf8) else { return nil }
        // The precise element locator deliberately has no chapter or total
        // progression. Read display metadata from Readium's current location,
        // only when it describes the same publication resource.
        let current = navigator?.currentLocation.flatMap { $0.href.string == locator.href.string ? $0 : nil }
        let progression = current?.locations.totalProgression.flatMap { $0.isFinite && (0...1).contains($0) ? $0 : nil }
        let foundTitle = chapterTitle ?? current?.title ?? self.chapterTitle(for: locator.href.string)
        let chapter = foundTitle.flatMap { !$0.isEmpty && $0.utf8.count <= 512 ? $0 : nil }
        guard data.count <= 262_144 else { message = "Unable to save this reading position."; return nil }
        storeReaderPosition(data, chapter: chapter, progression: progression, anchor: anchor)
        savedReaderUnresolvable = false
        readerAnchor = anchor; rawContentsAnchor = nil; savedRawLocator = locator
        return (data, chapter, progression)
    }

    func storeVerifiedRead(_ anchor: String, retaining time: Double?, locator: Locator?, href: String,
                           recovering intent: UUID? = nil, ownsReader: () -> Bool = { true }) async -> Bool {
        guard var state = coordinator, let writer else { return false }
        state.handle(time.map { .read(pausedTime: $0) } ?? .readerSelection(anchor))
        let resource = AnyURL(string: href)
        let matchingLocator = locator.flatMap { $0.href == resource ? $0 : nil }
        let data = matchingLocator.flatMap { try? $0.jsonString() }.map { Data($0.utf8) }
            .flatMap { $0.count <= 262_144 ? $0 : nil }
        let location = data == nil ? nil : navigator?.currentLocation.flatMap { $0.href == resource ? $0 : nil }
        let chapter = location?.title.flatMap { !$0.isEmpty && $0.utf8.count <= 512 ? $0 : nil }
        let progression = location?.locations.totalProgression.flatMap { (0...1).contains($0) ? $0 : nil }
        func apply() {
            coordinator = state
            reconcileNarration()
            readerCaptureFailed = false
            savedReaderUnresolvable = false
            readerAnchor = anchor
            rawContentsAnchor = nil
            savedRawLocator = data == nil ? nil : matchingLocator
        }
        if let intent { recoveryReadBaseline = (intent, writer.session) }
        else { apply() }
        defer {
            if let intent, recoveryReadBaseline?.intent == intent { recoveryReadBaseline = nil }
        }
        writer.enqueue {
            state.write(to: &$0)
            $0.readerLocator = data
            $0.readerChapter = chapter
            $0.readerProgression = progression
        }
        guard await writer.flush() else { return false }
        if intent != nil {
            guard ownsReader() else { return false }
            apply()
        }
        return true
    }

    private func save(_ locator: Locator? = nil, chapter: (target: PublicationSession.ChapterTarget, link: Link)? = nil) {
        guard let session, let navigator, let confirmed = chapter?.target.viewport ?? session.confirmedViewport else { return }
        if coordinator?.progress.authority == .listening {
            coordinator?.handle(.browse)
            reconcileNarration()
            return
        }
        cancelReaderSave()
        // A verified move supersedes the previous exact resume even while WebKit resolves its sentence.
        if coordinator?.adopted == true {
            coordinator?.handle(.readerUnresolved)
            readerAnchor = nil
            if chapter == nil && locator == nil { persistProgress() }
        }
        // Explicit page controls already have the locator, so persist it immediately.
        let knownPosition = (chapter?.target.locator ?? locator).flatMap { saveRawPosition($0, chapterTitle: chapter?.link.title) }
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
                                self.storeReaderPosition(position.data, chapter: position.chapter,
                                                         progression: position.progression, anchor: anchor)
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
    func supersedeReaderWorkForAudioSeek() {
        if queuedPage != nil || explicitReaderCommand != nil || session?.hasPendingUserMove == true {
            readerIntent = UUID()
            queuedPage = nil
            explicitReaderCommand = nil
            session?.cancelNavigation()
        }
        if readerSavePending { cancelReaderSave() }
        readerCaptureFailed = false
    }

    func restore() async {
        guard let session, let navigator else { return }
        guard !experimental || !readerMounted else { return }
        defer {
            readerMounted = true
            reconcileNarration()
        }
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
                if !savedReaderUnresolvable { readerAnchor = initial }
            }
        } catch is CancellationError {} catch {
            if token == readerIntent {
                message = "Unable to restore the saved passage."
                if experimental { readerCaptureFailed = true }
            }
        }
    }

    func setReaderPreferences(_ preferences: ReaderPreferences) async {
        guard preferences.isSupported else { return }
        await refreshReaderLayout(preferences: preferences)
    }

    func refreshReaderLayout(preferences requested: ReaderPreferences? = nil) async {
        guard let session, let navigator, closingTask == nil else { return }
        dismissSavedSentenceFeedback()
        unavailableSwitch = nil
        let layout = UUID(), user = readerIntent
        layoutRequest = layout
        refreshingReaderLayout = true
        reconcileNarration()
        defer {
            if layoutRequest == layout {
                refreshingReaderLayout = false
                reconcileNarration()
            }
        }
        func current() -> Bool {
            layoutRequest == layout && readerIntent == user && closingTask == nil && !Task.isCancelled
        }
        func failure(_ text: String) { lastLayoutError = text; message = text }
        let deadline = ContinuousClock.now + .seconds(3)
        while hasPendingReaderMove || recoveryReadBaseline != nil {
            guard current() else { return }
            guard ContinuousClock.now < deadline else { failure("Unable to change layout while saving this page."); return }
            try? await Task.sleep(for: .milliseconds(40))
        }
        guard current(), await narrationFollower.waitForNavigationSettlement(), current() else { return }
        let listening = coordinator?.progress.authority == .listening
        var anchor = listening ? nil : readerAnchor
        let raw = listening ? nil : rawContentsAnchor
        if anchor == nil, raw == nil { anchor = await session.firstFullyVisibleSentence(in: navigator) }
        guard current() else { return }
        if !listening && !savedReaderUnresolvable { readerAnchor = anchor }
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
        readerInputBegan()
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
                    guard await narrationFollower.waitForNavigationSettlement() else {
                        throw PublicationSessionError.unresolvedSource("narration-transition")
                    }
                    guard readerIntent == token, !Task.isCancelled else { return }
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
                    guard let selected = await session.selectedPosition(in: navigator, feedbackToken: token, awaitNavigationSettlement: {
                        guard self.coordinator?.progress.authority == .listening else { return true }
                        return await self.narrationFollower.waitForNavigationSettlement()
                    }) else {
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
        readerInputBegan()
        dismissSavedSentenceFeedback()
        readerIntent = UUID(); explicitReaderCommand = nil; pendingRestore = nil
        let token = UUID(), user = readerIntent
        queuedPage = token
        return Task {
            defer { if queuedPage == token { queuedPage = nil } }
            guard await narrationFollower.waitForNavigationSettlement(),
                  readerIntent == user, queuedPage == token, !Task.isCancelled else { return false }
            return await session.turnPage(forward: forward, in: navigator)
        }
    }
    var canTogglePlayback: Bool { !seeking || playing || startingPlayback || pendingListen }

    func togglePlayback() {
        guard audioReady, closingTask == nil, canTogglePlayback else { return }
        if playIntent != nil || pendingListen { pause(); return }
        if coordinator != nil { requestListen(expand: false); return }
        startTransport()
    }

    func startTransport() {
        guard !seeking, canSampleAudio else { return }
        if playIntent != nil { startPlaybackIfReady(); return }
        if nowPlayingOwner == nil || nowPlayingOwner != nowPlaying.owner {
            nowPlayingOwner = nowPlaying.claim { [weak self] action in self?.handleRemoteCommand(action) ?? false }
        }
        let intent = UUID()
        playIntent = intent; startingPlayback = true
        let acquisition = audioSession.acquire(for: intent) { [weak self] in
            self?.pause()
            self?.clearNowPlaying()
        }
        if time >= duration - 0.05 && coordinator == nil { seekAudio(to: 0) }
        Task { [weak self] in
            let acquired = await acquisition.value
            guard let self, self.playIntent == intent else { return }
            guard acquired else {
                self.pause()
                self.clearNowPlaying()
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
        guard player.playing else { return }
        publishNowPlaying()
        guard periodicSave == nil else { return }
        periodicSave = Task { [weak self] in
            let clock = ContinuousClock()
            var deadline = clock.now + .seconds(4)
            while !Task.isCancelled {
                do { try await clock.sleep(until: deadline) } catch { return }
                guard let self, self.playIntent != nil, !Task.isCancelled else { return }
                if self.playing && !self.seeking { self.saveAudio() }
                deadline += .seconds(4)
                if deadline < clock.now { deadline = clock.now + .seconds(4) }
            }
        }
    }

    func pause() {
        invalidateSwitch()
        stopTransport()
        if coordinator?.adopted == true {
            if let value = confirmedTime {
                coordinator?.handle(.pause(actualTime: value))
                persistProgress()
            }
        } else if coordinator == nil {
            if audioReady, seeking || !canSampleAudio { writer?.audioPosition(time) }
            else { saveAudio() }
        }
        reconcileNarration()
    }

    var showsReturnToNarration: Bool {
        coordinator?.progress.authority == .listening && coordinator?.progress.following == false
    }

    private var canResumeNarration: Bool {
        showsReturnToNarration && readerMounted && readerSceneActive && !fullPlayer && !switchingReader &&
        !seeking && canSampleAudio && seekSucceeded && closeDeadline == nil && !writingFailed &&
        coordinator?.progress.snapshot.pendingSeekTarget == nil
    }

    var canReturnToNarration: Bool {
        canResumeNarration && coordinator?.progress.mappedSentence != nil
    }

    var hasPendingReaderMove: Bool {
        queuedPage != nil || explicitReaderCommand != nil || session?.hasPendingUserMove == true || readerSavePending
    }

    func waitForNarrationSettlement() async -> Bool {
        await narrationFollower.waitForNavigationSettlement()
    }

    func isCurrentAlignment(_ generation: UUID) async -> Bool {
        guard let writer, await writer.flush(), let record = try? await repository.load(id) else { return false }
        return ProgressCoordinator.eligible(record) && record.map?.generation == generation &&
            record.session.eventRevision == writer.session.eventRevision
    }

    func returnToNarration() {
        guard canReturnToNarration, returnToNarrationTask == nil else { return }
        let reader = readerIntent, transport = switchIntent, layout = layoutRequest
        returnToNarrationTask = Task { [weak self] in
            guard let self else { return }
            defer { self.returnToNarrationTask = nil }
            @MainActor func current() -> Bool {
                self.canResumeNarration && self.readerIntent == reader && self.switchIntent == transport &&
                self.layoutRequest == layout && !Task.isCancelled
            }
            let deadline = ContinuousClock.now + .seconds(3)
            while self.hasPendingReaderMove || self.refreshingReaderLayout {
                guard current(), ContinuousClock.now < deadline else { return }
                do { try await Task.sleep(for: .milliseconds(30)) } catch { return }
            }
            guard current(), let position = self.player.position else { return }
            self.time = position
            self.coordinator?.handle(.audioPosition(position))
            self.coordinator?.handle(.returnToNarration)
            self.reconcileNarration()
        }
    }

    func setSceneActive(_ active: Bool) {
        setReaderSceneActive(active)
        if active { publishNowPlaying() }
        else if playing && !seeking { saveAudio() }
    }

    func setReaderSceneActive(_ active: Bool) {
        guard active != readerSceneActive else { return }
        readerSceneActive = active
        if active { readPlayerState() }
        else { reconcileNarration() }
    }

    func reconcileNarration() {
        guard experimental, let session, let navigator else { return }
        var sentence: String?
        if !loading, readerMounted, readerSceneActive, !fullPlayer, !switchingReader, !refreshingReaderLayout,
           closeDeadline == nil, !writingFailed, canSampleAudio, seekSucceeded, !seeking,
           let coordinator, coordinator.adopted, coordinator.progress.authority == .listening,
           coordinator.progress.following, coordinator.progress.snapshot.pendingSeekTarget == nil {
            sentence = coordinator.progress.mappedSentence
        } else { sentence = nil }
        // Keep Return available after a settled paused render fails. Playing narration
        // can continue to the next admitted sentence without retrying the failed ID per tick.
        if let selected = sentence, !playing && narrationFollower.failedSentence == selected {
            coordinator?.handle(.browse)
            sentence = nil
        }
        narrationFollower.display(sentence, in: session, navigator: navigator) { [weak self] in
            self?.reconcileNarration()
        }
    }

    var confirmedTime: Double? {
        guard audioReady else { return nil }
        return canSampleAudio && !seeking ? player.position : time
    }

    func stopTransport() {
        let intent = playIntent
        playIntent = nil; sessionAcquired = false; startingPlayback = false
        periodicSave?.cancel(); periodicSave = nil
        player.pause(); playing = false
        publishNowPlaying()
        if let intent, let release = audioSession.release(intent) {
            let token = generation
            Task { [weak self] in
                guard !(await release.value), let self, self.generation == token, self.playIntent == nil,
                      self.audioReady, self.closingTask == nil, self.message == nil else { return }
                self.message = self.releaseFailure
            }
        }
    }

    private func saveAudio() {
        guard audioReady, canSampleAudio, !seeking, let value = player.position else { return }
        time = value
        if let coordinator {
            if coordinator.adopted && coordinator.progress.authority == .listening {
                self.coordinator?.handle(.audioPosition(value))
                persistProgress()
            }
        } else { writer?.audioPosition(value) }
        reconcileNarration()
    }

    private func readPlayerState() {
        playing = player.playing
        playbackRate = player.rate
        audioChapters = player.chapters
        loadingChapters = player.loadingChapters
        chaptersUnavailable = player.chaptersUnavailable
        if canSampleAudio, !seeking, let value = player.position {
            time = value
            if coordinator?.adopted == true && coordinator?.progress.authority == .listening {
                coordinator?.handle(.audioPosition(value))
            }
        }
        reconcileNarration()
    }

    private func updateRateNotice(preferred: Double) {
        rateNotice = preferred == player.rate ? nil : "This speed is unavailable for this audiobook. Using 1×."
    }

    func setPlaybackRate(_ rate: Double) {
        guard audioReady, closingTask == nil, AudioPlayer.rates.contains(rate) else { return }
        playerPreferences.save(rate: rate)
        player.setRate(rate)
        updateRateNotice(preferred: rate)
        publishNowPlaying()
    }

    @discardableResult func skipAudio(_ seconds: Double) -> Task<Bool, Never>? {
        seekAudio(to: (seekTarget ?? (canSampleAudio ? player.position : nil) ?? time) + seconds)
    }

    @discardableResult func seekAudio(to seconds: Double) -> Task<Bool, Never>? {
        guard seconds.isFinite, audioReady, closingTask == nil else { return nil }
        let target = min(duration, max(0, seconds))
        if coordinator != nil { return requestAudioSeek(to: target) }
        return beginNativeSeek(to: target)
    }

    @discardableResult func beginNativeSeek(to target: Double, revision: UInt64? = nil) -> Task<Bool, Never> {
        let token = UUID(), intent = switchIntent
        if canSampleAudio, let baseline = player.position { time = baseline }
        seekToken = token; seekTarget = target; seeking = true; canSampleAudio = false; seekSucceeded = false
        publishNowPlaying()
        reconcileNarration()
        let nativeSeek = player.beginSeek(to: target)
        seekTask?.cancel()
        let task = Task { [self] in
            let completed = await nativeSeek.value
            await beforeSeekDelivery?()
            guard seekToken == token, closeDeadline.map({ ContinuousClock.now < $0 }) ?? true else { return false }
            seeking = false; seekTarget = nil
            guard completed, !Task.isCancelled, let value = player.position, let writer else {
                if let revision {
                    coordinator?.handle(.seekCompleted(revision: revision, success: false, actualTime: time))
                    persistProgress()
                    stopTransport()
                    pendingListen = false
                } else { pause() }
                message = seekFailure
                return false
            }
            if message == seekFailure { message = nil }
            canSampleAudio = true; seekSucceeded = true; time = value
            publishNowPlaying()
            if let revision {
                let effects = coordinator?.handle(.seekCompleted(revision: revision, success: true, actualTime: value)) ?? []
                if coordinator?.progress.revision != revision { coordinator?.handle(.audioPosition(value)) }
                reconcileNarration()
                persistProgress()
                let saved = await writer.flush()
                guard saved, intent == switchIntent, seekToken == token, closingTask == nil, !writingFailed else { return saved }
                pendingListen = false
                if effects.contains(.play) { startTransport() }
                return saved
            }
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
        if coordinator != nil {
            invalidateSwitch()
            stopTransport()
            if let revision = coordinator?.progress.revision {
                coordinator?.handle(.seekCompleted(revision: revision, success: false, actualTime: time))
                persistProgress()
            }
        } else { pause() }
        audioReady = false
        clearNowPlaying()
        reconcileNarration()
        message = "Playback failed. Reopen the audiobook or import a playable copy."
    }

    private func publishNowPlaying() {
        guard let owner = nowPlayingOwner, let elapsed = confirmedTime else { return }
        refreshRemoteCommands()
        nowPlaying.publish(for: owner, title: audioTitle, author: audioAuthor, duration: duration,
                           elapsed: elapsed, rate: player.playing && !seeking ? player.rate : 0)
    }

    private func clearNowPlaying() {
        if let owner = nowPlayingOwner { nowPlaying.clear(for: owner) }
        nowPlayingOwner = nil
    }

    private var canHandleRemoteCommands: Bool {
        guard audioReady, closeDeadline == nil, !switchingReader else { return false }
        if let coordinator {
            return coordinator.adopted && coordinator.progress.authority == .listening && !writingFailed
        }
        return (independentMode ?? mode) == .listening
    }

    private func refreshRemoteCommands() {
        guard let owner = nowPlayingOwner else { return }
        nowPlaying.setAvailability(for: owner, controls: canHandleRemoteCommands, playToggle: canTogglePlayback)
    }

    private func handleRemoteCommand(_ action: NowPlayingController.Action) -> Bool {
        guard canHandleRemoteCommands else { return false }
        switch action {
        case .play:
            guard canTogglePlayback else { return false }
            if playIntent == nil && !pendingListen { togglePlayback() }
        case .pause:
            if playIntent != nil || pendingListen { pause() }
        case .toggle:
            guard canTogglePlayback else { return false }
            togglePlayback()
        case .skip(let seconds):
            return skipAudio(seconds) != nil
        case .seek(let seconds):
            return seekAudio(to: seconds) != nil
        case .rate(let rate):
            guard AudioPlayer.rates.contains(rate) else { return false }
            setPlaybackRate(rate)
        }
        return true
    }

    static func deletePair(_ id: UUID, in repository: LibraryRepository,
                           remove: () async throws -> Void) async throws {
        let key = HandoffKey(repository: ObjectIdentifier(repository), id: id)
        guard deletingPairs.insert(key).inserted else { throw LibraryError.staleRevision }
        defer { deletingPairs.remove(key) }
        for model in openSessions.values.compactMap(\.model) where model.handoffKey == key {
            model.stopForDeletion()
        }
        do {
            try await remove()
        } catch LibraryError.deletionCleanupPending {
            handoffs.removeValue(forKey: key)
            throw LibraryError.deletionCleanupPending
        }
        // The repository rejects any remaining writes to the retired record.
        handoffs.removeValue(forKey: key)
    }

    private func stopForDeletion() {
        beginClose()
        // Normal close lets confirmed native work finish. Deletion retires it now,
        // including an already-closing session with a pending seek.
        generation = UUID()
        seekToken = UUID(); seekTask?.cancel(); seekTask = nil
        seeking = false; seekTarget = nil; canSampleAudio = false
        player.stop(); audioReady = false
        readerIntent = UUID(); explicitReaderCommand = nil
        cancelReaderSave()
        session?.beginClosing(preservingExplicitCommand: false)
        session?.cancelNavigation()
    }

    // Called synchronously by onDisappear, before another destination can open.
    @discardableResult func beginClose() -> Task<Bool, Never> {
        if let closingTask { return closingTask }
        let deadline = ContinuousClock.now + .seconds(3)
        closeDeadline = deadline
        reconcileNarration()
        dismissSavedSentenceFeedback()
        let key = handoffKey, token = UUID(), previous = Self.handoffs[key]?.task
        generation = UUID(); layoutRequest = UUID()
        if explicitReaderCommand == nil { readerIntent = UUID() }
        session?.beginClosing(preservingExplicitCommand: explicitReaderCommand != nil)
        if coordinator?.progress.snapshot.pendingSeekTarget != nil {
            invalidateSwitch()
            stopTransport()
            persistProgress()
        } else { pause() }
        clearNowPlaying()
        audioSessionObservers.forEach(NotificationCenter.default.removeObserver)
        audioSessionObservers.removeAll()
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
            session?.onUserMoveUnresolved = nil; session?.awaitUserNavigation = nil
            cancelReaderSave(); pendingRestore = nil
            navigator = nil; session = nil
            Self.openSessions.removeValue(forKey: ObjectIdentifier(self))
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
