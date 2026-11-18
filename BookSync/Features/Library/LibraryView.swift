import BookSyncStorage
import SwiftUI

@MainActor
@Observable final class LibraryModel {
    static let pendingCleanupMessage = "Some local files still need cleanup. BookSync will try again the next time it opens."

    var repository: LibraryRepository?
    var books: [LibraryRecord] = []
    var preparation: PreparationModel?
    var error: String?
    var loading = true
    private let root: URL?
    private var startupIssues: [LibraryIssue] = []
    init(root: URL? = nil) { self.root = root }
    func needsAttention(_ id: UUID) -> Bool { startupIssues.contains { $0.id == id } }
    func forget(_ id: UUID) { startupIssues.removeAll { $0.id == id }; books.removeAll { $0.id == id } }
    func start() async {
        guard repository == nil else { return }
        loading = true
        error = nil
        do {
            let repo = try LibraryRepository(root: root)
            let issues = try await repo.reconcile()
            let cleanupCodes: [LibraryError] = [.deletionCleanupPending, .scratchCleanupPending]
            startupIssues = issues.filter { !cleanupCodes.contains($0.code) }
            let cleanupPending = startupIssues.count != issues.count
            repository = repo
            let preparation = PreparationModel(repository: repo)
            self.preparation = preparation
            await preparation.recover()
            await refresh()
            if cleanupPending && error == nil { error = Self.pendingCleanupMessage }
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
    #if DEBUG
    @State private var loadingProgressReview = CommandLine.arguments.contains("--progress-review-fixture")
    #endif
    private var openingLibrary: Bool {
        #if DEBUG
        model.loading || loadingProgressReview
        #else
        model.loading
        #endif
    }
    var body: some View {
        NavigationStack {
            Group {
                if openingLibrary { ProgressView("Opening library") }
                else if model.books.isEmpty {
                    ContentUnavailableView {
                        Label("No books yet", systemImage: "book")
                    } description: { Text("Pair an EPUB with its audiobook to keep your place.") }
                    actions: { Button("Add Book") { adding = true }.buttonStyle(.borderedProminent).disabled(model.repository == nil) }
                } else {
                    List(model.books) { book in
                        Button { selectedID = book.id } label: {
                            if let repository = model.repository {
                                LibraryRow(book: book, repository: repository, needsAttention: model.needsAttention(book.id))
                            }
                        }.foregroundStyle(.primary)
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
                PairDetailsView(id: id, library: model)
            }
            .task {
                await model.start()
                #if DEBUG
                if CommandLine.arguments.contains("--progress-review-fixture"), let repository = model.repository,
                   let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
                    do {
                        let scenario: ProgressReviewFixture.Scenario
                        if CommandLine.arguments.contains("--progress-review-low-confidence") { scenario = .lowConfidence }
                        else if CommandLine.arguments.contains("--progress-review-mismatch") { scenario = .mismatch }
                        else { scenario = .switching }
                        _ = try await ProgressReviewFixture.seed(book: documents.appendingPathComponent("booksync-switch.epub"),
                            audio: documents.appendingPathComponent("booksync-switch.mp3"), in: repository, scenario: scenario)
                        await model.refresh()
                    } catch { model.error = "The generated switching fixture could not be opened." }
                } else if CommandLine.arguments.contains("--preparation-review-fixture"), let fixture, let repository = model.repository {
                    do {
                        let service = ImportService(repository: repository)
                        let draft = try await service.prepare(book: fixture.book, audio: fixture.audio) { _ in }
                        let record: LibraryRecord
                        if let existing = draft.duplicate { try await service.discard(draft); record = existing }
                        else { record = try await service.commit(draft, title: draft.title, author: draft.author) }
                        await model.refresh(); reviewBook = record
                    } catch { model.error = "The generated review fixture could not be opened." }
                } else if fixture != nil, model.repository != nil { adding = true }
                loadingProgressReview = false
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
                if model.error != LibraryModel.pendingCleanupMessage {
                    Button("Retry") {
                        model.error = nil
                        Task { if model.repository == nil { await model.start() } else { await model.refresh() } }
                    }
                }
                Button("OK", role: .cancel) { model.error = nil }
            } message: { Text(model.error ?? "") }
        }
    }
    private var fixture: (book: URL, audio: URL)? {
        #if DEBUG
        if (CommandLine.arguments.contains("--import-review-fixture") || CommandLine.arguments.contains("--preparation-review-fixture")),
           let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            return (documents.appendingPathComponent("booksync-ui-fixture.epub"),
                    documents.appendingPathComponent(CommandLine.arguments.contains("--player-review-m4b") ? "booksync-ui-fixture.m4b" : "booksync-ui-fixture.mp3"))
        }
        #endif
        return nil
    }

}


struct LibraryRow: View {
    let book: LibraryRecord
    let repository: LibraryRepository
    let needsAttention: Bool
    @State private var storage: Int64?
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            BookCover(book: book, repository: repository)
            VStack(alignment: .leading, spacing: 4) {
                Text(book.title).font(.headline)
                if let author = book.author { Text(author).foregroundStyle(.secondary) }
                Label(needsAttention ? "Needs attention" : preparationStatus(book.job.status), systemImage: "clock").font(.caption)
                Text(book.session.lastUsedAt.map { "\(book.session.mode.capitalized) · \($0.formatted(date: .abbreviated, time: .omitted))" } ?? ((book.session.readerLocator != nil || book.session.audioTime != nil) ? "Saved position · Date unavailable" : "Not used yet")).font(.caption).foregroundStyle(.secondary)
                if let chapter = book.session.readerChapter { Text(chapter).font(.caption).foregroundStyle(.secondary) }
                if let progress = book.session.readerProgression { Text("Reading \(progress.formatted(.percent.precision(.fractionLength(0))))").font(.caption).foregroundStyle(.secondary) }
                if let time = book.session.audioTime { Text("Listening \(Duration.seconds(time).formatted(.time(pattern: .hourMinuteSecond)))").font(.caption).foregroundStyle(.secondary) }
                Text(storage.map { "Storage \(ByteCountFormatter.string(fromByteCount: $0, countStyle: .file))" } ?? "Storage unavailable").font(.caption).foregroundStyle(.secondary)
            }
        }.padding(.vertical, 4)
        .task(id: book.revision) { storage = try? await repository.storageUsage(book.id) }
    }
}
