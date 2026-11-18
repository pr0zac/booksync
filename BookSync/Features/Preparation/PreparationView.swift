import BookSyncCore
import BookSyncPreparation
import BookSyncPublication
import BookSyncStorage
import SwiftUI
import UIKit

private struct NativeSpeechAdapter: TimedTranscriptionProvider {
    let speech: AppleTranscriptionProvider
    var signature: String { speech.signature }
    func transcribe(source: URL, window: TranscriptionWindow, scratchRoot: URL, progress: @escaping @Sendable (TranscriptionStage) async -> Void) async throws -> WindowTranscript {
        do { return try await speech.transcribe(source: source, window: window, scratchRoot: scratchRoot, progress: progress) }
        catch SpeechProviderError.thermalPressure { throw PreparationError.thermal }
        catch SpeechProviderError.modelNotInstalled { throw PreparationError.assetsMissing }
    }
}

@MainActor @Observable final class PreparationModel {
    let repository: LibraryRepository
    let provider = AppleTranscriptionProvider()
    private(set) var coordinator: PreparationCoordinator!
    var keepAwake = false
    var message: String?
    private var previousIdle: Bool?
    private var idleGeneration: UUID?
    private var activeRun: UUID?
    private var activeBookID: UUID?
    init(repository: LibraryRepository) {
        self.repository = repository
        let speech = provider
        coordinator = PreparationCoordinator(repository: repository, provider: NativeSpeechAdapter(speech: speech), prepareAssets: {
            do { try await speech.prepareAssets(allowDownload: false) }
            catch SpeechProviderError.modelNotInstalled { throw PreparationError.assetsMissing }
            catch SpeechProviderError.thermalPressure { throw PreparationError.thermal }
        }, extract: { url, hash in
            try await Self.extract(url, hash: hash)
        }, checkResources: {
            if ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue { throw PreparationError.thermal }
            let values = try URL.applicationSupportDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            if let available = values.volumeAvailableCapacityForImportantUsage, available < 500_000_000 { throw PreparationError.lowSpace }
        })
    }
    init(repository: LibraryRepository, coordinator: PreparationCoordinator) {
        self.repository = repository; self.coordinator = coordinator
    }
    var isMonitoring: Bool { activeRun != nil }
    private static func extract(_ url: URL, hash: String) async throws -> MatchingSourceProjection {
        let started = Date(), session = try await PublicationSession.open(file: url)
        return try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: Date().timeIntervalSince(started), sentences: session.sentences)
    }
    func recover() async { try? await coordinator.recoverInterrupted() }
    func start(_ id: UUID) async {
        do {
            try await coordinator.start(id)
            let generation = UUID(); idleGeneration = generation; activeRun = generation; activeBookID = id
            if keepAwake { previousIdle = UIApplication.shared.isIdleTimerDisabled; UIApplication.shared.isIdleTimerDisabled = true }
            Task {
                await coordinator.wait()
                if activeRun == generation { activeRun = nil; activeBookID = nil }
                finishIdle(generation: generation)
            }
            Task {
                while activeRun == generation {
                    try? await Task.sleep(for: .seconds(1))
                    guard activeRun == generation else { break }
                    if ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue {
                        await pause(reason: "thermal"); break
                    }
                    if let available = try? URL.applicationSupportDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage,
                       available < 500_000_000 {
                        await pause(reason: "lowSpace"); break
                    }
                }
            }
        } catch PreparationError.busy { message = "Another preparation is already running." }
        catch PreparationError.incompatible { message = "Saved preparation cannot continue with the current files or system. Start over to prepare again; your existing alignment and progress will be kept." }
        catch { message = "Preparation could not start. Please try again." }
    }
    func finishIdle(generation: UUID? = nil) {
        if let generation, idleGeneration != generation { return }
        if let previousIdle { UIApplication.shared.isIdleTimerDisabled = previousIdle; self.previousIdle = nil }
        idleGeneration = nil
    }
    func pause(reason: String = "paused") async {
        let generation = activeRun
        do {
            try await coordinator.pause(reason: reason)
            if let generation {
                if activeRun == generation { activeRun = nil; activeBookID = nil }
                finishIdle(generation: generation)
            }
        } catch { message = "Preparation could not be paused safely." }
    }
    func cancel(_ id: UUID) async {
        let generation = activeBookID == id ? activeRun : nil
        do {
            try await coordinator.cancel(id)
            if let generation {
                if activeRun == generation { activeRun = nil; activeBookID = nil }
                finishIdle(generation: generation)
            }
        } catch { message = "Preparation could not be cancelled safely." }
    }
    func delete(_ id: UUID) async throws {
        let generation = activeBookID == id ? activeRun : nil
        try await IndependentUseModel.deletePair(id, in: repository) {
            try await coordinator.delete(id)
        }
        if let generation {
            if activeRun == generation { activeRun = nil; activeBookID = nil }
            finishIdle(generation: generation)
        }
    }
    func startOver(_ id: UUID) async {
        do { try await coordinator.cancel(id); await start(id) }
        catch { message = "Preparation could not be restarted safely." }
    }
    func download() async {
        do { try await provider.prepareAssets(allowDownload: true); message = "English speech assets are ready. Resume preparation to continue." }
        catch { message = "The English speech assets could not be downloaded. Check your connection and try again." }
    }
}

struct PreparationView: View {
    private let bookID: UUID
    @State private var book: LibraryRecord
    let model: PreparationModel
    let refresh: () async -> Void
    @State private var liveElapsed: Double?
    init(book: LibraryRecord, model: PreparationModel, refresh: @escaping () async -> Void) {
        bookID = book.id; _book = State(initialValue: book); self.model = model; self.refresh = refresh
    }
    private func refreshDisplayedBook() async {
        await refresh()
        if let latest = try? await model.repository.load(bookID), latest.id == bookID,
           book.id != bookID || latest.revision >= book.revision { book = latest }
    }
    var body: some View {
        List {
            Section("Experimental alignment") {
                Text("Preparation can take a long time. Keep BookSync open and consider connecting power. Synchronization may have gaps.")
                LabeledContent("Status", value: status(book.job.status))
                LabeledContent("Stage", value: stage(book.job.stage, status: book.job.status))
                if let total = book.job.totalWindows {
                    LabeledContent("Audio processed", value: "\(Int(min(book.duration, Double(book.job.completedWindows) * 300))) of \(Int(book.duration)) seconds")
                    ProgressView(value: Double(book.job.completedWindows), total: Double(max(1, total)))
                }
                LabeledContent("Elapsed", value: "\(Int(liveElapsed ?? book.job.elapsed)) seconds")
                if let code = book.job.errorCode { Text(errorMessage(code)).foregroundStyle(.secondary) }
            }
            Section {
                Toggle("Keep screen awake during preparation", isOn: Bindable(model).keepAwake).disabled(book.job.status == "preparing")
                if book.job.status == "preparing" {
                    Button("Pause") { Task { await model.pause(); await refreshDisplayedBook() } }
                    Button("Cancel preparation", role: .destructive) { Task { await model.cancel(book.id); await refreshDisplayedBook() } }
                } else if book.job.status == "needsAttention" {
                    Text("If both files are from the same unabridged edition, you can retry preparation from the beginning. Your saved positions are kept.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Button("Retry preparation") { Task { await model.startOver(book.id); await refreshDisplayedBook() } }
                } else {
                    Button(book.job.status == "notPrepared" || book.job.status == "cancelled" ? "Start preparation" : "Resume preparation") { Task { await model.start(book.id); await refreshDisplayedBook() } }
                    if book.job.errorCode == "assetsMissing" { Button("Download English speech assets") { Task { await model.download() } } }
                    if ["paused", "interrupted", "failed"].contains(book.job.status) {
                        Button("Cancel preparation", role: .destructive) { Task { await model.cancel(book.id); await refreshDisplayedBook() } }
                    }
                    if ["paused", "interrupted", "failed", "ready", "readyWithGaps"].contains(book.job.status), book.job.checkpointIdentity != nil {
                        Button("Start over") { Task { await model.startOver(book.id); await refreshDisplayedBook() } }
                        Text("This prepares the book again while keeping your existing alignment and progress.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Preparation")
        .task(id: bookID) {
            while !Task.isCancelled {
                await refreshDisplayedBook()
                liveElapsed = await model.coordinator.elapsed(for: book.id)
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .alert("Preparation", isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } })) {
            Button("OK") { model.message = nil }
        } message: { Text(model.message ?? "") }
    }
    private func status(_ value: String) -> String {
        switch value {
        case "notPrepared": "Not prepared"; case "preparing": "Preparing"; case "paused": "Paused"; case "interrupted": "Interrupted"
        case "cancelled": "Cancelled"; case "failed": "Failed"; case "ready": "Ready"; case "readyWithGaps": "Ready with gaps"
        case "needsAttention": "Needs attention"; default: "Queued"
        }
    }
    private func stage(_ value: String, status: String) -> String {
        if ["ready", "readyWithGaps", "needsAttention"].contains(status) { return "Completed" }
        return switch value {
        case "extractingBookText": "Extracting book text"; case "preparingAudio": "Preparing audio"; case "transcribing": "Transcribing"
        case "aligning": "Aligning"; case "validating": "Validating"; default: "Not started"
        }
    }
    private func errorMessage(_ code: String) -> String {
        switch code {
        case "assetsMissing": "Download the English speech assets to continue."
        case "thermal": "The device is too warm. Let it cool, then resume."
        case "lowSpace": "Free storage space, then resume."
        case "background", "interrupted": "Preparation stopped when the app left the foreground. Resume when ready."
        case "incompatible": "Saved preparation cannot continue with the current files or system. Start over to prepare again."
        default: "Preparation stopped. Resume to try again."
        }
    }
}
