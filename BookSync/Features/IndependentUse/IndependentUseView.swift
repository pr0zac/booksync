import BookSyncStorage
import ReadiumNavigator
import SwiftUI

enum IndependentUseMode { case reading, listening }

struct IndependentUseView: View {
    @StateObject private var model: IndependentUseModel
    @Environment(\.scenePhase) private var scenePhase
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
                IndependentNavigator(navigator: navigator)
                    .task { await model.restore() }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                HStack {
                    Button("Previous") { model.page(false) }
                    Spacer()
                    Button("Next") { model.page(true) }
                }.padding(.horizontal)
            } else if model.audioReady && mode == .listening {
                Text("Independent listening").font(.headline)
                Text(Duration.seconds(model.time).formatted(.time(pattern: .hourMinuteSecond)))
                    .monospacedDigit().accessibilityLabel("Elapsed time")
                Button(model.playing ? "Pause" : "Play") { model.togglePlayback() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .navigationTitle(mode == .reading ? "Read" : "Listen")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.open() }
        .onDisappear { model.beginClose() }
        .onChange(of: scenePhase) { _, phase in if phase != .active { model.pause() } }
    }
}

private struct IndependentNavigator: UIViewControllerRepresentable {
    let navigator: EPUBNavigatorViewController
    func makeUIViewController(context: Context) -> EPUBNavigatorViewController { navigator }
    func updateUIViewController(_ controller: EPUBNavigatorViewController, context: Context) { }
}
