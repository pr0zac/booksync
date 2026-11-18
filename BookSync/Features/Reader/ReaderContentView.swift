import ReadiumNavigator
import SwiftUI

struct ReaderContentView: View {
    @ObservedObject var model: IndependentUseModel
    var showControls = true
    @State private var readerPanel: ReaderControlsView.Panel?

    var body: some View {
        VStack(spacing: 16) {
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
            }
        }
        .toolbar {
            if showControls && model.navigator != nil {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { readerPanel = .contents } label: { Label("Contents", systemImage: "list.bullet") }
                    Button { readerPanel = .appearance } label: { Label("Appearance", systemImage: "textformat.size") }
                }
            }
        }
        .onChange(of: readerPanel) { _, panel in if panel != nil { model.dismissSavedSentenceFeedback() } }
        .sheet(item: $readerPanel) { ReaderControlsView(model: model, panel: $0) }
    }
}
