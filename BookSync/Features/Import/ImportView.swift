import BookSyncStorage
import SwiftUI
import UniformTypeIdentifiers

struct ImportView: View {
    @Environment(\.dismiss) private var dismiss
    let repository: LibraryRepository
    var fixture: (book: URL, audio: URL)? = nil
    let onAdded: (LibraryRecord?) -> Void
    @State private var book: URL?
    @State private var audio: URL?
    @State private var pickingBook = false
    @State private var pickingAudio = false
    @State private var draft: ImportDraft?
    @State private var title = ""
    @FocusState private var titleFocused: Bool
    @State private var progress: ImportProgress?
    @State private var error: String?
    @State private var operation: Task<Void, Never>?
    @State private var generation = UUID()
    @State private var committing = false

    var body: some View {
        NavigationStack {
            Form {
                if let draft {
                    if let existing = draft.duplicate {
                        Section { Text("This pair is already in your library as “\(existing.title)”.")
                            Button("Open Existing") { onAdded(existing); close() }
                        }
                    } else {
                        Section {
                            HStack(spacing: 8) {
                                TextField("Title", text: $title).focused($titleFocused)
                                if !title.isEmpty {
                                    Button {
                                        title = ""
                                        titleFocused = true
                                    } label: {
                                        Label("Clear title", systemImage: "xmark.circle.fill")
                                            .labelStyle(.iconOnly)
                                            .frame(minWidth: 44, minHeight: 44)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.borderless)
                                    .disabled(committing)
                                }
                            }
                            if let author = draft.author { BookValueRow("Author", value: author) }
                        } header: {
                            Text("Book details").foregroundStyle(.primary)
                        }
                        Section {
                            BookValueRow("Book", value: draft.bookName)
                            BookValueRow("Audiobook", value: draft.audioName)
                            BookValueRow("Format", value: draft.format.rawValue.uppercased())
                            BookValueRow("Duration", value: duration(draft.duration))
                            if let count = draft.chapterCount { BookValueRow("Chapters", value: "\(count)") }
                        } header: {
                            Text("Files").foregroundStyle(.primary)
                        }
                        Section { Text("Check that the book and audiobook are matching editions before preparing them.") }
                        Button("Add to library") { commit(draft) }.disabled(committing || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } else if let progress {
                    Section {
                        if let fraction = progress.fraction { ProgressView(progress.label, value: fraction) }
                        else { ProgressView(progress.label) }
                        Button("Cancel", role: .cancel) { cancel() }
                    }
                } else {
                    Section {
                        Button { pickingBook = true } label: { selection("EPUB", book) }
                        Button { pickingAudio = true } label: { selection("Audiobook", audio) }.disabled(book == nil)
                    } header: {
                        Text("Choose files").foregroundStyle(.primary)
                    }
                    Section { Button("Continue") { prepare() }.disabled(book == nil || audio == nil) }
                }
            }
            .navigationTitle(draft == nil ? "Add Book" : "Review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { close() }.disabled(committing) } }
            .interactiveDismissDisabled(progress != nil || draft != nil || committing)
            .onDisappear { cleanup() }
            .task {
                #if DEBUG
                if let fixture, book == nil, audio == nil {
                    book = fixture.book; audio = fixture.audio; prepare()
                }
                #endif
            }
            .fileImporter(isPresented: $pickingBook, allowedContentTypes: [.epub]) { result in if case let .success(url) = result { book = url } else if case .failure = result { error = "The book could not be selected. Please try again." } }
            .fileImporter(isPresented: $pickingAudio, allowedContentTypes: [.mp3, .mpeg4Audio, UTType(filenameExtension: "m4b") ?? .audio]) { result in if case let .success(url) = result { audio = url } else if case .failure = result { error = "The audiobook could not be selected. Please try again." } }
            .alert("Unable to add book", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("OK") { error = nil } } message: { Text(error ?? "") }
        }
    }
    @ViewBuilder private func selection(_ label: String, _ url: URL?) -> some View {
        let value = url?.lastPathComponent ?? "Choose File"
        ViewThatFits(in: .horizontal) {
            HStack {
                Text(label).fixedSize()
                Spacer()
                Text(value).fixedSize()
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                Text(value).font(.subheadline)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    private func prepare() {
        guard let book, let audio else { return }
        let id = UUID(); generation = id
        progress = ImportProgress(label: "Opening files", fraction: nil)
        let service = ImportService(repository: repository)
        operation = Task {
            do {
                let result = try await service.prepare(book: book, audio: audio) { update in
                    Task { @MainActor in if generation == id { progress = update } }
                }
                guard generation == id, !Task.isCancelled else { try? await service.discard(result); return }
                draft = result; title = result.title; progress = nil
            } catch {
                guard generation == id else { return }
                progress = nil
                if !(error is CancellationError) { self.error = message(error) }
            }
            operation = nil
        }
    }
    private func commit(_ draft: ImportDraft) {
        committing = true
        operation = Task {
            do { _ = try await ImportService(repository: repository).commit(draft, title: title, author: draft.author); self.draft = nil; onAdded(nil); dismiss() }
            catch {
                if error as? LibraryError == .incompatibleArtifact { self.draft = nil }
                self.error = message(error); committing = false
            }
            operation = nil
        }
    }
    private func cancel() { generation = UUID(); operation?.cancel(); operation = nil; progress = nil }
    private func cleanup() {
        cancel()
        if let draft {
            self.draft = nil
            Task { try? await ImportService(repository: repository).discard(draft) }
        }
    }
    private func close() { cleanup(); dismiss() }
    private func message(_ error: Error) -> String {
        if let failure = error as? ImportFailure {
            switch failure {
            case .unsupportedBook: return "This book could not be opened. Choose an unprotected, reflowable EPUB."
            case .unsupportedAudio: return "This audiobook could not be opened. Choose an unprotected MP3 or M4B."
            case .noSpace: return "There is not enough storage. Free some space and try again."
            case .duplicate: return "This pair is already in your library."
            case .existingMissingSource: return "This pair is already in your library, but its files are missing. Its entry needs attention."
            case .invalidTitle: return "Enter a shorter title for this book."
            case .fileUnavailable: return "A file could not be read. Choose it again and retry."
            }
        }
        if error as? LibraryError == .incompatibleArtifact { return "The copied files changed while you were reviewing them. Choose the files and try again." }
        let ns = error as NSError
        if ns.domain == NSPOSIXErrorDomain && ns.code == 28 || ns.domain == NSCocoaErrorDomain && ns.code == NSFileWriteOutOfSpaceError { return "There is not enough storage. Free some space and try again." }
        return "The files could not be copied or checked. Choose them again and try again."
    }
    private func duration(_ seconds: Double) -> String {
        let n = Int(min(seconds.rounded(), Double(Int.max / 2))); return String(format: "%d:%02d:%02d", n / 3600, n / 60 % 60, n % 60)
    }
}
