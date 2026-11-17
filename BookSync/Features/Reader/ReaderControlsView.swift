import SwiftUI

struct ReaderControlsView: View {
    @ObservedObject var model: IndependentUseModel
    @Environment(\.dismiss) private var dismiss
    enum Panel: String, Identifiable {
        case contents = "Contents", appearance = "Appearance"
        var id: Self { self }
    }
    let panel: Panel
    var body: some View {
        NavigationStack {
            Group {
                if panel == .contents {
                    if model.chapters.isEmpty {
                        ContentUnavailableView("No table of contents", systemImage: "list.bullet",
                            description: Text("Use Previous and Next to turn pages."))
                    } else {
                        List { ChapterRows(chapters: model.chapters) { chapter in
                            model.navigateToChapter(chapter)
                            dismiss()
                        } }
                    }
                } else {
                    Form {
                        Section("Text size") {
                            Stepper(value: Binding(get: { Int((model.readerPreferences.fontScale * 100).rounded()) },
                                set: { change(.init(fontScale: Double($0) / 100, theme: model.readerPreferences.theme)) }),
                                in: 80...200, step: 10) {
                                Text(model.readerPreferences.fontScale.formatted(.percent))
                            }.accessibilityLabel("Text size").accessibilityValue(model.readerPreferences.fontScale.formatted(.percent))
                        }
                        Picker("Theme", selection: Binding(get: { model.readerPreferences.theme },
                            set: { change(.init(fontScale: model.readerPreferences.fontScale, theme: $0)) })) {
                            ForEach(ReaderTheme.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                        }.pickerStyle(.inline)
                    }
                }
            }
            .navigationTitle(panel.rawValue)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
    private func change(_ preferences: ReaderPreferences) {
        Task { await model.setReaderPreferences(preferences) }
    }
}

private struct ChapterRows: View {
    let chapters: [ReaderChapter]
    let choose: (ReaderChapter) -> Void
    var body: some View {
        ForEach(chapters) { chapter in
            if chapter.children.isEmpty { row(chapter) }
            else {
                DisclosureGroup { ChapterRows(chapters: chapter.children, choose: choose) } label: { row(chapter) }
            }
        }
    }
    @ViewBuilder private func row(_ chapter: ReaderChapter) -> some View {
        if chapter.link != nil { Button(chapter.title) { choose(chapter) } }
        else { Text(chapter.title) }
    }
}
