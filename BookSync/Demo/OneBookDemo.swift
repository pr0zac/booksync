#if DEBUG
import AVFoundation
import BookSyncAlignment
import ReadiumNavigator
import SwiftUI

@MainActor
final class DemoPlayer {
    let player: AVPlayer
    var onTick: (() -> Void)?
    var onStop: ((String?) -> Void)?
    private var timeObserver: Any?
    private var observers: [NSObjectProtocol] = []
    private var status: NSKeyValueObservation?
    private let activateSession: () throws -> Void
    private let deactivateSession: () -> Void
    private var ownsSession = false

    init(url: URL, activateSession: @escaping () throws -> Void = {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback)
        try session.setActive(true)
    }, deactivateSession: @escaping () -> Void = {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }) {
        self.activateSession = activateSession
        self.deactivateSession = deactivateSession
        let item = AVPlayerItem(url: url)
        player = AVPlayer(playerItem: item)
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main) { [weak self] _ in
            Task { @MainActor in self?.onTick?() }
        }
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.onStop?("End of audiobook") }
        })
        observers.append(center.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.player.pause(); self?.onStop?("Audio playback failed") }
        })
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt, raw == AVAudioSession.InterruptionType.began.rawValue else { return }
            Task { @MainActor in self?.player.pause(); self?.onStop?("Playback interrupted") }
        })
        observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt, raw == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
            Task { @MainActor in self?.player.pause(); self?.onStop?("Audio output disconnected") }
        })
        status = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            Task { @MainActor in self?.player.pause(); self?.onStop?("Unable to play audiobook") }
        }
    }
    var time: Double { let t = player.currentTime().seconds; return t.isFinite && t >= 0 ? t : 0 }
    var playing: Bool { player.rate != 0 }
    func play() throws {
        try activateSession()
        ownsSession = true
        player.play()
    }
    func seek(_ time: Double) async -> Bool {
        await player.seek(to: CMTime(seconds: time, preferredTimescale: 60000), toleranceBefore: .zero, toleranceAfter: .zero)
    }
    func close() {
        player.pause(); player.currentItem?.cancelPendingSeeks()
        if let timeObserver { player.removeTimeObserver(timeObserver); self.timeObserver = nil }
        observers.forEach(NotificationCenter.default.removeObserver); observers.removeAll(); status = nil
        player.replaceCurrentItem(with: nil)
        if ownsSession { deactivateSession(); ownsSession = false }
    }
}

@MainActor
final class OneBookDemoModel: ObservableObject {
    @Published var loading = true
    @Published var message = "Preparing the saved Alice alignment…"
    @Published var navigator: EPUBNavigatorViewController?
    @Published var playing = false
    @Published var time = 0.0
    @Published var authority: SyncAuthority = .reading
    @Published var following = true
    @Published var mapped = false
    @Published var seeking = false
    @Published var resolvingPage = false
    private var pendingSeekRevision: UInt64?
    private var seekTask: Task<Void, Never>?
    private var book: LoadedDemoBook?
    private var progress: SyncProgress?
    private var audio: DemoPlayer?
    private var displayTask: Task<Void, Never>?
    private var displayGeneration: UInt64 = 0
    private var userTask: Task<Void, Never>?
    private var userGeneration: UInt64 = 0
    private var loadTask: Task<Void, Never>?
    var readerSentence: String? { progress?.readerSentence }
    var actualAudioTime: Double { audio?.time ?? 0 }
    var readerTarget: Double? { readerSentence.flatMap { book?.map.time(for: $0) } }
    var alignmentMap: AlignmentMap? { book?.map }
    var publicationSession: PublicationSession? { book?.session }

    func load() {
        guard loadTask == nil else { return }
        loadTask = Task { [self] in
            do {
                let book = try await DemoBookLoader.loadAlice()
                try Task.checkCancellation()
                let navigator = try book.session.makeNavigator()
                let audio = DemoPlayer(url: book.audioURL)
                self.book = book; self.navigator = navigator; self.audio = audio
                self.progress = SyncProgress(map: book.map)
                audio.onTick = { [weak self] in self?.tick() }
                audio.onStop = { [weak self] reason in self?.pause(reason: reason) }
                book.session.onUserBrowse = { [weak self] in self?.browse() }
                book.session.onUserSettled = { [weak self] in self?.settled() }
                book.session.onUserMoveCancelled = { [weak self] in self?.resolvingPage = false }
                book.session.onUserMoveUnresolved = { [weak self] in
                    guard let self else { return }
                    self.resolvingPage = false
                    if self.authority == .reading {
                        self.send(.readerUnresolved)
                        self.message = "Could not resolve the new reading position."
                    }
                }
                loading = false; message = "Choose a mapped passage to begin listening."
            } catch is CancellationError { } catch {
                loading = false; message = "Could not open the demo: \(error.localizedDescription)"
            }
        }
    }
    func close() {
        loadTask?.cancel(); userTask?.cancel(); cancelSeek(); invalidateDisplay()
        if let navigator { book?.session.detach(from: navigator) }
        audio?.close(); audio = nil
    }
    private func invalidateDisplay() {
        displayGeneration &+= 1; displayTask?.cancel(); book?.session.cancelNavigation()
    }
    private func cancelSeek() {
        seekTask?.cancel(); seekTask = nil
        audio?.player.currentItem?.cancelPendingSeeks()
        pendingSeekRevision = nil; seeking = false
    }
    private func cancelUserResolution() {
        userTask?.cancel(); userTask = nil; userGeneration &+= 1; resolvingPage = false
    }
    private func send(_ event: SyncEvent) {
        guard var p = progress else { return }
        let effects = p.handle(event); progress = p
        authority = p.authority; following = p.following; mapped = p.mappedSentence != nil
        for effect in effects { execute(effect, revision: p.revision) }
    }
    private func execute(_ effect: SyncEffect, revision: UInt64) {
        switch effect {
        case .pause: audio?.player.pause(); playing = false
        case .play:
            guard let audio else { return }
            do { try audio.play(); playing = true }
            catch { audio.player.pause(); playing = false; message = "Could not activate audio playback. Try again." }
        case .seek(let target, let revision):
            cancelSeek(); invalidateDisplay(); audio?.player.pause(); playing = false
            seeking = true; pendingSeekRevision = revision
            seekTask = Task { [weak self] in
                guard let self, let audio = self.audio, !Task.isCancelled,
                      self.pendingSeekRevision == revision, self.progress?.revision == revision else { return }
                let ok = await audio.seek(target)
                guard !Task.isCancelled, self.pendingSeekRevision == revision,
                      self.progress?.revision == revision else { return }
                self.pendingSeekRevision = nil; self.seeking = false; self.seekTask = nil
                self.send(.seekCompleted(revision: revision, success: ok, actualTime: audio.time))
            }
        case .highlight(let sentence): display(sentence, follow: false, revision: revision)
        case .navigate(let sentence): display(sentence, follow: true, revision: revision)
        case .clearHighlight:
            invalidateDisplay()
            if let session = book?.session, let navigator {
                let generation = displayGeneration
                displayTask = Task { [weak self] in
                    let current = { [weak self] in
                        guard let self else { return false }
                        return self.displayGeneration == generation && self.progress?.revision == revision
                    }
                    guard !Task.isCancelled, current() else { return }
                    await session.clearHighlight(in: navigator, whileCurrent: current)
                }
            }
        case .unavailable: message = "Synchronization is unavailable at this position. Choose a mapped passage."
        case .seekFailed: message = "Audio seek failed. Try again."
        }
    }
    private func display(_ sentence: String, follow: Bool, revision: UInt64) {
        guard let session = book?.session, let navigator else { return }
        invalidateDisplay(); let generation = displayGeneration
        displayTask = Task { [weak self] in
            let current = { [weak self] in
                guard let self, let p = self.progress, self.displayGeneration == generation,
                      p.revision == revision, (!follow || p.authority == .reading || p.following) else { return false }
                return p.authority == .reading ? p.readerSentence == sentence : p.mappedSentence == sentence
            }
            guard !Task.isCancelled, current(), let self else { return }
            do {
                try await session.highlight(sentence, in: navigator, following: follow, whileCurrent: current)
                guard !Task.isCancelled, current() else { return }
            } catch is CancellationError { } catch {
                guard !Task.isCancelled, current() else { return }
                let cleared = await session.clearHighlight(in: navigator, whileCurrent: current)
                if cleared, current(), follow { self.message = "Could not resolve the current sentence in the reader." }
            }
        }
    }
    private func tick() {
        guard let audio else { return }
        time = audio.time; playing = audio.playing
        send(.audioPosition(time))
    }
    func pause(reason: String? = nil) {
        guard let audio else { return }
        if authority == .listening { cancelUserResolution() }
        audio.player.pause(); cancelSeek(); playing = false; time = audio.time
        send(.pause(actualTime: time)); if let reason { message = reason }
    }
    func playPause() {
        guard !resolvingPage, let audio else { return }
        if playing { pause() }
        else if authority == .listening { send(.listen) }
        else { send(.listen) }
        time = audio.time
    }
    func read() {
        guard let audio else { return }
        userTask?.cancel(); userGeneration &+= 1; resolvingPage = false; audio.player.pause(); cancelSeek(); time = audio.time; invalidateDisplay(); send(.read(pausedTime: time))
    }
    func skip(_ delta: Double) {
        guard let audio, let book else { return }
        let target = min(max(0, audio.time + delta), book.map.provenance.audioDuration)
        seek(to: target)
    }
    func seek(to target: Double) {
        guard let audio else { return }
        if let progress, let book, progress.authority == .listening,
           target.isFinite, target >= 0, target <= book.map.provenance.audioDuration {
            cancelUserResolution()
        }
        send(.audioSeek(time: target, resumePlaying: audio.playing))
    }
    func browse() {
        userTask?.cancel(); userGeneration &+= 1
        if authority == .reading { resolvingPage = true }
        invalidateDisplay(); send(.browse)
    }
    func settled() {
        if let p = progress, p.authority == .listening {
            if let sentence = p.mappedSentence { display(sentence, follow: false, revision: p.revision) }
            else { execute(.clearHighlight, revision: p.revision) }
            return
        }
        guard authority == .reading, let session = book?.session, let navigator else { return }
        userTask?.cancel()
        let generation = userGeneration
        userTask = Task { [weak self] in
            let first = await session.firstFullyVisibleSentence(in: navigator)
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled, let self, self.authority == .reading, self.userGeneration == generation else { return }
            let second = await session.firstFullyVisibleSentence(in: navigator)
            guard !Task.isCancelled, self.authority == .reading, self.userGeneration == generation else { return }
            self.resolvingPage = false
            if let first, first == second { self.send(.readerSelection(first)); self.message = "Reading position selected." }
            else { self.send(.readerUnresolved); self.message = "No fully visible sentence on this page." }
        }
    }
    func page(_ forward: Bool) {
        guard let session = book?.session, let navigator else { return }
        browse(); userTask?.cancel()
        let generation = userGeneration
        userTask = Task { [weak self] in
            let moved = await session.turnPage(forward: forward, in: navigator)
            guard !Task.isCancelled, let self, self.userGeneration == generation else { return }
            if moved { self.settled() } else { self.resolvingPage = false }
        }
    }
    func firstMapped() {
        guard let id = book?.map.sentences.first?.sentenceID else { return }
        userTask?.cancel(); userGeneration &+= 1; resolvingPage = false; cancelSeek(); invalidateDisplay(); send(.readerSelection(id)); message = "First mapped passage selected."
        if let p = progress { display(id, follow: true, revision: p.revision) }
    }
    func chooseVisible() {
        guard let session = book?.session, let navigator else { return }
        browse(); resolvingPage = true; let generation = userGeneration
        userTask = Task { [weak self] in
            let id = await session.firstFullyVisibleSentence(in: navigator)
            try? await Task.sleep(for: .milliseconds(150))
            let confirmed = await session.firstFullyVisibleSentence(in: navigator)
            guard !Task.isCancelled, let self, self.userGeneration == generation else { return }
            self.resolvingPage = false
            self.cancelSeek()
            if let id, id == confirmed { self.invalidateDisplay(); self.send(.readerSelection(id)); self.message = "Reading position selected." }
            else { self.send(.readerUnresolved); self.message = "No fully visible sentence on this page." }
        }
    }
    func returnToNarration() {
        tick()
        if let progress, progress.authority == .listening, !seeking, progress.mappedSentence != nil {
            cancelUserResolution()
        }
        send(.returnToNarration)
    }
}

struct DemoNavigator: UIViewControllerRepresentable {
    let navigator: EPUBNavigatorViewController
    func makeUIViewController(context: Context) -> EPUBNavigatorViewController { navigator }
    func updateUIViewController(_ controller: EPUBNavigatorViewController, context: Context) { }
}

struct OneBookDemoView: View {
    @StateObject private var model: OneBookDemoModel
    init(model: OneBookDemoModel = OneBookDemoModel()) {
        _model = StateObject(wrappedValue: model)
    }
    var body: some View {
        VStack(spacing: 8) {
            Text("Experimental alignment").font(.headline)
            Text(model.message).font(.caption).multilineTextAlignment(.center)
            if model.loading { ProgressView() }
            if let navigator = model.navigator {
                DemoNavigator(navigator: navigator).frame(maxWidth: .infinity, maxHeight: .infinity)
                Text(model.mapped ? "Mapped passage" : "No mapped passage at current position").font(.caption)
                HStack {
                    Button("Previous") { model.page(false) }
                    Button("Next") { model.page(true) }
                    Button("Choose sentence") { model.chooseVisible() }
                }
                HStack {
                    Button("−15s") { model.skip(-15) }.disabled(model.seeking)
                    Button(model.seeking ? "Seeking…" : (model.playing ? "Pause" : "Play / Listen")) { model.playPause() }.disabled(model.seeking || model.resolvingPage)
                    Button("+15s") { model.skip(15) }.disabled(model.seeking)
                    Button("Read") { model.read() }
                }
                HStack {
                    Button("First mapped passage") { model.firstMapped() }
                    Button("Return to narration") { model.returnToNarration() }
                }
                Text(String(format: "%.2f s", model.time)).font(.caption.monospacedDigit())
            }
        }.padding(.horizontal).navigationTitle("Alice demo").navigationBarTitleDisplayMode(.inline)
            .task { model.load() }.onDisappear { model.close() }
    }
}
#endif
