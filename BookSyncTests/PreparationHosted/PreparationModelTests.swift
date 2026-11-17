import BookSyncCore
import BookSyncPreparation
import BookSyncPublication
import BookSyncStorage
import Foundation
import Testing
import UIKit
import SwiftUI
import Vision
@testable import BookSync

private actor HostedBlockingProvider: TimedTranscriptionProvider {
    nonisolated let signature = "hosted-fixture"
    let entered: AsyncStream<Void>.Continuation
    private var continuation: CheckedContinuation<Void, Never>?
    init(_ entered: AsyncStream<Void>.Continuation) { self.entered = entered }
    func release() { continuation?.resume(); continuation = nil }
    func transcribe(source: URL, window: TranscriptionWindow, scratchRoot: URL, progress: @escaping @Sendable (TranscriptionStage) async -> Void) async throws -> WindowTranscript {
        entered.yield(()); entered.finish(); await withCheckedContinuation { continuation = $0 }
        return WindowTranscript(window: window, inputRange: window.decoded, segments: [])
    }
}

@Suite(.serialized) @MainActor struct PreparationModelTests {
    @Test func cancellingDifferentBookKeepsActiveMonitorAndIdleTimer() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root)
        func pair() async throws -> LibraryRecord {
            let staging = try await repository.beginImport()
            try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
            return try await repository.commitImport(staging.id, title: "Test", author: nil, format: .mp3, duration: 20, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
        }
        let a = try await pair(), b = try await pair()
        let (entered, signal) = AsyncStream<Void>.makeStream(), provider = HostedBlockingProvider(signal)
        let coordinator = PreparationCoordinator(repository: repository, provider: provider, prepareAssets: {}, extract: { _, hash in
            try MatchingSourceProjection(bookSHA256: hash, indexingSeconds: 0, sentences: HTMLSentenceIndexer.index(html: "<p>Amber birds cross quiet fields beneath pale skies.</p>", href: "one.xhtml", fingerprint: hash))
        })
        let original = UIApplication.shared.isIdleTimerDisabled
        defer { UIApplication.shared.isIdleTimerDisabled = original }
        let model = PreparationModel(repository: repository, coordinator: coordinator)
        model.keepAwake = true
        await model.start(a.id); for await _ in entered { break }
        #expect(model.isMonitoring)
        #expect(UIApplication.shared.isIdleTimerDisabled)
        await model.cancel(b.id)
        #expect(model.isMonitoring)
        #expect(UIApplication.shared.isIdleTimerDisabled)
        let pause = Task { await model.pause() }
        await provider.release(); await pause.value
        #expect(!model.isMonitoring)
        #expect(UIApplication.shared.isIdleTimerDisabled == original)
    }
}

@Suite(.serialized) @MainActor struct PreparationNavigationTests {
    private func visibleText(_ view: UIView) throws -> String {
        let image = UIGraphicsImageRenderer(bounds: view.bounds).image { _ in
            _ = view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
        let request = VNRecognizeTextRequest(); request.recognitionLevel = .accurate; request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: #require(image.cgImage)).perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " | ")
    }
    @Test func destinationSnapshotReflectsFinishedJob() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let initial = try LibraryRepository(root: root), staging = try await initial.beginImport()
        try Data("book".utf8).write(to: staging.bookURL); try Data("audio".utf8).write(to: staging.audioURL)
        let record = try await initial.commitImport(staging.id, title: "Generated Test", author: nil, format: .mp3, duration: 720, session: SessionSnapshot(mode: "reading"), job: JobSnapshot(status: "preparing", stage: "transcribing", completedWindows: 1, totalWindows: 3, elapsed: 20))
        let library = LibraryModel(root: root); await library.start()
        let repository = try #require(library.repository), preparation = try #require(library.preparation)
        var running = try await repository.load(record.id); running.job.status = "preparing"; running.job.errorCode = nil
        _ = try await repository.update(running, expectedRevision: running.revision); await library.refresh()
        let snapshot = try #require(library.books.first { $0.id == record.id })
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: NavigationStack { PreparationView(book: snapshot, model: preparation) { await library.refresh() } })
        window.rootViewController = host; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        let view = try #require(host.view)
        try await Task.sleep(for: .seconds(1))
        let before = try visibleText(view)
        print("GENERATED BEFORE", before)
        #expect(before.contains("Preparing"))
        #expect(before.contains("300 of 720 seconds"))
        var updated = try await repository.load(record.id)
        updated.job.status = "readyWithGaps"; updated.job.stage = "validating"; updated.job.completedWindows = 3; updated.job.elapsed = 28
        _ = try await repository.update(updated, expectedRevision: updated.revision); await library.refresh()
        #expect(library.books.first?.job.status == "readyWithGaps")
        try await Task.sleep(for: .seconds(2))
        let after = try visibleText(view)
        print("GENERATED AFTER", after)
        #expect(after.contains("Ready with gaps"))
        #expect(after.contains("Completed"))
        #expect(!after.contains("Validating"))
        #expect(after.contains("720 of 720 seconds"))
        #expect(after.contains("28 seconds"))
        #expect(after.contains("Resume preparation"))
        #expect(!after.contains("Pause"))
        #expect(try await repository.load(record.id).job.stage == "validating")
    }
}
