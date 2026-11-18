import Foundation
import Testing
@testable import BookSync

struct LibraryPresentationTests {
    @Test func preparationStatusesAreDistinct() {
        #expect(preparationStatus("notPrepared") == "Not prepared")
        #expect(preparationStatus("preparing") == "Preparing")
        #expect(preparationStatus("paused") == "Paused")
        #expect(preparationStatus("interrupted") == "Interrupted")
        #expect(preparationStatus("failed") == "Failed")
        #expect(preparationStatus("ready") == "Ready")
        #expect(preparationStatus("readyWithGaps") == "Ready with gaps")
        #expect(preparationStatus("needsAttention") == "Needs attention")
    }
    @Test @MainActor func generatedRasterCoverLoadsWithoutIndexing() async throws {
        // Generated EPUB 3 archive with a one-pixel PNG cover; contains no private media.
        let archive = try #require(Data(base64Encoded: "UEsDBBQAAAAAAJVlcV1vYassFAAAABQAAAAIAAAAbWltZXR5cGVhcHBsaWNhdGlvbi9lcHViK3ppcFBLAwQUAAAAAACVZXFdHgvXyd0AAADdAAAAFgAAAE1FVEEtSU5GL2NvbnRhaW5lci54bWw8P3htbCB2ZXJzaW9uPSIxLjAiPz48Y29udGFpbmVyIHZlcnNpb249IjEuMCIgeG1sbnM9InVybjpvYXNpczpuYW1lczp0YzpvcGVuZG9jdW1lbnQ6eG1sbnM6Y29udGFpbmVyIj48cm9vdGZpbGVzPjxyb290ZmlsZSBmdWxsLXBhdGg9Ik9FQlBTL2NvbnRlbnQub3BmIiBtZWRpYS10eXBlPSJhcHBsaWNhdGlvbi9vZWJwcy1wYWNrYWdlK3htbCIvPjwvcm9vdGZpbGVzPjwvY29udGFpbmVyPlBLAwQUAAAAAACVZXFdGhlmn40CAACNAgAAEQAAAE9FQlBTL2NvbnRlbnQub3BmPD94bWwgdmVyc2lvbj0iMS4wIj8+PHBhY2thZ2UgeG1sbnM9Imh0dHA6Ly93d3cuaWRwZi5vcmcvMjAwNy9vcGYiIHZlcnNpb249IjMuMCIgdW5pcXVlLWlkZW50aWZpZXI9ImlkIj48bWV0YWRhdGEgeG1sbnM6ZGM9Imh0dHA6Ly9wdXJsLm9yZy9kYy9lbGVtZW50cy8xLjEvIj48ZGM6aWRlbnRpZmllciBpZD0iaWQiPmdlbmVyYXRlZDwvZGM6aWRlbnRpZmllcj48ZGM6dGl0bGU+R2VuZXJhdGVkPC9kYzp0aXRsZT48ZGM6bGFuZ3VhZ2U+ZW48L2RjOmxhbmd1YWdlPjxtZXRhIHByb3BlcnR5PSJkY3Rlcm1zOm1vZGlmaWVkIj4yMDI2LTAxLTAxVDAwOjAwOjAwWjwvbWV0YT48L21ldGFkYXRhPjxtYW5pZmVzdD48aXRlbSBpZD0iY292ZXIiIGhyZWY9ImNvdmVyLnBuZyIgbWVkaWEtdHlwZT0iaW1hZ2UvcG5nIiBwcm9wZXJ0aWVzPSJjb3Zlci1pbWFnZSIvPjxpdGVtIGlkPSJuYXYiIGhyZWY9Im5hdi54aHRtbCIgbWVkaWEtdHlwZT0iYXBwbGljYXRpb24veGh0bWwreG1sIiBwcm9wZXJ0aWVzPSJuYXYiLz48aXRlbSBpZD0iY2hhcHRlciIgaHJlZj0iY2hhcHRlci54aHRtbCIgbWVkaWEtdHlwZT0iYXBwbGljYXRpb24veGh0bWwreG1sIi8+PC9tYW5pZmVzdD48c3BpbmU+PGl0ZW1yZWYgaWRyZWY9ImNoYXB0ZXIiLz48L3NwaW5lPjwvcGFja2FnZT5QSwMEFAAAAAAAlWVxXSidnPLdAAAA3QAAAA8AAABPRUJQUy9uYXYueGh0bWw8aHRtbCB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMTk5OS94aHRtbCIgeG1sbnM6ZXB1Yj0iaHR0cDovL3d3dy5pZHBmLm9yZy8yMDA3L29wcyI+PGhlYWQ+PHRpdGxlPkNvbnRlbnRzPC90aXRsZT48L2hlYWQ+PGJvZHk+PG5hdiBlcHViOnR5cGU9InRvYyI+PG9sPjxsaT48YSBocmVmPSJjaGFwdGVyLnhodG1sIj5DaGFwdGVyPC9hPjwvbGk+PC9vbD48L25hdj48L2JvZHk+PC9odG1sPlBLAwQUAAAAAACVZXFdEH/iLXMAAABzAAAAEwAAAE9FQlBTL2NoYXB0ZXIueGh0bWw8aHRtbCB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMTk5OS94aHRtbCI+PGhlYWQ+PHRpdGxlPkNoYXB0ZXI8L3RpdGxlPjwvaGVhZD48Ym9keT48cD5HZW5lcmF0ZWQuPC9wPjwvYm9keT48L2h0bWw+UEsDBBQAAAAAAJVlcV05bIXCRQAAAEUAAAAPAAAAT0VCUFMvY292ZXIucG5niVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNQaDgAAAIkAWHdFJqQAAAAAElFTkSuQmCCUEsBAhQDFAAAAAAAlWVxXW9hqywUAAAAFAAAAAgAAAAAAAAAAAAAAIABAAAAAG1pbWV0eXBlUEsBAhQDFAAAAAAAlWVxXR4L18ndAAAA3QAAABYAAAAAAAAAAAAAAIABOgAAAE1FVEEtSU5GL2NvbnRhaW5lci54bWxQSwECFAMUAAAAAACVZXFdGhlmn40CAACNAgAAEQAAAAAAAAAAAAAAgAFLAQAAT0VCUFMvY29udGVudC5vcGZQSwECFAMUAAAAAACVZXFdKJ2c8t0AAADdAAAADwAAAAAAAAAAAAAAgAEHBAAAT0VCUFMvbmF2LnhodG1sUEsBAhQDFAAAAAAAlWVxXRB/4i1zAAAAcwAAABMAAAAAAAAAAAAAAIABEQUAAE9FQlBTL2NoYXB0ZXIueGh0bWxQSwECFAMUAAAAAACVZXFdOWyFwkUAAABFAAAADwAAAAAAAAAAAAAAgAG1BQAAT0VCUFMvY292ZXIucG5nUEsFBgAAAAAGAAYAdAEAACcGAAAAAA=="))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".epub")
        defer { try? FileManager.default.removeItem(at: url) }
        try archive.write(to: url)
        let cover = await PublicationCoverLoader.shared.cover(id: UUID(), url: url)
        #expect(cover != nil)
        #expect(cover?.cgImage?.width == 1)
    }
    @Test @MainActor func invalidCoverFallsBackWithoutThrowing() async {
        let url = URL(fileURLWithPath: "/nonexistent/booksync-fixture.epub")
        #expect(await PublicationCoverLoader.shared.cover(id: UUID(), url: url) == nil)
    }
}

import BookSyncCore
import BookSyncPreparation
import BookSyncPublication
import BookSyncStorage
import SwiftUI
import UIKit
import Vision

private actor LibraryBlockingProvider: TimedTranscriptionProvider {
    nonisolated let signature = "library-fixture"
    let entered: AsyncStream<Void>.Continuation
    var continuation: CheckedContinuation<Void, Never>?
    init(_ entered: AsyncStream<Void>.Continuation) { self.entered = entered }
    func release() { continuation?.resume(); continuation = nil }
    func transcribe(source: URL, window: TranscriptionWindow, scratchRoot: URL, progress: @escaping @Sendable (TranscriptionStage) async -> Void) async throws -> WindowTranscript {
        entered.yield(()); entered.finish(); await withCheckedContinuation { continuation = $0 }
        return WindowTranscript(window: window, inputRange: window.decoded, segments: [])
    }
}

@Suite(.serialized) @MainActor struct LibraryScreenTests {
    private func pair(_ repo: LibraryRepository, duration: Double = 720) async throws -> LibraryRecord {
        let stage = try await repo.beginImport()
        try Data("book".utf8).write(to: stage.bookURL); try Data("audio".utf8).write(to: stage.audioURL)
        return try await repo.commitImport(stage.id, title: "Generated Book", author: "Test Author", format: .mp3, duration: duration, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
    }
    private func capture(_ view: UIView, name: String) throws -> String {
        let image = UIGraphicsImageRenderer(bounds: view.bounds).image { _ in _ = view.drawHierarchy(in: view.bounds, afterScreenUpdates: true) }
        try image.pngData()?.write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("booksync-generated-\(name).png"))
        let request = VNRecognizeTextRequest(); request.recognitionLevel = .accurate; request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: #require(image.cgImage)).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " | ")
    }
    @Test func detailsReflectLiveStateInLightDarkAndLargeType() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let initial = try LibraryRepository(root: root), record = try await pair(initial)
        let library = LibraryModel(root: root); await library.start()
        let repo = try #require(library.repository)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: AnyView(NavigationStack { PairDetailsView(id: record.id, library: library) }))
        window.rootViewController = host; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        let view = try #require(host.view)
        host.rootView = AnyView(NavigationStack { List { LibraryRow(book: record, repository: repo, needsAttention: false) } })
        try await Task.sleep(for: .seconds(1))
        let row = try capture(view, name: "library-light")
        #expect(row.contains("Generated Book")); #expect(row.contains("Not prepared"))
        host.rootView = AnyView(NavigationStack { PairDetailsView(id: record.id, library: library) })
        try await Task.sleep(for: .seconds(1))
        let light = try capture(view, name: "details-light")
        #expect(light.contains("Generated Book")); #expect(light.contains("Not prepared"))
        var updated = try await repo.load(record.id); updated.job.status = "readyWithGaps"
        _ = try await repo.update(updated, expectedRevision: updated.revision)
        try await Task.sleep(for: .seconds(3))
        window.overrideUserInterfaceStyle = .dark
        let dark = try capture(view, name: "details-dark")
        #expect(dark.contains("Ready with gaps")); #expect(dark.contains("Not available"))
        host.rootView = AnyView(NavigationStack { PairDetailsView(id: record.id, library: library).environment(\.dynamicTypeSize, .accessibility2) })
        try await Task.sleep(for: .seconds(1))
        let large = try capture(view, name: "details-large")
        #expect(large.contains("Generated")); #expect(large.contains("Book")); #expect(large.contains("Read"))
    }
    @Test func deletingActivePairJoinsAndRestoresIdle() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repo = try LibraryRepository(root: root), book = try await pair(repo, duration: 20), other = try await pair(repo, duration: 20)
        let (entered, signal) = AsyncStream<Void>.makeStream(), provider = LibraryBlockingProvider(signal)
        let coordinator = PreparationCoordinator(repository: repo, provider: provider, prepareAssets: {}, extract: { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        })
        let original = UIApplication.shared.isIdleTimerDisabled
        defer { UIApplication.shared.isIdleTimerDisabled = original }
        let model = PreparationModel(repository: repo, coordinator: coordinator); model.keepAwake = true
        let timeout = Task { try? await Task.sleep(for: .seconds(5)); signal.finish() }
        await model.start(book.id); var enteredProvider = false
        for await _ in entered { enteredProvider = true; break }
        timeout.cancel()
        #expect(enteredProvider)
        guard enteredProvider else { await model.pause(); return }
        #expect(model.isMonitoring); #expect(UIApplication.shared.isIdleTimerDisabled)
        await #expect(throws: Never.self) { try await model.delete(other.id) }
        #expect(try await repo.list().books.map(\.id) == [book.id])
        #expect(model.isMonitoring); #expect(UIApplication.shared.isIdleTimerDisabled)
        let deletion = Task { try await model.delete(book.id) }
        try await Task.sleep(for: .milliseconds(100))
        await provider.release(); try await deletion.value
        #expect(!model.isMonitoring); #expect(UIApplication.shared.isIdleTimerDisabled == original)
        #expect(try await repo.list().books.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("Books/\(book.id.uuidString)").path))
    }
}
