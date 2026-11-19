import BookSyncStorage
import SwiftUI

func preparationStatus(_ status: String) -> String {
    switch status {
    case "queued": "Queued"; case "preparing": "Preparing"; case "paused": "Paused"
    case "interrupted": "Interrupted"; case "failed": "Failed"; case "ready": "Ready"
    case "readyWithGaps": "Ready with gaps"; case "needsAttention": "Needs attention"
    case "cancelled": "Cancelled"; default: "Not prepared"
    }
}
func timingStatus(_ book: LibraryRecord) -> String {
    guard book.map != nil else { return "Not available" }
    switch book.job.status {
    case "ready": return "Available"
    case "readyWithGaps": return "Available with gaps"
    case "needsAttention": return "Needs attention"
    default: return "Previous timing retained"
    }
}
struct BookCover: View {
    let book: LibraryRecord
    let repository: LibraryRepository
    @State private var image: UIImage?
    var body: some View {
        Group {
            if let image { Image(uiImage: image).resizable().scaledToFit() }
            else { Image(systemName: "book.closed.fill").resizable().scaledToFit().padding(12).foregroundStyle(.secondary) }
        }
        .frame(width: 58, height: 78).background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
        .accessibilityHidden(true)
        .task(id: book.id) {
            guard let urls = try? await repository.sourceURLs(book.id) else { return }
            image = await PublicationCoverLoader.shared.cover(id: book.id, url: urls.book)
        }
    }
}
struct PairDetailsView: View {
    let id: UUID
    let library: LibraryModel
    @Environment(\.dismiss) private var dismiss
    @State private var storage: Int64?
    @State private var storageFailed = false
    @State private var confirmDelete = false
    @State private var deleting = false
    @State private var error: String?
    private var book: LibraryRecord? { library.books.first { $0.id == id } }
    var body: some View {
        Group {
            if let book, let repository = library.repository, let preparation = library.preparation {
                List {
                    Section {
                        HStack(alignment: .top) {
                            BookCover(book: book, repository: repository)
                            VStack(alignment: .leading) {
                                Text(book.title).font(.title2.bold())
                                if let author = book.author { Text(author).foregroundStyle(.secondary) }
                            }
                        }
                        NavigationLink { destination(for: book, mode: .reading, repository: repository) } label: { Label("Read", systemImage: "book") }
                        NavigationLink { destination(for: book, mode: .listening, repository: repository) } label: { Label("Listen", systemImage: "headphones") }
                    }
                    Section {
                        BookValueRow("Status", value: library.needsAttention(id) ? "Needs attention" : preparationStatus(book.job.status))
                        BookValueRow("Synchronization", value: library.needsAttention(id) ? "Needs attention" : timingStatus(book))
                        if book.job.status == "readyWithGaps" && !library.needsAttention(id) {
                            Text("Reading and listening sync where passages match. In a gap, you can keep your place or open the other format at its saved position.")
                                .font(.footnote)
                        } else if book.job.status == "needsAttention" {
                            Text("BookSync found no reliable matches. Check that the EPUB and unabridged audiobook contain the same text. If you chose a different edition, add a pair with the matching files.")
                                .font(.footnote)
                        }
                        NavigationLink("Preparation and retry") { PreparationView(book: book, model: preparation) { await library.refresh() } }
                    } header: {
                        Text("Preparation").foregroundStyle(.primary)
                    }
                    Section {
                        BookValueRow("Last used", value: book.session.lastUsedAt.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "Unavailable")
                        BookValueRow("Mode", value: book.session.lastUsedAt == nil ? "Unavailable" : book.session.mode.capitalized)
                        BookValueRow("Reading", value: book.session.readerProgression.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "Unavailable")
                        if let chapter = book.session.readerChapter { BookValueRow("Chapter", value: chapter) }
                        BookValueRow("Listening", value: book.session.audioTime.map { Duration.seconds($0).formatted(.time(pattern: .hourMinuteSecond)) } ?? "Unavailable")
                        Text(ProgressCoordinator.eligible(book) && !library.needsAttention(id) ? "Reading and listening use experimental timing where available." : "Reading and listening positions are saved independently.").font(.footnote)
                    } header: {
                        Text("Saved positions").foregroundStyle(.primary)
                    }
                    Section {
                        if let storage { BookValueRow("App storage", value: ByteCountFormatter.string(fromByteCount: storage, countStyle: .file)) }
                        else if storageFailed { Text("Storage usage is unavailable. Try again."); Button("Retry storage") { Task { await loadStorage() } } }
                        else { ProgressView("Calculating storage") }
                        Button("Delete Book", role: .destructive) { confirmDelete = true }.disabled(deleting)
                        Text("Deleting removes the app's copies and preparation data. Your original files remain where you selected them. Existing device backups are not changed.").font(.footnote)
                    } header: {
                        Text("Storage").foregroundStyle(.primary)
                    }
                }.navigationTitle("Book Details")
                .disabled(deleting)
                .task(id: id) {
                    while !Task.isCancelled {
                        await library.refresh()
                        await loadStorage()
                        try? await Task.sleep(for: .seconds(2))
                    }
                }
                .confirmationDialog("Delete this book?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Delete Book", role: .destructive) { Task { await delete(preparation) } }
                } message: { Text("The app's copies and preparation data will be removed. Your original files will remain.") }
            } else { ContentUnavailableView("Book unavailable", systemImage: "exclamationmark.triangle", description: Text("Return to the library and try again.")) }
        }
        .alert("Book Details", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("OK") { error = nil } } message: { Text(error ?? "") }
    }
    @ViewBuilder private func destination(for book: LibraryRecord, mode: IndependentUseMode, repository: LibraryRepository) -> some View {
        if ProgressCoordinator.eligible(book) && !library.needsAttention(id) {
            BookSessionView(bookID: id, mode: mode, repository: repository)
        } else {
            IndependentUseView(bookID: id, mode: mode, repository: repository)
        }
    }

    private func loadStorage() async {
        guard let repository = library.repository else { return }
        do { storage = try await repository.storageUsage(id); storageFailed = false }
        catch { storage = nil; storageFailed = true }
    }
    private func delete(_ preparation: PreparationModel) async {
        deleting = true; defer { deleting = false }
        let cleanupPending: Bool
        do {
            try await preparation.delete(id)
            cleanupPending = false
        } catch LibraryError.deletionCleanupPending {
            cleanupPending = true
        } catch {
            self.error = "This book could not be deleted. Please try again."
            return
        }
        PublicationCoverLoader.shared.remove(id)
        library.forget(id)
        await library.refresh()
        dismiss()
        if cleanupPending { library.error = LibraryModel.pendingCleanupMessage }
    }
}
