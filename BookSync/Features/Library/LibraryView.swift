import BookSyncStorage
import SwiftUI

@MainActor
@Observable final class LibraryModel {
    var repository: LibraryRepository?
    var books: [LibraryRecord] = []
    var error: String?
    var loading = true
    private let root: URL?
    private var startupIssues: [LibraryIssue] = []
    init(root: URL? = nil) { self.root = root }
    func needsAttention(_ id: UUID) -> Bool { startupIssues.contains { $0.id == id } }
    func start() async {
        guard repository == nil else { return }
        loading = true
        error = nil
        do {
            let repo = try LibraryRepository(root: root)
            startupIssues = try await repo.reconcile()
            repository = repo
            await refresh()
        } catch { self.error = "Your library could not be opened. Please try again." }
        loading = false
    }
    func refresh() async {
        guard let repository else { return }
        do {
            let listing = try await repository.list()
            books = listing.books
            if !startupIssues.isEmpty || !listing.issues.isEmpty { error = "Some books need attention. Their remaining files have been kept." }
        } catch { self.error = "Your library could not be loaded. Please try again." }
    }
}

struct LibraryView: View {
    @State private var model = LibraryModel()
    @State private var adding = false
    @State private var selectedID: UUID?
    var body: some View {
        NavigationStack {
            Group {
                if model.loading { ProgressView("Opening library") }
                else if model.books.isEmpty {
                    ContentUnavailableView {
                        Label("No books yet", systemImage: "book.and.headphones")
                    } description: { Text("Pair an EPUB with its audiobook to keep your place.") }
                    actions: { Button("Add Book") { adding = true }.buttonStyle(.borderedProminent).disabled(model.repository == nil) }
                } else {
                    List(model.books) { book in
                        Button { selectedID = book.id } label: { VStack(alignment: .leading, spacing: 4) {
                            Text(book.title).font(.headline)
                            if let author = book.author { Text(author).foregroundStyle(.secondary) }
                            Label(model.needsAttention(book.id) ? "Needs attention" : "Not prepared", systemImage: model.needsAttention(book.id) ? "exclamationmark.triangle" : "clock").font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical, 4) }.foregroundStyle(.primary)
                    }
                }
            }
            .navigationTitle("BookSync")
            .toolbar {
                ToolbarItem(placement: .primaryAction) { Button("Add Book", systemImage: "plus") { adding = true }.disabled(model.repository == nil) }
                #if DEBUG
                ToolbarItem(placement: .secondaryAction) {
                    Menu("Development", systemImage: "hammer") {
                        NavigationLink("Open Alice demo") { OneBookDemoView() }
                        NavigationLink("Transcription lab") { TranscriptionLabView() }
                    }
                }
                #endif
            }
            .sheet(isPresented: $adding) {
                if let repository = model.repository { ImportView(repository: repository, fixture: fixture) { existing in Task { await model.refresh(); selectedID = existing?.id } } }
            }
            .navigationDestination(item: $selectedID) { id in
                if let book = model.books.first(where: { $0.id == id }) {
                    List {
                        LabeledContent("Title", value: book.title)
                        if let author = book.author { LabeledContent("Author", value: author) }
                        LabeledContent("Status", value: model.needsAttention(book.id) ? "Needs attention" : "Not prepared")
                        LabeledContent("Audiobook", value: book.audioFormat.rawValue.uppercased())
                    }.navigationTitle("Book Details")
                }
            }
            .task {
                await model.start()
                #if DEBUG
                if fixture != nil, model.repository != nil { adding = true }
                #endif
            }
            .alert("Library", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
                Button("Retry") {
                    model.error = nil
                    Task { if model.repository == nil { await model.start() } else { await model.refresh() } }
                }
                Button("OK", role: .cancel) { model.error = nil }
            } message: { Text(model.error ?? "") }
        }
    }
    private var fixture: (book: URL, audio: URL)? {
        #if DEBUG
        if CommandLine.arguments.contains("--import-review-fixture"),
           let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            return (documents.appendingPathComponent("booksync-ui-fixture.epub"),
                    documents.appendingPathComponent("booksync-ui-fixture.mp3"))
        }
        #endif
        return nil
    }

}
