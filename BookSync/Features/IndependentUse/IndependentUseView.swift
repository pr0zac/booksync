import BookSyncStorage
import ReadiumNavigator
import SwiftUI

enum IndependentUseMode { case reading, listening }

struct IndependentUseView: View {
    @StateObject private var model: IndependentUseModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var compactPlayer = false
    private let mode: IndependentUseMode

    init(bookID: UUID, mode: IndependentUseMode, repository: LibraryRepository) {
        self.mode = mode
        _model = StateObject(wrappedValue: IndependentUseModel(id: bookID, mode: mode, repository: repository))
    }
    var body: some View {
        VStack(spacing: 16) {
            if model.loading { ProgressView("Opening…") }
            if let message = model.message { Text(message).foregroundStyle(.secondary) }
            if model.navigator != nil {
                ReaderContentView(model: model)
            } else if model.audioReady && mode == .listening {
                if compactPlayer { CompactPlayerView(model: model) { compactPlayer = false } }
                else { FullPlayerView(model: model) { compactPlayer = true } }
            }
        }
        .navigationTitle(mode == .reading ? "Read" : "Listen")
        .navigationBarTitleDisplayMode(.inline)
        #if DEBUG
        .preferredColorScheme(mode == .listening && CommandLine.arguments.contains("--player-review-dark") ? .dark : nil)
        #endif
        .task {
            model.setSceneActive(scenePhase == .active)
            await model.open()
        }
        .onDisappear { model.beginClose() }
        .onChange(of: scenePhase) { _, phase in model.setSceneActive(phase == .active) }
    }
}
