import BookSyncStorage
import Foundation
import ReadiumShared
import ReadiumNavigator
import UIKit
import Testing
@testable import BookSync

private final class IndependentFixtureToken {}

@MainActor private final class IndependentCaptureGate {
    var entered = false
    private var continuation: CheckedContinuation<String?, Never>?
    func capture() async -> String? {
        entered = true
        return await withCheckedContinuation { continuation = $0 }
    }
    func release(_ value: String?) { continuation?.resume(returning: value); continuation = nil; entered = false }
}

@Suite(.serialized) @MainActor struct IndependentUseTests {
    private func pair(_ repository: LibraryRepository) async throws -> LibraryRecord {
        let staging = try await repository.beginImport()
        try Data("book".utf8).write(to: staging.bookURL)
        try Data("audio".utf8).write(to: staging.audioURL)
        return try await repository.commitImport(staging.id, title: "Generated", author: nil, format: .mp3, duration: 60,
            session: SessionSnapshot(mode: "reading", audioTime: 12), job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
    }

    @Test func readingSaveSurvivesReopenAndKeepsAudioAndJob() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await pair(repository)
        let writer = IndependentSessionWriter(id: record.id, repository: repository, session: record.session)
        writer.opened(.reading)
        writer.readingPosition(Data("locator".utf8), chapter: "One", progression: 0.4)
        await writer.close()
        let reopened = try await LibraryRepository(root: root).load(record.id)
        #expect(reopened.session.readerLocator == Data("locator".utf8))
        #expect(reopened.session.audioTime == 12)
        #expect(reopened.session.mode == "reading")
        #expect(reopened.session.lastUsedAt != nil)
        #expect(reopened.job == record.job)
    }

    @Test func closeRejectsLateCallbacksAndDeleteDoesNotRecreatePair() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await pair(repository)
        let writer = IndependentSessionWriter(id: record.id, repository: repository, session: record.session)
        writer.opened(.listening); writer.audioPosition(20)
        await writer.close()
        writer.audioPosition(40)
        #expect(try await repository.load(record.id).session.audioTime == 20)
        try await repository.delete(record.id)
        writer.audioPosition(50)
        #expect(try await repository.list().books.isEmpty)
    }
    @Test func staleWriterDoesNotOverwriteNewerSession() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await pair(repository)
        let old = IndependentSessionWriter(id: record.id, repository: repository, session: record.session)
        let current = IndependentSessionWriter(id: record.id, repository: repository, session: record.session)
        current.opened(.listening); current.audioPosition(33); await current.close()
        old.opened(.reading); old.audioPosition(2); await old.close()
        let saved = try await repository.load(record.id)
        #expect(saved.session.mode == "listening")
        #expect(saved.session.audioTime == 33)
    }

    @Test func deletedPairCannotBeResurrectedByPendingSessionWrite() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await pair(repository)
        let writer = IndependentSessionWriter(id: record.id, repository: repository, session: record.session)
        try await repository.delete(record.id)
        writer.opened(.listening); writer.audioPosition(10); await writer.close()
        #expect(try await repository.list().books.isEmpty)
    }

    @Test func invalidAudioDoesNotMarkDestinationUsed() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await pair(repository)
        let model = IndependentUseModel(id: record.id, mode: .listening, repository: repository)
        await model.open()
        #expect(!model.audioReady)
        #expect(model.message != nil)
        await model.close()
        #expect(try await repository.load(record.id).session.lastUsedAt == nil)
    }

    private func realPair(_ repository: LibraryRepository, locator: Data? = nil, format: AudioFormat = .mp3) async throws -> LibraryRecord {
        let bundle = Bundle(for: IndependentFixtureToken.self)
        let book = try #require(bundle.url(forResource: "SourceMapping3", withExtension: "epub"))
        let audio = try #require(bundle.url(forResource: "AudioPulses", withExtension: format == .mp3 ? "mp3" : "m4b"))
        let staging = try await repository.beginImport()
        try FileManager.default.copyItem(at: book, to: staging.bookURL)
        try FileManager.default.copyItem(at: audio, to: staging.audioURL)
        return try await repository.commitImport(staging.id, title: "Generated media", author: nil,
            format: format, duration: 4, session: SessionSnapshot(mode: "reading", readerLocator: locator, audioTime: 1.5),
            job: JobSnapshot(status: "paused", stage: "transcribing", completedWindows: 2, elapsed: 10))
    }

    @Test func realReaderOpensSelectedBookAndRestoresLocator() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let bundle = Bundle(for: IndependentFixtureToken.self)
        let source = try #require(bundle.url(forResource: "SourceMapping3", withExtension: "epub"))
        let publication = try await PublicationSession.open(file: source).publication
        let link = try #require(publication.readingOrder.last)
        let href = try #require(AnyURL(string: link.href))
        let locator = Locator(href: href, mediaType: .xhtml, locations: .init(progression: 0.5))
        let data = Data(try locator.jsonString().utf8)
        let repository = try LibraryRepository(root: root), record = try await realPair(repository, locator: data)
        let model = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await model.open()
        let navigator = try #require(model.navigator)
        #expect(navigator.currentLocation == locator)
        #expect(model.message == nil)
        await model.close()
        let saved = try await repository.load(record.id)
        #expect(saved.session.readerLocator == data)
        #expect(saved.session.audioTime == 1.5)
        #expect(saved.session.mode == "reading")
        #expect(saved.session.lastUsedAt != nil)
        #expect(saved.job == record.job)
    }

    @Test(arguments: [AudioFormat.mp3, .m4b]) func realAudioRestoresAndSavesRawTimeAndPreservesReadingPosition(format: AudioFormat) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let data = Data("existing raw locator".utf8)
        let repository = try LibraryRepository(root: root), record = try await realPair(repository, locator: data, format: format)
        let model = IndependentUseModel(id: record.id, mode: .listening, repository: repository)
        await model.open()
        #expect(model.audioReady)
        #expect(model.message == nil)
        #expect(abs(model.time - 1.5) < 0.1)
        #expect(!model.playing)
        await model.close()
        let saved = try await repository.load(record.id)
        #expect(abs((saved.session.audioTime ?? 0) - 1.5) < 0.1)
        #expect(saved.session.readerLocator == data)
        #expect(saved.session.mode == "listening")
        #expect(saved.session.lastUsedAt != nil)
        #expect(saved.job == record.job)
    }

    @Test func periodicCadenceUsesCallbackTimelineNotLaterPersistedSample() {
        var cadence = IndependentAudioSaveCadence(start: 0)
        let first = cadence.shouldSave(at: 4)
        let second = cadence.shouldSave(at: 5)
        let delayedPlayerSample = 5.01
        #expect(delayedPlayerSample > 5)
        let third = cadence.shouldSave(at: 10)
        #expect(!first); #expect(second); #expect(third)
    }

    @Test func actualPageTurnSavesRawLocatorAndDisplayMetadata() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await realPair(repository)
        let model = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await model.open()
        let navigator = try #require(model.navigator)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let prior = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = navigator; window.makeKeyAndVisible()
        defer { window.isHidden = true; prior?.makeKeyAndVisible() }
        for _ in 0..<100 {
            if await navigator.firstVisibleElementLocator() != nil { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(await navigator.firstVisibleElementLocator() != nil)
        func offset(_ navigator: EPUBNavigatorViewController) async -> Double? {
            guard case let .success(value) = await navigator.evaluateJavaScript("scrollX"), let value = value as? Double else { return nil }
            return value
        }
        let initialOffset = try #require(await offset(navigator))
        model.page(true)
        var saved = try await repository.load(record.id)
        for _ in 0..<100 {
            saved = try await repository.load(record.id)
            if saved.session.readerLocator != nil { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(saved.session.readerLocator != nil)
        #expect(saved.session.readerChapter == "First Chapter")
        #expect(saved.session.readerProgression != nil)
        #expect(saved.session.audioTime == 1.5)
        let movedOffset = try #require(await offset(navigator))
        #expect(movedOffset > initialOffset)
        let visibleBefore = try #require(await navigator.firstVisibleElementLocator())
        let savedData = try #require(saved.session.readerLocator)
        let savedJSON = try #require(String(data: savedData, encoding: .utf8))
        let savedLocator = try Locator(jsonString: savedJSON)
        #expect(savedLocator.locations.cssSelector == visibleBefore.locations.cssSelector)
        await model.close()
        window.rootViewController = nil
        let reopened = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await reopened.open()
        let restored = try #require(reopened.navigator)
        window.rootViewController = restored
        let restoreTask = Task { await reopened.restore() }
        for _ in 0..<100 {
            if await restored.firstVisibleElementLocator() != nil { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        await restoreTask.value
        try await Task.sleep(for: .seconds(1))
        let reopenedOffset = try #require(await offset(restored))
        let visibleAfter = try #require(await restored.firstVisibleElementLocator())
        #expect(abs(reopenedOffset - movedOffset) < 1)
        #expect(visibleAfter.locations.cssSelector == visibleBefore.locations.cssSelector)
        await reopened.close()
    }

    @Test(.enabled(if: FileManager.default.fileExists(atPath: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("BookSync-public-alice-diagnostic.epub").path)))
    func publicAlicePageTurnRestoresRenderedViewport() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root)
        let stage = try await repository.beginImport()
        let alice = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("BookSync-public-alice-diagnostic.epub")
        let audio = try #require(Bundle(for: IndependentFixtureToken.self).url(forResource: "AudioPulses", withExtension: "mp3"))
        try FileManager.default.copyItem(at: alice, to: stage.bookURL)
        try FileManager.default.copyItem(at: audio, to: stage.audioURL)
        let record = try await repository.commitImport(stage.id, title: "Public Alice", author: nil, format: .mp3, duration: 4, session: .init(mode: "reading"), job: .init(status: "notPrepared", stage: "notStarted"))
        let gate = IndependentCaptureGate()
        let model = IndependentUseModel(id: record.id, mode: .reading, repository: repository,
                                       captureSentence: { session, navigator, viewport in
            let anchor = await session.firstFullyVisibleSentence(in: navigator, at: viewport)
            _ = await gate.capture()
            return anchor
        })
        await model.open()
        let navigator = try #require(model.navigator)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let previous = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = navigator; window.makeKeyAndVisible()
        defer { window.isHidden = true; previous?.makeKeyAndVisible() }
        func offset(_ nav: EPUBNavigatorViewController) async -> Double? {
            guard case let .success(value) = await nav.evaluateJavaScript("scrollX"), let number = value as? Double else { return nil }; return number
        }
        for _ in 0..<100 {
            if await navigator.firstVisibleElementLocator() != nil { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        let reference = try await PublicationSession.open(file: alice)
        func path(_ nav: EPUBNavigatorViewController) async -> String? {
            guard case let .success(value) = await nav.evaluateJavaScript("decodeURIComponent(location.pathname)") else { return nil }
            return value as? String
        }
        var saved = try await repository.load(record.id)
        var previousLocator: Locator?
        var previousOffset = 0.0
        var previousPath: String?
        var found = false
        for _ in 0..<45 {
            let revision = try await repository.load(record.id).session.eventRevision
            // A new WebKit resource can take longer to load than the exact-
            // capture deadline. First require a genuinely confirmed page turn.
            let turn = try #require(model.page(true))
            try #require(await turn.value)
            for _ in 0..<150 where !gate.entered { try await Task.sleep(for: .milliseconds(20)) }
            try #require(gate.entered)
            for _ in 0..<100 {
                saved = try await repository.load(record.id)
                if saved.session.eventRevision > revision, saved.session.readerLocator != nil, saved.session.sourceAnchor == nil { break }
                try await Task.sleep(for: .milliseconds(20))
            }
            let data = try #require(saved.session.readerLocator)
            let locator = try Locator(jsonString: #require(String(data: data, encoding: .utf8)))
            let currentOffset = try #require(await offset(navigator))
            let currentPath = try #require(await path(navigator))
            if previousLocator?.locations.cssSelector == locator.locations.cssSelector,
               previousPath == currentPath, currentOffset > previousOffset {
                found = true; break
            }
            let anchor = await reference.firstFullyVisibleSentence(in: navigator)
            gate.release(nil)
            for _ in 0..<100 {
                if try await repository.load(record.id).session.sourceAnchor == anchor { break }
                try await Task.sleep(for: .milliseconds(20))
            }
            previousLocator = locator; previousPath = currentPath; previousOffset = currentOffset
        }
        #expect(found)
        let moved = try #require(await offset(navigator))
        let expectedPath = try #require(await path(navigator))
        let expected = try #require(await reference.firstFullyVisibleSentence(in: navigator))
        // Cancel the next real WebKit drag before the confirmed page finishes saving.
        let session = try #require(navigator.delegate as? PublicationSession)
        var cancelled = false
        session.onUserMoveCancelled = { cancelled = true }
        try await pointer("down", at: 100, in: navigator)
        try await pointer("move", at: 80, in: navigator)
        try await pointer("cancel", at: 80, in: navigator)
        for _ in 0..<50 where !cancelled { try await Task.sleep(for: .milliseconds(20)) }
        try #require(cancelled)
        gate.release(nil)
        await model.close(); window.rootViewController = nil
        #expect(try await repository.load(record.id).session.sourceAnchor == expected)
        let reopened = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await reopened.open()
        let restored = try #require(reopened.navigator)
        window.rootViewController = restored
        let restoreTask = Task { await reopened.restore() }
        for _ in 0..<100 {
            if await restored.firstVisibleElementLocator() != nil { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        await restoreTask.value
        try await Task.sleep(for: .seconds(1))
        let result = try #require(await offset(restored))
        let actualPath = try #require(await path(restored))
        let actual = await reference.firstFullyVisibleSentence(in: restored)
        #expect(actualPath == expectedPath)
        #expect(abs(result - moved) < 1)
        #expect(actual == expected)
        await reopened.close()
    }

    private func pointer(_ phase: String, at x: Int, in navigator: EPUBNavigatorViewController) async throws {
        _ = try await navigator.evaluateJavaScript("""
        document.body.dispatchEvent(new PointerEvent('pointer\(phase)', {
            pointerId: 7, pointerType: 'touch', bubbles: true, clientX: \(x), clientY: 60
        }))
        """).get()
    }

    enum DragInterruption: CaseIterable {
        case cancelled, noMovement, repagination, programmatic, restoration, layout
    }

    @Test(arguments: DragInterruption.allCases)
    func interruptedDragDoesNotSaveAUserBookmark(_ interruption: DragInterruption) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await realPair(repository)
        let model = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await model.open()
        let navigator = try #require(model.navigator)
        let session = try #require(navigator.delegate as? PublicationSession)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let previous = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = navigator; window.makeKeyAndVisible()
        defer { window.isHidden = true; previous?.makeKeyAndVisible() }
        for _ in 0..<100 {
            if navigator.viewport != nil, await navigator.firstVisibleElementLocator() != nil { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        let before = try #require(navigator.viewport)
        let renderedBefore = try #require(await session.viewport(in: navigator))
        // Deliver the DOM phases through Readium's actual WebKit input bridge.
        // Native pan takeover is covered separately by the simulator UI swipe.
        var began = false, cancelled = false
        let originalBrowse = session.onUserBrowse
        session.onUserBrowse = { began = true; originalBrowse?() }
        session.onUserMoveCancelled = { cancelled = true }
        try await pointer("down", at: 100, in: navigator)
        try await pointer("move", at: 80, in: navigator)
        for _ in 0..<50 where !began { try await Task.sleep(for: .milliseconds(20)) }
        try #require(began)
        switch interruption {
        case .cancelled:
            try await pointer("cancel", at: 80, in: navigator)
        case .repagination:
            // Late content changes the number of columns, while the original
            // first page and the user's pointer stay in exactly the same place.
            _ = try await navigator.evaluateJavaScript("""
                (() => {
                    const tail = document.createElement("section");
                    for (let i = 0; i < 30; i++) {
                        const p = document.createElement("p"); p.style.breakBefore = "column";
                        p.textContent = "Late layout fixture."; tail.append(p);
                    }
                    document.body.append(tail); window.dispatchEvent(new Event("scroll")); return true;
                })()
                """).get()
            for _ in 0..<40 where navigator.viewport == before { try await Task.sleep(for: .milliseconds(50)) }
            try #require(navigator.viewport != before)
            try #require(await session.viewport(in: navigator) == renderedBefore)
            try await pointer("up", at: 80, in: navigator)
        case .noMovement:
            try await pointer("up", at: 80, in: navigator)
        case .programmatic, .restoration, .layout:
            let origin: ReaderNavigationOrigin = switch interruption {
            case .restoration: .restoration
            case .layout: .layout
            default: .programmatic
            }
            let destination = try #require(session.sentences.last)
            try await session.go(to: destination.id, in: navigator, origin: origin)
            try await pointer("up", at: 80, in: navigator)
            for _ in 0..<40 where navigator.viewport == before { try await Task.sleep(for: .milliseconds(50)) }
            #expect(navigator.viewport != before)
        }
        if interruption == .cancelled || interruption == .noMovement || interruption == .repagination {
            for _ in 0..<65 where !cancelled { try await Task.sleep(for: .milliseconds(50)) }
            #expect(cancelled)
        } else {
            // Leave the superseded completion enough time to report a changed viewport.
            try await Task.sleep(for: .milliseconds(500))
        }
        await model.close()
        let saved = try await repository.load(record.id)
        #expect(saved.session.readerLocator == nil)
        #expect(saved.session.sourceAnchor == nil)
        #expect(saved.session.audioTime == record.session.audioTime)
    }

    @Test func closeAfterDragEndBeforeSettlementSavesStationaryPage() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await realPair(repository)
        let model = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await model.open()
        let navigator = try #require(model.navigator)
        let session = try #require(navigator.delegate as? PublicationSession)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let previous = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = navigator; window.makeKeyAndVisible()
        defer { window.isHidden = true; previous?.makeKeyAndVisible() }
        for _ in 0..<100 {
            if navigator.viewport != nil, await navigator.firstVisibleElementLocator() != nil { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        let before = try #require(navigator.viewport)
        var began = false, ended = false, settled = false
        let observer = navigator.addObserver(.drag(onStart: { _ in began = true; return false },
                                                   onEnd: { _ in ended = true; return false }))
        defer { navigator.removeObserver(observer) }
        let originalSettled = session.onUserSettled
        session.onUserSettled = { settled = true; originalSettled?() }
        try await pointer("down", at: 100, in: navigator)
        try await pointer("move", at: 80, in: navigator)
        for _ in 0..<50 where !began { try await Task.sleep(for: .milliseconds(10)) }
        try #require(began)
        try #require(await navigator.goForward(options: .none))
        for _ in 0..<40 where navigator.viewport == before { try await Task.sleep(for: .milliseconds(50)) }
        try #require(navigator.viewport != before)
        let visible = try #require(await session.firstFullyVisibleSentence(in: navigator))
        // The real page is stationary. Close between Readium's drag-end
        // delivery and the publication session's two settlement samples.
        try await pointer("up", at: 80, in: navigator)
        for _ in 0..<50 where !ended { try await Task.sleep(for: .milliseconds(5)) }
        try #require(ended && !settled)
        let close = model.beginClose()
        let reopened = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await reopened.open()
        #expect(await close.value)
        let saved = try await repository.load(record.id)
        #expect(saved.session.readerLocator != nil)
        #expect(saved.session.sourceAnchor == visible)
        await reopened.close()
    }

    @Test func nextDestinationWaitsForPendingReaderCapture() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await realPair(repository)
        let otherRecord = try await realPair(repository)
        let source = try #require(Bundle(for: IndependentFixtureToken.self).url(forResource: "SourceMapping3", withExtension: "epub"))
        let reference = try await PublicationSession.open(file: source)
        let anchor = try #require(reference.sentences.first?.id)
        let gate = IndependentCaptureGate()
        let reader = IndependentUseModel(id: record.id, mode: .reading, repository: repository,
            captureSentence: { _, _, _ in await gate.capture() })
        await reader.open()
        let navigator = try #require(reader.navigator)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let prior = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = navigator; window.makeKeyAndVisible()
        defer { window.isHidden = true; prior?.makeKeyAndVisible(); gate.release(nil) }
        for _ in 0..<100 {
            if await navigator.firstVisibleElementLocator() != nil { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        reader.page(true)
        for _ in 0..<100 {
            if gate.entered { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(gate.entered)
        let closing = reader.beginClose()
        let listener = IndependentUseModel(id: record.id, mode: .listening, repository: repository)
        let opening = Task { await listener.open() }
        let cancelled = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        let cancelledOpening = Task { await cancelled.open() }
        cancelledOpening.cancel()
        let other = IndependentUseModel(id: otherRecord.id, mode: .listening, repository: repository)
        await other.open()
        #expect(other.audioReady)
        await other.close()
        #expect(listener.loading)
        gate.release(anchor)
        _ = await closing.value; await opening.value; await cancelledOpening.value
        #expect(cancelled.navigator == nil)
        #expect(listener.audioReady)
        #expect(abs(listener.time - 1.5) < 0.1)
        listener.pause()
        await listener.close()
        let saved = try await repository.load(record.id)
        #expect(saved.session.sourceAnchor == anchor)
        #expect(saved.session.mode == "listening")
        #expect(abs((saved.session.audioTime ?? 0) - 1.5) < 0.1)
        #expect(saved.job == record.job)
    }

    @Test func differentViewportCannotSupplyPreviousPagesSentence() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await realPair(repository)
        let gate = IndependentCaptureGate()
        let reader = IndependentUseModel(id: record.id, mode: .reading, repository: repository,
                                       captureSentence: { _, _, _ in await gate.capture() })
        await reader.open()
        let navigator = try #require(reader.navigator)
        let session = try #require(navigator.delegate as? PublicationSession)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let prior = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = navigator; window.makeKeyAndVisible()
        defer { window.isHidden = true; prior?.makeKeyAndVisible(); gate.release(nil) }
        for _ in 0..<100 {
            if await navigator.firstVisibleElementLocator() != nil { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        reader.page(true)
        for _ in 0..<100 where !gate.entered { try await Task.sleep(for: .milliseconds(50)) }
        try #require(gate.entered)
        let confirmed = try #require(await session.firstFullyVisibleSentence(in: navigator))
        try #require(await navigator.goForward(options: .none))
        let different = try #require(await session.firstFullyVisibleSentence(in: navigator))
        try #require(different != confirmed)
        gate.release(different)
        #expect(await reader.beginClose().value == false)
        let saved = try await repository.load(record.id)
        #expect(saved.session.sourceAnchor == nil)
        #expect(saved.session.readerLocator != nil)
    }

    @Test func stalledCaptureTimesOutAndLateResultCannotOverwriteNewMode() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await realPair(repository)
        let gate = IndependentCaptureGate()
        let reader = IndependentUseModel(id: record.id, mode: .reading, repository: repository,
            captureSentence: { _, _, _ in await gate.capture() })
        await reader.open()
        let navigator = try #require(reader.navigator)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let prior = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = navigator; window.makeKeyAndVisible()
        defer { window.isHidden = true; prior?.makeKeyAndVisible(); gate.release(nil) }
        for _ in 0..<100 {
            if await navigator.firstVisibleElementLocator() != nil { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        reader.page(true)
        for _ in 0..<100 {
            if gate.entered { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(gate.entered)
        let closing = reader.beginClose()
        let listener = IndependentUseModel(id: record.id, mode: .listening, repository: repository)
        await listener.open()
        let finished = await closing.value
        #expect(!finished)
        #expect(listener.audioReady)
        #expect(listener.message != nil)
        gate.release("late-anchor")
        await Task.yield()
        listener.pause(); await listener.close()
        let saved = try await repository.load(record.id)
        #expect(saved.session.sourceAnchor == nil)
        #expect(saved.session.mode == "listening")
        #expect(abs((saved.session.audioTime ?? 0) - 1.5) < 0.1)
    }

}
