import BookSyncStorage
import SwiftUI

@MainActor
@Observable final class LibraryModel {
    var repository: LibraryRepository?
    var books: [LibraryRecord] = []
    var preparation: PreparationModel?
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
            let preparation = PreparationModel(repository: repo)
            self.preparation = preparation
            await preparation.recover()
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
    @Environment(\.scenePhase) private var scenePhase
    @State private var model = LibraryModel()
    @State private var adding = false
    @State private var selectedID: UUID?
    @State private var reviewBook: LibraryRecord?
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
                            Label(model.needsAttention(book.id) ? "Needs attention" : libraryStatus(book.job.status), systemImage: model.needsAttention(book.id) ? "exclamationmark.triangle" : "clock").font(.caption).foregroundStyle(.secondary)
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
            .sheet(item: $reviewBook) { book in
                if let preparation = model.preparation {
                    NavigationStack { PreparationView(book: model.books.first(where: { $0.id == book.id }) ?? book, model: preparation) { await model.refresh() } }
                }
            }
            .navigationDestination(item: $selectedID) { id in
                if let book = model.books.first(where: { $0.id == id }) {
                    List {
                        LabeledContent("Title", value: book.title)
                        if let author = book.author { LabeledContent("Author", value: author) }
                        LabeledContent("Status", value: model.needsAttention(book.id) ? "Needs attention" : libraryStatus(book.job.status))
                        LabeledContent("Audiobook", value: book.audioFormat.rawValue.uppercased())
                        if let preparation = model.preparation {
                            NavigationLink("Preparation") { PreparationView(book: book, model: preparation) { await model.refresh() } }
                        }
                    }.navigationTitle("Book Details")
                }
            }
            .task {
                await model.start()
                #if DEBUG
                if CommandLine.arguments.contains("--preparation-review-fixture"), let fixture, let repository = model.repository {
                    do {
                        let service = ImportService(repository: repository)
                        let draft = try await service.prepare(book: fixture.book, audio: fixture.audio) { _ in }
                        let record: LibraryRecord
                        if let existing = draft.duplicate { try await service.discard(draft); record = existing }
                        else { record = try await service.commit(draft, title: draft.title, author: draft.author) }
                        await model.refresh(); reviewBook = record
                    } catch { model.error = "The generated review fixture could not be opened." }
                } else if fixture != nil, model.repository != nil { adding = true }
                #endif
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(2))
                    if !Task.isCancelled { await model.refresh() }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { Task { await model.preparation?.pause(reason: "background"); await model.refresh() } }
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
    private func libraryStatus(_ status: String) -> String {
        switch status {
        case "preparing": "Preparing"; case "paused": "Paused"; case "interrupted": "Interrupted"; case "failed", "needsAttention": "Needs attention"
        case "ready": "Ready"; case "readyWithGaps": "Ready with gaps"; case "cancelled": "Cancelled"; case "queued": "Queued"; default: "Not prepared"
        }
    }
    private var fixture: (book: URL, audio: URL)? {
        #if DEBUG
        if (CommandLine.arguments.contains("--import-review-fixture") || CommandLine.arguments.contains("--preparation-review-fixture")),
           let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            return (documents.appendingPathComponent("booksync-ui-fixture.epub"),
                    documents.appendingPathComponent("booksync-ui-fixture.mp3"))
        }
        #endif
        return nil
    }

}
