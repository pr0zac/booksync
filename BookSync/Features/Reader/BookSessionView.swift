import BookSyncStorage
import SwiftUI

struct BookSessionView: View {
    @StateObject private var model: IndependentUseModel
    @State private var showGapChoice = false
    @State private var independentCompact = false
    @Environment(\.scenePhase) private var scenePhase

    init(bookID: UUID, mode: IndependentUseMode, repository: LibraryRepository) {
        _model = StateObject(wrappedValue: IndependentUseModel(id: bookID, mode: mode, repository: repository, experimental: true))
    }

    private var canUseBook: Bool { !model.loading && model.writer != nil }
    private var canUseReader: Bool { canUseBook && !model.fullPlayer && model.coordinator?.adopted != false }

    var body: some View {
        VStack(spacing: 6) {
            if model.loading { ProgressView("Opening…") }
            if let message = model.message { Text(message).font(.footnote).foregroundStyle(.secondary) }
            if canUseBook && model.coordinator != nil { Text("Experimental synchronization").font(.caption).foregroundStyle(.secondary) }
            if canUseBook && model.coordinator?.adopted == true {
                if model.coordinator?.progress.authority == .reading {
                    Button("Listen") { model.requestListen(expand: true) }
                } else {
                    Button("Read") { model.requestRead() }
                }
            }
            ZStack {
                if model.navigator != nil {
                    ReaderContentView(model: model, showControls: canUseReader)
                        .opacity(canUseBook && !model.fullPlayer ? 1 : 0)
                        .allowsHitTesting(canUseReader)
                        .accessibilityHidden(!canUseReader)
                }
                if canUseBook && model.fullPlayer && model.audioReady && model.coordinator?.adopted != false {
                    if model.independentMode == .listening && independentCompact {
                        CompactPlayerView(model: model) { independentCompact = false }
                    } else {
                        FullPlayerView(model: model) {
                            if model.independentMode == .listening { independentCompact = true }
                            else { model.fullPlayer = false }
                        }
                    }
                }
                if canUseBook && model.coordinator?.adopted == false {
                    VStack(spacing: 16) {
                        if model.readerMounted {
                            Text("Where would you like to start?").font(.headline)
                            Text("Choose the saved reading or listening position for synchronized use.")
                            Button("Use reading position") { Task { await model.adopt(.reading) } }
                            Button("Use listening position") { Task { await model.adopt(.listening) } }
                        } else {
                            ProgressView("Restoring the saved reading position…")
                        }
                    }.padding().background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .overlay {
                if model.switchingReader {
                    ProgressView("Opening the corresponding passage…")
                        .padding(12)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal)
                        .allowsHitTesting(false)
                }
            }
            if canUseBook && !model.fullPlayer && model.coordinator?.adopted == true {
                // Keep the EPUB's viewport fixed when following is suspended or resumed.
                ZStack {
                    Text("Return to narration").hidden().accessibilityHidden(true)
                    if model.showsReturnToNarration {
                        Button("Return to narration") { model.returnToNarration() }
                            .disabled(!model.canReturnToNarration)
                    }
                }
                CompactPlayerView(model: model) { model.fullPlayer = true }
            }
        }
        .navigationTitle(model.fullPlayer ? "Listen" : "Read")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            model.setSceneActive(scenePhase == .active)
            await model.open()
            await model.enterFromDetails()
        }
        .onDisappear { model.beginClose() }
        .onChange(of: scenePhase) { _, phase in model.setSceneActive(phase == .active) }
        .onChange(of: model.unavailableSwitch) { _, target in showGapChoice = target != nil }
        .alert("Synchronization is unavailable at this position.", isPresented: $showGapChoice,
               presenting: model.unavailableSwitch) { request in
            Button(request.target == .reading ? "Stay in listening mode" : "Stay in reading mode", role: .cancel) {
                model.dismissUnavailableSwitch(request)
            }
            let independentLabel = switch (request.target, request.hasSavedPosition) {
            case (.reading, true): "Open saved reading position independently"
            case (.listening, true): "Open saved listening position independently"
            case (.reading, false): "Open beginning of book independently"
            case (.listening, false): "Open beginning of audiobook independently"
            }
            Button(independentLabel) { model.useIndependentPosition(request) }
            if let nearby = request.nearby {
                let action = request.target == .reading ? "Read" : "Listen to"
                Button("\(action) matched passage at \(formatAudioTime(nearby.time))") { model.useMatchedPassage(request) }
            }
        } message: { request in
            if !request.context.isEmpty { Text(request.context.joined(separator: "\n")) }
        }
    }
}
