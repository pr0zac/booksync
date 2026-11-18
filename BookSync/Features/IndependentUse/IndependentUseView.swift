import BookSyncStorage
import ReadiumNavigator
import SwiftUI

enum IndependentUseMode { case reading, listening }

struct IndependentUseView: View {
    @StateObject private var model: IndependentUseModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var readerPanel: ReaderControlsView.Panel?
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
            if let navigator = model.navigator {
                IndependentNavigator(navigator: navigator, model: model)
                    .task { await model.restore() }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(alignment: .bottom) {
                        if model.savedSentenceFeedback != nil {
                            Text("Reading position saved.")
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(.regularMaterial, in: Capsule())
                                .padding(.bottom, 8)
                                .allowsHitTesting(false)
                        }
                    }
                HStack {
                    Button("Previous") { model.page(false) }
                    Spacer()
                    Button("Next") { model.page(true) }
                }.padding(.horizontal)
            } else if model.audioReady && mode == .listening {
                if compactPlayer { CompactPlayerView(model: model) { compactPlayer = false } }
                else { FullPlayerView(model: model) { compactPlayer = true } }
            }
        }
        .navigationTitle(mode == .reading ? "Read" : "Listen")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if model.navigator != nil {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { readerPanel = .contents } label: { Label("Contents", systemImage: "list.bullet") }
                    Button { readerPanel = .appearance } label: { Label("Appearance", systemImage: "textformat.size") }
                }
            }
        }
        .onChange(of: readerPanel) { _, panel in if panel != nil { model.dismissSavedSentenceFeedback() } }
        .sheet(item: $readerPanel) { ReaderControlsView(model: model, panel: $0) }
        #if DEBUG
        .preferredColorScheme(mode == .listening && CommandLine.arguments.contains("--player-review-dark") ? .dark : nil)
        #endif
        .task { await model.open() }
        .onDisappear { model.beginClose() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { model.pause() } }
    }
}
