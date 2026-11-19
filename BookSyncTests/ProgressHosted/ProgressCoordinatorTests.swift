#if DEBUG
import AVFoundation
import BookSyncAlignment
import BookSyncCore
import BookSyncStorage
import Combine
import ReadiumNavigator
import ReadiumShared
import Testing
import UIKit
import WebKit
@testable import BookSync

private final class ProgressBundleToken {}

@Suite(.serialized) @MainActor struct ProgressCoordinatorTests {
    private func seedFixture(in repository: LibraryRepository, scenario: ProgressReviewFixture.Scenario = .switching) async throws -> LibraryRecord {
        let bundle = Bundle(for: ProgressBundleToken.self)
        return try await ProgressReviewFixture.seed(book: #require(bundle.url(forResource: "ReaderControls", withExtension: "epub")),
            audio: #require(bundle.url(forResource: "PlayerTimeline", withExtension: "mp3")), in: repository, scenario: scenario)
    }

    private func withReader(
        scenario: ProgressReviewFixture.Scenario = .switching,
        entryMode: IndependentUseMode = .reading,
        beforeOpen: (LibraryRepository, LibraryRecord) async throws -> Void = { _, _ in },
        capture: @escaping (PublicationSession, EPUBNavigatorViewController, PublicationSession.Viewport) async -> String? = {
            await $0.firstFullyVisibleSentence(in: $1, at: $2)
        },
        _ body: (IndependentUseModel, LibraryRepository, LibraryRecord) async throws -> Void) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root)
        let record = try await seedFixture(in: repository, scenario: scenario)
        try await beforeOpen(repository, record)
        let model = IndependentUseModel(id: record.id, mode: entryMode, repository: repository, experimental: true, captureSentence: capture)
        await model.open()
        try #require(model.coordinator != nil && model.audioReady && !model.playing, "Generated session open \(model.message ?? "no status"), audio ready \(model.audioReady), timing ready \(model.coordinator != nil)")
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        let navigator: EPUBNavigatorViewController = try #require(model.navigator)
        window.rootViewController = navigator
        window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        await model.restore()
        do { try await body(model, repository, record) } catch { await model.close(); throw error }
        await model.close()
    }

    private func visibleHighlight(in reader: EPUBNavigatorViewController) async -> String? {
        let query = """
        (() => { const h = CSS.highlights.get('booksync-current');
          if (!h) return null;
          const r = [...h][0];
          const visible = [...r.getClientRects()].some(b =>
              b.width > 0 && b.height > 0 && b.right > 0 && b.left < innerWidth && b.bottom > 0 && b.top < innerHeight);
          return visible ? (r.startContainer.parentElement?.closest('[id]')?.id ?? '') + '|' + r.toString() : null;
        })()
        """
        return (try? await reader.evaluateJavaScript(query).get()) as? String
    }

    private func waitForReaderState(_ ready: () async -> Bool) async throws -> Bool {
        let deadline = ContinuousClock.now + .seconds(3)
        repeat {
            if await ready() { return true }
            try await Task.sleep(for: .milliseconds(30))
        } while ContinuousClock.now < deadline
        return false
    }

    private func cachedHighlightsAreClear(in reader: EPUBNavigatorViewController) async -> Bool {
        let views = PublicationSession.webViews(in: reader.view)
        guard !views.isEmpty else { return false }
        for view in views {
            let hasHighlight = try? await view.evaluateJavaScript("CSS.highlights?.has('booksync-current') ?? false")
            guard hasHighlight as? Bool == false else { return false }
        }
        return true
    }

    @Test func narrationHighlightsTheVisibleSentenceAtAConfirmedPlayerTime() async throws {
        try await withReader { model, _, _ in
            await model.adopt(.reading)
            let reader = try #require(model.navigator)
            try #require(await model.seekAudio(to: 33)?.value == true)
            try #require(model.coordinator?.progress.authority == .listening)
            try #require(abs(model.time - 33) < 0.02)
            #expect(try await waitForReaderState { await visibleHighlight(in: reader) == "home|Homecoming" },
                    "The trusted Homecoming heading should be highlighted in the visible reader")
        }
    }

    @Test func routeRemovalBeforeFirstMappedSeekDeliveryCancelsPlaybackIntent() async throws {
        try await withReader { model, _, _ in
            await model.adopt(.reading)
            var delivery: CheckedContinuation<Void, Never>?
            model.beforeSeekDelivery = { await withCheckedContinuation { delivery = $0 } }
            defer {
                model.beforeSeekDelivery = nil
                delivery?.resume()
            }
            let listen = model.requestListen(expand: false)
            try #require(try await waitForReaderState { delivery != nil })
            try #require(model.pendingListen && model.seeking && !model.startingPlayback)
            let session = AVAudioSession.sharedInstance()
            NotificationCenter.default.post(name: AVAudioSession.routeChangeNotification, object: session,
                userInfo: [AVAudioSessionRouteChangeReasonKey: AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue])
            #expect(!model.pendingListen)
            let finish = try #require(delivery)
            delivery = nil
            finish.resume()
            await listen.value
            #expect(!model.playing && !model.startingPlayback && !model.seeking)
        }
    }

    @Test func routeRemovalDuringBackgroundRemoteSeekPausesAndRestoresTheVisibleSentence() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            let reader = try #require(model.navigator)
            try #require(await model.seekAudio(to: 10)?.value == true)
            try #require(try await waitForReaderState { await visibleHighlight(in: reader) == "|River Walk" })
            model.togglePlayback()
            try #require(try await waitForReaderState { model.playing })
            model.setSceneActive(false)
            let controls = NowPlayingController.shared
            let owner = try #require(controls.owner)
            var delivery: CheckedContinuation<Void, Never>?
            model.beforeSeekDelivery = { await withCheckedContinuation { delivery = $0 } }
            defer {
                model.beforeSeekDelivery = nil
                delivery?.resume()
            }

            try #require(controls.perform(.seek(33), for: owner))
            try #require(try await waitForReaderState { delivery != nil })
            #expect(model.pendingListen && model.seeking)
            let session = AVAudioSession.sharedInstance()
            // Simulate notification delivery while the native seek result is held.
            for reason in [AVAudioSession.RouteChangeReason.oldDeviceUnavailable, .newDeviceAvailable] {
                NotificationCenter.default.post(name: AVAudioSession.routeChangeNotification, object: session,
                    userInfo: [AVAudioSessionRouteChangeReasonKey: reason.rawValue])
            }
            #expect(!model.pendingListen && !model.startingPlayback)
            let finish = try #require(delivery)
            delivery = nil
            finish.resume()
            try #require(try await waitForReaderState { !model.seeking && abs(model.time - 33) < 0.02 })
            #expect(!model.playing)
            #expect(try await waitForReaderState { await cachedHighlightsAreClear(in: reader) })
            #expect(reader.currentLocation?.href.string.hasSuffix("one.xhtml") == true)
            #expect(await model.writer?.flush() == true)
            #expect(abs((try await repository.load(record.id).session.audioTime ?? 0) - 33) < 0.02)

            model.setSceneActive(true)
            try #require(try await waitForReaderState { await visibleHighlight(in: reader) == "home|Homecoming" })
            await model.requestRead().value
            #expect(model.coordinator?.progress.authority == .reading)
            #expect(!controls.perform(.play, for: owner) && !model.playing)
        }
    }

    @Test func narrationFollowsThePlayerAcrossAGapAtDifferentSpeeds() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            let reader = try #require(model.navigator)
            let initial = try await repository.load(record.id).session
            defer { model.setPlaybackRate(1) }
            for rate in [1.0, 1.5, 2.0] {
                model.pause()
                model.setPlaybackRate(rate)
                #expect(model.playbackRate == rate)
                try #require(await model.seekAudio(to: 25)?.value == true)
                try #require(try await waitForReaderState { await visibleHighlight(in: reader) == "|River Walk" })
                try #require(await model.seekAudio(to: 31.25)?.value == true)
                try #require(try await waitForReaderState { await cachedHighlightsAreClear(in: reader) })
                #expect(model.coordinator?.progress.mappedSentence == nil)
                model.togglePlayback()
                try #require(try await waitForReaderState { await visibleHighlight(in: reader) == "home|Homecoming" })
                let confirmed = try #require(model.player.position)
                let delay = (confirmed - 32) / rate
                // Report the first observable DOM result with its actual player position.
                print("T12 generated cross-chapter 32s boundary at \(rate)×: observed \(confirmed)s media, estimated \(delay)s wall delay")
                #expect(model.playing && delay >= 0 && delay < 1.5)
                #expect(model.navigator === reader)
            }
            model.pause()
            #expect(await model.writer?.flush() == true)
            let saved = try await repository.load(record.id).session
            #expect(saved.readerLocator == initial.readerLocator && saved.sourceAnchor == initial.sourceAnchor)
            #expect(saved.mode == "listening" && (saved.audioTime ?? 0) >= 32 && (saved.audioTime ?? 0) < 35)
        }
    }

    @Test func browserCanReturnToPlayingNarrationOrContinueFromASelection() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            let reader = try #require(model.navigator), session = try #require(model.session)
            try #require(await model.seekAudio(to: 38)?.value == true)
            model.togglePlayback()
            try #require(try await waitForReaderState { await visibleHighlight(in: reader) == "home|Homecoming" && model.playing })
            let baseline = try #require(model.player.position)
            let opening = try #require(model.chapters.first?.children.first)
            await model.navigateToChapter(opening).value
            try #require(try await waitForReaderState { await cachedHighlightsAreClear(in: reader) })
            #expect(model.showsReturnToNarration && model.playing && model.coordinator?.progress.authority == .listening)
            #expect((model.player.position ?? 0) >= baseline && abs((model.player.position ?? 0) - baseline) < 4)
            #expect(reader.currentLocation?.href.string.hasSuffix("one.xhtml") == true)

            try #require(await model.seekAudio(to: 29.5)?.value == true)
            model.returnToNarration()
            #expect(model.showsReturnToNarration && (model.player.position ?? 0) < 32)
            #expect(try await waitForReaderState { await cachedHighlightsAreClear(in: reader) })
            try #require(await model.seekAudio(to: 39)?.value == true)
            #expect(model.showsReturnToNarration && reader.currentLocation?.href.string.hasSuffix("one.xhtml") == true)
            model.returnToNarration()
            try #require(try await waitForReaderState { await visibleHighlight(in: reader) == "home|Homecoming" })
            #expect(!model.showsReturnToNarration && model.playing && abs((model.player.position ?? 0) - 39) < 3)
            #expect(reader.currentLocation?.href.string.hasSuffix("two.xhtml") == true)

            let select = """
            (() => { const n = document.querySelector('p').firstChild;
              const r = document.createRange(); r.selectNodeContents(n);
              const s = getSelection(); s.removeAllRanges(); s.addRange(r); return s.toString(); })()
            """
            let text = "At last the river was still."
            try #require(try await reader.evaluateJavaScript(select).get() as? String == text)
            let chosen = try #require(session.sentences.first { $0.originalText == text })
            await model.continueFromSelection().value
            let selected = try await repository.load(record.id).session
            #expect(!model.playing && !model.showsReturnToNarration && model.coordinator?.progress.authority == .reading)
            #expect(selected.sourceAnchor == chosen.id && selected.mode == "reading")
            #expect((39..<43).contains(selected.audioTime ?? 0))
            #expect(try await waitForReaderState { await cachedHighlightsAreClear(in: reader) })
        }
    }

    @Test func hiddenOrUnconfirmedPositionsCannotDecorateTheReader() async throws {
        try await withReader { model, _, _ in
            await model.adopt(.reading)
            let reader = try #require(model.navigator)
            try #require(await model.seekAudio(to: 10)?.value == true)
            try #require(try await waitForReaderState { await visibleHighlight(in: reader) == "|River Walk" })
            var delivery: CheckedContinuation<Void, Never>?
            model.beforeSeekDelivery = { await withCheckedContinuation { delivery = $0 } }
            defer {
                model.beforeSeekDelivery = nil
                delivery?.resume()
            }
            let seeking = try #require(model.seekAudio(to: 39))
            try #require(try await waitForReaderState { delivery != nil })
            try #require(try await waitForReaderState { await cachedHighlightsAreClear(in: reader) })
            #expect(model.seeking && abs(model.time - 10) < 0.02)
            #expect(reader.currentLocation?.href.string.hasSuffix("one.xhtml") == true)
            model.fullPlayer = true
            let tracked = try #require(delivery)
            delivery = nil
            model.beforeSeekDelivery = nil
            tracked.resume()
            try #require(await seeking.value)
            #expect(abs(model.time - 39) < 0.02 && model.navigator === reader)
            #expect(reader.currentLocation?.href.string.hasSuffix("one.xhtml") == true)
            #expect(await cachedHighlightsAreClear(in: reader))
            model.fullPlayer = false
            try #require(try await waitForReaderState { await visibleHighlight(in: reader) == "home|Homecoming" })
            model.setReaderSceneActive(false)
            try #require(await model.seekAudio(to: 18)?.value == true)
            #expect(try await waitForReaderState { await cachedHighlightsAreClear(in: reader) })
            #expect(reader.currentLocation?.href.string.hasSuffix("two.xhtml") == true)
            model.setReaderSceneActive(true)
            #expect(try await waitForReaderState { await visibleHighlight(in: reader) == "|River Walk" })
            #expect(abs(model.time - 18) < 0.02 && model.navigator === reader)

            model.fullPlayer = true
            try #require(await model.seekAudio(to: 31.65)?.value == true)
            // Hold observer delivery to place reveal between two periodic samples.
            let clockObserver = model.player.onChange
            model.player.onChange = nil
            defer { model.player.onChange = clockObserver }
            model.togglePlayback()
            try #require(try await waitForReaderState { (model.player.position ?? 0) > 32.1 })
            #expect(model.time < 32)
            model.fullPlayer = false
            #expect(try await waitForReaderState { await visibleHighlight(in: reader) == "home|Homecoming" })
        }
    }

    @Test func narrationRetainsTheSameHighlightThroughContinuityAndTurnsToAnExactLaterPage() async throws {
        try await withReader(beforeOpen: { repository, record in
            // Extend only this temporary repository's map. The T11 shared fixture keeps its original timings.
            let book = try await repository.sourceURLs(record.id).book
            let publication = try await PublicationSession.open(file: book)
            let index = try BookAnchorIndex(sentences: publication.sentences.map(AlignmentSentence.init))
            let provenance = try #require(record.map?.provenance)
            let previous = try await repository.loadMap(id: record.id, expected: provenance, index: index)
            let opening = try #require(previous.sentences.first)
            let home = try #require(previous.sentences.last)
            let later = try #require(publication.sentences.last { $0.originalText == "The café lantern shines." })
            let encoded = try JSONSerialization.data(withJSONObject: ["sentenceID": later.id, "start": 16,
                "totalWords": later.words.count, "matchedWords": later.words.count])
            let laterTiming = try JSONDecoder().decode(SentenceTiming.self, from: encoded)
            let spans = [
                AudioSentenceSpan(sentenceID: opening.sentenceID, range: try .init(start: 8, end: 12)),
                AudioSentenceSpan(sentenceID: opening.sentenceID, range: try .init(start: 12, end: 12.4), kind: .sentenceContinuity),
                AudioSentenceSpan(sentenceID: opening.sentenceID, range: try .init(start: 12.4, end: 16)),
                AudioSentenceSpan(sentenceID: later.id, range: try .init(start: 16, end: 26)),
                AudioSentenceSpan(sentenceID: home.sentenceID, range: try .init(start: 32, end: 53)),
            ]
            let extended = try AlignmentMap(provenance: provenance, index: index, sentences: [opening, laterTiming, home], spans: spans)
            _ = try await repository.publishMap(extended.encoded(), id: record.id, expected: provenance,
                                                index: index, terminalJob: record.job)
        }) { model, _, _ in
            await model.adopt(.reading)
            let reader = try #require(model.navigator), session = try #require(model.session)
            defer { model.setPlaybackRate(1) }
            model.setPlaybackRate(1.5)
            try #require(await model.seekAudio(to: 11)?.value == true)
            try #require(try await waitForReaderState { await visibleHighlight(in: reader) == "|River Walk" })
            let beginning = try #require(await session.viewport(in: reader))
            let retain = "(window.booksyncTestHighlight = CSS.highlights.get('booksync-current')) != null"
            try #require(try await reader.evaluateJavaScript(retain).get() as? Bool == true)
            model.togglePlayback()
            try #require(try await waitForReaderState { model.time >= 12.45 })
            let deduplicated = "window.booksyncTestHighlight === CSS.highlights.get('booksync-current')"
            #expect(try await reader.evaluateJavaScript(deduplicated).get() as? Bool == true)
            #expect(model.time < 16)
            try #require(try await waitForReaderState { await visibleHighlight(in: reader) == "second|The café lantern shines." })
            let after = try #require(await session.viewport(in: reader))
            #expect(after.path == beginning.path && !after.isOnSamePage(as: beginning))
            #expect(model.playing && (16..<19).contains(model.player.position ?? 0))
            let preferences = model.readerPreferences
            let layout = ReaderPreferences(fontScale: preferences.fontScale == 1.3 ? 1.1 : 1.3, theme: preferences.theme)
            await model.setReaderPreferences(layout)
            #expect(try await waitForReaderState { await visibleHighlight(in: reader) == "second|The café lantern shines." })
            await model.setReaderPreferences(preferences)
        }
    }

    @Test func inFlightNarrationNavigationYieldsToAContentsCommand() async throws {
        try await withReader { model, _, _ in
            await model.adopt(.reading)
            let reader = try #require(model.navigator), session = try #require(model.session)
            let bend = try #require(model.chapters.first?.children.last)
            var release: CheckedContinuation<Void, Never>?
            var nativeMove: Bool?
            session.submitNarrationResource = { reader, locator in
                await withCheckedContinuation { release = $0 }
                let moved = await reader.go(to: locator, options: .none)
                nativeMove = moved
                return moved
            }
            defer { release?.resume() }
            try #require(await model.seekAudio(to: 33)?.value == true)
            try #require(try await waitForReaderState { release != nil })
            let contents = model.navigateToChapter(bend)
            // Let the queued command run while the canceled native submission is still held.
            try await Task.sleep(for: .milliseconds(200))
            #expect(model.explicitReaderCommand != nil)
            let outstanding = try #require(release)
            release = nil
            outstanding.resume()
            await contents.value
            try #require(try await waitForReaderState { nativeMove != nil })
            let visibleBend = """
            (() => { const b = document.getElementById("bend's")?.getBoundingClientRect();
              return !!b && b.right > 0 && b.left < innerWidth && b.bottom > 0 && b.top < innerHeight; })()
            """
            #expect(try await waitForReaderState { (try? await reader.evaluateJavaScript(visibleBend).get()) as? Bool == true })
            #expect(model.showsReturnToNarration && abs(model.time - 33) < 0.02)
            #expect(await cachedHighlightsAreClear(in: reader))
        }
    }

    @Test func narrationRetriesARejectedResourceSubmission() async throws {
        try await withReader { model, _, _ in
            await model.adopt(.reading)
            let reader = try #require(model.navigator), session = try #require(model.session)
            var attempts = 0
            session.submitNarrationResource = { reader, locator in
                attempts += 1
                if attempts == 1 { return false }
                return await reader.go(to: locator, options: .none)
            }
            try #require(await model.seekAudio(to: 33)?.value == true)
            #expect(try await waitForReaderState { await visibleHighlight(in: reader) == "home|Homecoming" })
            #expect(attempts == 2)
        }
    }

    @Test func returnWaitsForContentsAndCanRetryAFailedPausedRender() async throws {
        try await withReader { model, _, _ in
            await model.adopt(.reading)
            let reader = try #require(model.navigator), session = try #require(model.session)
            let bend = try #require(model.chapters.first?.children.last)
            try #require(await model.seekAudio(to: 33)?.value == true)
            try #require(try await waitForReaderState { await visibleHighlight(in: reader) == "home|Homecoming" })
            var reject = true
            var attempts = 0
            session.submitNarrationResource = { reader, locator in
                attempts += 1
                if reject { return false }
                return await reader.go(to: locator, options: .none)
            }
            let contents = model.navigateToChapter(bend)
            let accepted = try #require(model.explicitReaderCommand)
            model.returnToNarration()
            #expect(model.explicitReaderCommand == accepted)
            await contents.value
            try #require(try await waitForReaderState { attempts > 0 })
            #expect(try await waitForReaderState { model.showsReturnToNarration })
            let lastAttempt = attempts
            try await Task.sleep(for: .milliseconds(200))
            #expect(attempts == lastAttempt && !model.playing)
            reject = false
            model.returnToNarration()
            #expect(try await waitForReaderState { await visibleHighlight(in: reader) == "home|Homecoming" })
            #expect(!model.showsReturnToNarration && abs(model.time - 33) < 0.02)
        }
    }

    @Test func continueRejectsASelectionDisplacedByAnIssuedNarrationJump() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            let reader = try #require(model.navigator), session = try #require(model.session)
            var release: CheckedContinuation<Void, Never>?
            var nativeMove: Bool?
            session.submitNarrationResource = { reader, locator in
                await withCheckedContinuation { release = $0 }
                let moved = await reader.go(to: locator, options: .none)
                nativeMove = moved
                return moved
            }
            defer { release?.resume() }
            try #require(await model.seekAudio(to: 33)?.value == true)
            try #require(try await waitForReaderState { release != nil })
            model.togglePlayback()
            try #require(try await waitForReaderState { model.playing })
            let original = try await repository.load(record.id).session
            @MainActor func select(_ selector: String) async throws -> String? {
                let script = """
                (() => { const n = document.querySelector('\(selector)')?.firstChild;
                  if (!n) return null;
                  const r = document.createRange(); r.selectNodeContents(n);
                  const s = getSelection(); s.removeAllRanges(); s.addRange(r); return s.toString(); })()
                """
                return try await reader.evaluateJavaScript(script).get() as? String
            }
            try #require(try await select("#first em") == "café")
            let openingSelection = try #require(await session.selectedPosition(in: reader))
            #expect(session.sentences.first(where: { $0.id == openingSelection.1 })?.originalText == "The café lantern shines.")
            let displaced = model.continueFromSelection()
            // Let a working native resolver reach the wait before the platform completes the issued jump.
            let deadline = ContinuousClock.now + .milliseconds(750)
            while model.explicitReaderCommand != nil && ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(20))
            }
            #expect(model.explicitReaderCommand != nil && model.playing)
            let outstanding = try #require(release)
            release = nil
            outstanding.resume()
            await displaced.value
            try #require(try await waitForReaderState { nativeMove == true && reader.currentLocation?.href.string.hasSuffix("two.xhtml") == true })
            let after = try await repository.load(record.id).session
            #expect(model.playing && model.coordinator?.progress.authority == .listening)
            #expect(after.sourceAnchor == original.sourceAnchor && after.readerLocator == original.readerLocator)
            #expect(model.savedSentenceFeedback == nil)

            let text = "At last the river was still."
            try #require(try await select("p") == text)
            let chosen = try #require(session.sentences.first { $0.originalText == text })
            await model.continueFromSelection().value
            let committed = try await repository.load(record.id).session
            #expect(!model.playing && model.coordinator?.progress.authority == .reading)
            #expect(committed.sourceAnchor == chosen.id && committed.mode == "reading")
            #expect((committed.audioTime ?? 0) >= 33 && model.savedSentenceFeedback != nil)
        }
    }

    @Test func adoptionAndMappedChapterSwitchPreserveExactOriginalTime() async throws {
        try await withReader { model, repository, record in
            let nativeReader = model.navigator
            #expect(model.coordinator?.adopted == false)
            await model.adopt(.reading)
            let adopted = try await repository.load(record.id).session
            #expect(adopted.audioTime == 39 && adopted.resumeTime == 8)
            #expect(adopted.synchronization?.mapGeneration == record.map?.generation)
            let next = try #require(model.chapters.first { $0.title == "Homecoming" })
            // Listen joins a registered chapter change, including the final exact source capture.
            let moving = model.navigateToChapter(next)
            await model.requestListen(expand: true).value
            await moving.value
            try #require(model.coordinator?.progress.authority == .listening)
            #expect(abs(model.time - 32) < 1.0)
            model.pause()
            #expect(await model.seekAudio(to: 39.625)?.value == true)
            await model.requestRead().value
            let read = try await repository.load(record.id).session
            #expect(read.mode == "reading" && read.canonicalSentence == read.sourceAnchor)
            #expect(abs((read.resumeTime ?? 0) - 39.625) < 0.01)
            #expect(nativeReader === model.navigator && !model.playing)
            await model.requestListen(expand: false).value
            #expect(abs(model.time - 39.625) < 0.2)
            #expect(!model.fullPlayer)
            model.pause()
            let first = try #require(model.chapters.first?.children.first)
            await model.navigateToChapter(first).value
            #expect(model.coordinator?.progress.authority == .listening)
            await model.requestRead().value
            await model.navigateToChapter(first).value
            await model.requestListen(expand: true).value
            #expect(abs(model.time - 8) < 1)
            #expect(nativeReader === model.navigator)
        }
    }

    @Test(arguments: [false, true]) func lateSeekNeverStartsAfterPauseOrRead(readMode: Bool) async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            var delivery: CheckedContinuation<Void, Never>?
            model.beforeSeekDelivery = { await withCheckedContinuation { delivery = $0 } }
            let listen = model.requestListen(expand: true)
            for _ in 0..<150 where delivery == nil { try await Task.sleep(for: .milliseconds(20)) }
            let resume = try #require(delivery)
            let read = readMode ? model.requestRead() : nil
            if !readMode { model.pause() }
            resume.resume()
            await listen.value
            await read?.value
            #expect(!model.playing && !model.startingPlayback)
            #expect(model.coordinator?.progress.authority == (readMode ? .reading : .listening))
            let saved = try await repository.load(record.id).session
            #expect(abs((saved.audioTime ?? 0) - 8) < 0.02)
            #expect(readMode ? saved.audioTime == saved.resumeTime : saved.resumeTime == nil)
        }
    }

    @Test func gapOffersIndependentPositionWithoutReplacingLastTrusted() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            #expect(model.coordinator?.progress.authority == .reading)
            await model.requestListen(expand: true).value
            model.pause()
            #expect(await model.seekAudio(to: 29.5)?.value == true)
            await model.requestRead().value
            let choice = try #require(model.unavailableSwitch)
            #expect(choice.target == .reading && !model.playing)
            #expect(choice.nearby?.time == 32)
            #expect(choice.context.contains("Current listening position at 0:30."))
            #expect(choice.context.contains("Saved reading position in River Walk."))
            #expect(choice.context.contains("Last matched reading passage in River Walk at 0:08."))
            let gap = try await repository.load(record.id).session
            #expect(gap.canonicalSentence == nil && gap.lastTrustedSentence != nil && gap.audioTime == 29.5)
            model.useIndependentPosition(choice)
            #expect(await model.writer?.flush() == true)
            let independent = try await repository.load(record.id).session
            #expect(independent.synchronization == nil && independent.audioTime == 29.5)
            #expect(independent.sourceAnchor == gap.sourceAnchor)
        }
    }
    @Test func malformedCurrentGenerationReAdoptsAcrossInterruptedReset() async throws {
        try await withReader(beforeOpen: { repository, record in
            var broken = record.session
            broken.mode = "listening"
            broken.synchronization = .init(mapGeneration: try #require(record.map?.generation), revision: 7)
            broken.eventRevision += 1
            _ = try await repository.updateSession(record.id, session: broken, expectedEventRevision: record.session.eventRevision)
        }) { model, repository, record in
            try #require(model.coordinator?.adopted == false)
            var delivery: CheckedContinuation<Void, Never>?
            model.beforeNextSessionWrite { await withCheckedContinuation { delivery = $0 } }
            let first = Task { await model.adopt(.reading) }
            for _ in 0..<150 where delivery == nil { try await Task.sleep(for: .milliseconds(20)) }
            let release = try #require(delivery)
            model.pause()
            release.resume()
            await first.value
            let cleared = try await repository.load(record.id).session
            #expect(cleared.synchronization == nil && cleared.sourceAnchor == record.session.sourceAnchor)
            #expect(cleared.audioTime == 39 && !model.playing)
            await model.adopt(.reading)
            let repaired = try await repository.load(record.id).session
            #expect(repaired.synchronization?.revision == 1)
            #expect(repaired.synchronization?.mapGeneration == record.map?.generation)
            #expect(repaired.sourceAnchor == record.session.sourceAnchor && repaired.audioTime == 39)
            #expect(repaired.canonicalSentence == repaired.sourceAnchor && repaired.resumeTime == 8)
        }
    }

    @Test func replacementDuringFirstAdoptionCannotAutoplayOrChangeTheNewGeneration() async throws {
        try await withReader { model, repository, record in
            let state = try #require(model.coordinator)
            let session = try #require(model.session)
            let index = try BookAnchorIndex(sentences: session.sentences.map(AlignmentSentence.init))
            let replacement = try await repository.publishMap(state.map.encoded(), id: record.id, expected: state.map.provenance,
                                                              index: index, terminalJob: record.job)
            await model.adopt(.listening)
            try #require(model.writingFailed)
            #expect(!model.playing && !model.startingPlayback)
            let retained = try await repository.load(record.id)
            #expect(retained.session == record.session && retained.map == replacement.map)
            await model.close()
            let reopened = IndependentUseModel(id: record.id, mode: .listening, repository: repository, experimental: true)
            await reopened.open()
            #expect(reopened.coordinator?.generation == replacement.map?.generation)
            #expect(reopened.coordinator?.adopted == false && !reopened.playing)
            await reopened.close()
        }
    }

    @Test func verifiedRawPageInvalidatesExactResumeBeforeCaptureAndListenCanBeCancelled() async throws {
        var delivery: CheckedContinuation<Void, Never>?
        try await withReader(capture: { session, nav, viewport in
            await withCheckedContinuation { delivery = $0 }
            return await session.firstFullyVisibleSentence(in: nav, at: viewport)
        }) { model, repository, record in
            await model.adopt(.reading)
            await model.requestListen(expand: false).value
            model.pause()
            #expect(await model.seekAudio(to: 14.75)?.value == true)
            await model.requestRead().value
            try #require((try await repository.load(record.id)).session.resumeTime == 14.75)
            // On the actual opening page, Previous produces no accepted move.
            _ = await model.page(false)?.value
            await model.refreshReaderLayout(preferences: model.readerPreferences)
            #expect((try await repository.load(record.id)).session.resumeTime == 14.75)
            let move = try #require(model.page(true))
            let listen = model.requestListen(expand: false)
            try #require(await move.value)
            for _ in 0..<150 where delivery == nil { try await Task.sleep(for: .milliseconds(20)) }
            let release = try #require(delivery)
            #expect(await model.writer?.flush() == true)
            let raw = try await repository.load(record.id).session
            #expect(raw.readerLocator != nil && raw.sourceAnchor == nil && raw.resumeTime == nil)
            #expect(raw.canonicalSentence == nil && raw.lastTrustedSentence == record.session.sourceAnchor)
            #expect(raw.audioTime == 14.75 && !model.playing)
            model.pause()
            release.resume()
            await listen.value
            for _ in 0..<150 where model.readerSavePending { try await Task.sleep(for: .milliseconds(20)) }
            #expect(await model.writer?.flush() == true)
            let current = try await repository.load(record.id).session
            #expect(current.sourceAnchor != nil && current.canonicalSentence == nil)
            #expect(current.mode == "reading" && current.audioTime == 14.75 && !model.playing)
        }
    }

    @Test func playingClockPersistsAndColdOpenWaitsForExplicitEntry() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            await model.requestListen(expand: false).value
            let deadline = ContinuousClock.now + .seconds(7)
            var saved = try await repository.load(record.id).session
            while (saved.audioTime ?? 0) < 11 && ContinuousClock.now < deadline {
                try await Task.sleep(for: .milliseconds(100))
                saved = try await repository.load(record.id).session
            }
            #expect(model.playing && !model.fullPlayer)
            #expect((saved.audioTime ?? 0) > 11 && saved.canonicalSentence == record.session.sourceAnchor)
            model.pause()
            #expect(await model.seekAudio(to: 38.875)?.value == true)
            let window = try #require(model.navigator?.view.window)
            await model.close()
            let restored = IndependentUseModel(id: record.id, mode: .reading, repository: repository, experimental: true)
            await restored.open()
            let nav: EPUBNavigatorViewController = try #require(restored.navigator)
            window.rootViewController = nav
            await restored.restore()
            #expect(restored.coordinator?.adopted == true && !restored.playing && !restored.startingPlayback)
            await restored.enterFromDetails()
            let position = try await repository.load(record.id).session
            #expect(position.mode == "reading" && position.audioTime == position.resumeTime)
            #expect(abs((position.resumeTime ?? 0) - 38.875) < 0.01)
            let rendered = await restored.session?.firstFullyVisibleSentence(in: nav)
            #expect(rendered == position.canonicalSentence)
            await restored.close()
        }
    }

    @Test(arguments: [IndependentUseMode.listening, .reading])
    func failedAudioOpenExposesOnlyAWritableReader(mode: IndependentUseMode) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root)
        let record = try await seedFixture(in: repository)
        var saved = record.session
        saved.canonicalSentence = saved.sourceAnchor
        saved.lastTrustedSentence = saved.sourceAnchor
        saved.resumeTime = 8
        saved.synchronization = .init(mapGeneration: try #require(record.map?.generation), revision: 1)
        saved.eventRevision += 1
        _ = try await repository.updateSession(record.id, session: saved, expectedEventRevision: record.session.eventRevision)

        let audio = try await repository.sourceURLs(record.id).audio
        let model = IndependentUseModel(id: record.id, mode: mode, repository: repository, experimental: true)
        var audioRemoved = false
        let removeAudioAfterValidation = model.$coordinator.sink { state in
            guard state?.adopted == true else { return }
            #expect(model.loading && model.writer == nil)
            // Once the actual map is validated, make only this test's imported audio unavailable.
            audioRemoved = (try? FileManager.default.removeItem(at: audio)) != nil
        }
        await model.open()
        removeAudioAfterValidation.cancel()

        try #require(audioRemoved && !model.loading && !model.audioReady)
        #expect(model.coordinator == nil)
        if mode == .listening {
            #expect(model.navigator == nil && model.session == nil && model.writer == nil)
            #expect(model.fullPlayer && model.message?.hasPrefix("Unable to open this audiobook.") == true)
            #expect(try await repository.load(record.id).session == saved)
        } else {
            #expect(model.navigator != nil && model.writer != nil && model.independentMode == .reading)
            #expect(!model.fullPlayer && model.message?.hasPrefix("Audio is unavailable.") == true)
        }
        await model.close()
    }

    @Test func olderPageCaptureCannotTakeAuthorityFromANewerPlayingSeek() async throws {
        var delivery: CheckedContinuation<Void, Never>?
        try await withReader(capture: { session, nav, viewport in
            let anchor = await session.firstFullyVisibleSentence(in: nav, at: viewport)
            await withCheckedContinuation { delivery = $0 }
            return anchor
        }) { model, repository, record in
            defer { delivery?.resume() }
            await model.adopt(.reading)
            let move = try #require(model.page(true))
            try #require(await move.value)
            for _ in 0..<150 where delivery == nil { try await Task.sleep(for: .milliseconds(20)) }
            let release = try #require(delivery)
            delivery = nil
            let listen = model.requestListen(expand: false)
            #expect(await model.seekAudio(to: 38.25)?.value == true)
            for _ in 0..<80 where !model.playing { try await Task.sleep(for: .milliseconds(20)) }
            #expect(model.playing)
            release.resume()
            await listen.value
            for _ in 0..<80 where model.readerSavePending { try await Task.sleep(for: .milliseconds(20)) }
            #expect(await model.writer?.flush() == true)
            let saved = try await repository.load(record.id).session
            #expect(model.playing && saved.mode == "listening")
            #expect(saved.sourceAnchor == nil && saved.readerLocator != nil)
            #expect(saved.canonicalSentence == model.coordinator?.map.sentence(at: 38.25))
            #expect((saved.audioTime ?? 0) >= 38.2)
        }
    }

    @Test func pauseDuringBookOpenDisarmsDetailsListen() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            let window = try #require(model.navigator?.view.window)
            var delivery: CheckedContinuation<Void, Never>?
            model.beforeNextSessionWrite { await withCheckedContinuation { delivery = $0 } }
            let closing = model.beginClose()
            for _ in 0..<100 where delivery == nil { try await Task.sleep(for: .milliseconds(10)) }
            let release = try #require(delivery)
            let next = IndependentUseModel(id: record.id, mode: .listening, repository: repository, experimental: true)
            var began = false
            let opening = Task {
                began = true
                await next.open()
            }
            while !began { await Task.yield() }
            next.pause()
            release.resume()
            _ = await closing.value
            await opening.value
            window.rootViewController = next.navigator
            await next.restore()
            await next.enterFromDetails()
            for _ in 0..<25 { try await Task.sleep(for: .milliseconds(10)) }
            let saved = try await repository.load(record.id).session
            #expect(!next.playing && !next.startingPlayback && saved.mode == "reading")
            #expect(saved.audioTime == 39 && saved.resumeTime == 8)
            await next.requestListen(expand: false).value
            for _ in 0..<80 where !next.playing { try await Task.sleep(for: .milliseconds(20)) }
            #expect(next.playing && abs(next.time - 8) < 1)
            await next.close()
        }
    }

    @Test func rawPlaybackResumesInGapAfterStaying() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            #expect(await model.seekAudio(to: 29.5)?.value == true)
            await model.requestRead().value
            let choice = try #require(model.unavailableSwitch)
            #expect(choice.target == .reading)
            model.dismissUnavailableSwitch(choice)
            model.togglePlayback()
            for _ in 0..<100 where !model.playing { try await Task.sleep(for: .milliseconds(20)) }
            #expect(model.playing && model.unavailableSwitch == nil)
            model.pause()
            #expect(await model.writer?.flush() == true)
            let saved = try await repository.load(record.id).session
            #expect(saved.mode == "listening" && saved.synchronization?.mapGeneration == record.map?.generation)
            #expect(saved.canonicalSentence == nil && saved.lastTrustedSentence != nil)
            #expect((saved.audioTime ?? 0) >= 29.5 && (saved.audioTime ?? 0) < 32)
        }
    }

    @Test func preparedEOFReplayRequiresCurrentConfirmedRewind() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            #expect(await model.seekAudio(to: model.duration)?.value == true)
            var delivery: CheckedContinuation<Void, Never>?
            model.beforeSeekDelivery = { await withCheckedContinuation { delivery = $0 } }
            model.togglePlayback()
            for _ in 0..<100 where delivery == nil { try await Task.sleep(for: .milliseconds(20)) }
            let gate = try #require(delivery, "Replay must issue a native rewind.")
            #expect(model.coordinator?.progress.snapshot.pendingSeekTarget == 0 && !model.playing)
            model.pause()
            gate.resume()
            model.beforeSeekDelivery = nil
            for _ in 0..<100 where model.seeking { try await Task.sleep(for: .milliseconds(20)) }
            #expect(!model.playing)
            #expect(await model.seekAudio(to: model.duration)?.value == true)
            model.togglePlayback()
            for _ in 0..<120 where !model.playing { try await Task.sleep(for: .milliseconds(20)) }
            #expect(model.playing && model.time < 1)
            model.pause()
            #expect(await model.writer?.flush() == true)
            let saved = try await repository.load(record.id).session
            #expect(saved.canonicalSentence == nil && saved.synchronization?.mapGeneration == record.map?.generation)
            #expect((saved.audioTime ?? 60) < 1)
        }
    }

    @Test func layoutDoesNotPromoteAnOrphanReadingAnchor() async throws {
        try await withReader(beforeOpen: { repository, record in
            var saved = record.session
            saved.sourceAnchor = "orphan-reading-anchor"
            saved.eventRevision += 1
            _ = try await repository.updateSession(record.id, session: saved, expectedEventRevision: record.session.eventRevision)
        }) { model, repository, record in
            await model.refreshReaderLayout()
            await model.adopt(.reading)
            await model.requestListen(expand: true).value
            #expect(model.coordinator?.progress.mappedSentence == nil && !model.playing)
            let choice = try #require(model.unavailableSwitch)
            #expect(choice.target == .listening && choice.position == nil && choice.nearby == nil)
            #expect(await model.writer?.flush() == true)
            let saved = try await repository.load(record.id).session
            #expect(saved.sourceAnchor == "orphan-reading-anchor" && saved.audioTime == 39)
            #expect(saved.resumeTime == nil && saved.canonicalSentence == nil)
            // The inactive raw reader ID remains history after selecting a valid audio authority.
            var audio = try #require(model.coordinator)
            audio.adoptListening(39)
            var audioSession = saved
            audio.write(to: &audioSession)
            let reopened = try ProgressCoordinator(map: audio.map, generation: audio.generation, saved: audioSession)
            #expect(reopened.adopted && reopened.progress.readerSentence == nil)
            #expect(reopened.progress.mappedSentence == audio.map.sentence(at: 39))
            #expect(audioSession.sourceAnchor == "orphan-reading-anchor")
            model.unavailableSwitch = nil
            await model.navigateToChapter(try #require(model.chapters.last)).value
            await model.requestListen(expand: true).value
            #expect(abs(model.time - 32) < 0.2 && model.coordinator?.progress.authority == .listening)
        }
    }

    @Test(arguments: [false, true]) func firstGapAdoptionSeparatesSavedPositionFromBookOpening(hasSavedReader: Bool) async throws {
        try await withReader(beforeOpen: { repository, record in
            var saved = record.session
            saved.audioTime = 29.5
            if !hasSavedReader { saved.sourceAnchor = nil }
            saved.eventRevision += 1
            _ = try await repository.updateSession(record.id, session: saved, expectedEventRevision: record.session.eventRevision)
        }) { model, repository, record in
            await model.adopt(.listening)
            let choice = try #require(model.unavailableSwitch)
            #expect(choice.target == .reading && choice.hasSavedPosition == hasSavedReader)
            #expect(choice.context.contains { $0.hasPrefix("Saved reading position") } == hasSavedReader)
            #expect(await model.writer?.flush() == true)
            let saved = try await repository.load(record.id).session
            #expect(saved.lastUsedAt != nil && saved.mode == "listening")
            #expect(saved.sourceAnchor == (hasSavedReader ? record.session.sourceAnchor : nil) && saved.audioTime == 29.5)
            #expect(saved.canonicalSentence == nil && saved.synchronization?.mapGeneration == record.map?.generation)
        }
    }

    @Test func openingListenAtAnUnmappedPositionWaitsForAnExplicitReadSwitch() async throws {
        try await withReader(entryMode: .listening, beforeOpen: { repository, record in
            var saved = record.session
            saved.audioTime = 3
            saved.sourceAnchor = nil
            saved.eventRevision += 1
            _ = try await repository.updateSession(record.id, session: saved, expectedEventRevision: record.session.eventRevision)
        }) { model, repository, record in
            await model.enterFromDetails()
            await model.adopt(.listening)

            #expect(model.fullPlayer)
            #expect(model.unavailableSwitch == nil, "Opening Listen must not start a reading switch.")
            #expect(!model.playing && model.player.position == 3)
            let saved = try await repository.load(record.id).session
            #expect(saved.mode == "listening" && saved.audioTime == 3 && saved.canonicalSentence == nil)

            await model.requestRead().value
            let requested = try #require(model.unavailableSwitch)
            #expect(requested.target == .reading && requested.position == .audio(3))
            #expect(!requested.hasSavedPosition && requested.nearby?.time == 8)
            #expect(model.player.position == 3 && !model.playing)
        }
    }

    @Test func supersededDetailsRequestDoesNotPromptWhenAdoptingAnUnmappedReader() async throws {
        try await withReader(scenario: .lowConfidence, entryMode: .listening) { model, _, _ in
            await model.enterFromDetails()
            model.pause()
            await model.adopt(.reading)

            #expect(model.coordinator?.progress.authority == .reading)
            #expect(model.coordinator?.progress.mappedSentence == nil && !model.playing)
            #expect(model.unavailableSwitch == nil, "A superseded Listen request must not present a format switch.")
        }
    }

    @Test(arguments: [2.0, 29.5]) func confirmedAudioGapRequiresAnExplicitNearbyRead(time: Double) async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            let reader = try #require(model.navigator)
            try #require(await model.seekAudio(to: time)?.value == true)
            #expect(try await waitForReaderState { await cachedHighlightsAreClear(in: reader) })
            await model.requestRead().value
            let choice = try #require(model.unavailableSwitch)
            let expectedTime = time < 8 ? 8.0 : 32.0
            #expect(choice.position == .audio(time) && choice.nearby?.time == expectedTime)
            let before = try await repository.load(record.id).session
            #expect(before.canonicalSentence == nil && before.sourceAnchor == record.session.sourceAnchor && before.audioTime == time)
            model.dismissUnavailableSwitch(choice)
            #expect(model.useMatchedPassage(choice) == nil)
            #expect(model.player.position == time && !model.playing)
            await model.requestRead().value
            let confirmed = try #require(model.unavailableSwitch)
            await model.useMatchedPassage(confirmed)?.value
            let opened = try await repository.load(record.id).session
            #expect(opened.mode == "reading" && opened.canonicalSentence == confirmed.nearby?.sentence)
            #expect(opened.sourceAnchor == opened.canonicalSentence && opened.resumeTime == expectedTime)
            #expect(opened.audioTime == time && model.player.position == time && !model.playing)
            #expect(reader.currentLocation?.href.string.hasSuffix(time < 8 ? "one.xhtml" : "two.xhtml") == true)
            #expect(try await waitForReaderState { await cachedHighlightsAreClear(in: reader) })
        }
    }

    @Test func lowConfidenceReadUsesNativeSeekOnlyAfterAnExplicitChoice() async throws {
        try await withReader(scenario: .lowConfidence) { model, repository, record in
            await model.adopt(.reading)
            #expect(model.unavailableSwitch == nil)
            await model.requestListen(expand: true).value
            let choice = try #require(model.unavailableSwitch)
            #expect(choice.target == .listening && choice.nearby?.time == 8)
            #expect(choice.context.contains("Saved listening position at 0:39."))
            #expect(model.player.position == 39 && !model.playing)
            var delivery: CheckedContinuation<Void, Never>?
            model.beforeSeekDelivery = { await withCheckedContinuation { delivery = $0 } }
            defer { model.beforeSeekDelivery = nil; delivery?.resume() }
            let switching = try #require(model.useMatchedPassage(choice))
            try #require(try await waitForReaderState { delivery != nil })
            let seeking = try await repository.load(record.id).session
            #expect(!model.playing && model.seeking && model.time == 39)
            #expect(seeking.audioTime == 39 && seeking.sourceAnchor == record.session.sourceAnchor)
            let gate = try #require(delivery)
            delivery = nil
            gate.resume()
            await switching.value
            #expect(try await waitForReaderState { model.playing })
            let opened = try await repository.load(record.id).session
            #expect(opened.mode == "listening" && opened.audioTime == 8)
            #expect(opened.synchronization?.pendingSeekTarget == nil && opened.sourceAnchor == record.session.sourceAnchor)
        }
    }

    @Test func nearbyMatchesRespectTimeAndSourceDistance() async throws {
        try await withReader { model, _, _ in
            let state = try #require(model.coordinator)
            let source = try #require(model.session).sentences
            let index = try BookAnchorIndex(sentences: source.map(AlignmentSentence.init))
            let first = try #require(state.map.sentences.first)
            let second = try #require(state.map.sentences.last)
            let gapped = try AlignmentMap(provenance: state.map.provenance, index: index, sentences: [first, second], spans: [
                AudioSentenceSpan(sentenceID: first.sentenceID, range: try AudioTimeRange(start: 8, end: 10)),
                AudioSentenceSpan(sentenceID: second.sentenceID, range: try AudioTimeRange(start: 32, end: 40)),
            ])
            let sparse = try AlignmentMap(provenance: state.map.provenance, index: index, sentences: [first], spans: [gapped.spans[0]])
            let tied = try ProgressCoordinator(map: gapped, generation: UUID(), saved: .init(mode: "reading"))
            let bounded = try ProgressCoordinator(map: sparse, generation: UUID(), saved: .init(mode: "reading"))
            #expect(tied.nearbyPassage(at: .audio(20), in: source)?.time == 32)
            #expect(bounded.nearbyPassage(at: .audio(38), in: source)?.time == 8)
            #expect(bounded.nearbyPassage(at: .audio(38.1), in: source) == nil)
            #expect(tied.nearbyPassage(at: .reading(source[5].id), in: source)?.time == 8)
            #expect(tied.nearbyPassage(at: .reading(source[6].id), in: source) == nil)
            let lastBeforeHome = try #require(source.firstIndex { $0.id == second.sentenceID }) - 1
            #expect(tied.nearbyPassage(at: .reading(source[lastBeforeHome].id), in: source) == nil)
        }
    }

    @Test(arguments: [false, true]) func unmatchedReadingOpensSavedAudioOrItsBeginningIndependently(hasSavedAudio: Bool) async throws {
        try await withReader(scenario: .lowConfidence, beforeOpen: { repository, record in
            if !hasSavedAudio {
                var saved = record.session
                saved.audioTime = nil
                saved.eventRevision += 1
                _ = try await repository.updateSession(record.id, session: saved, expectedEventRevision: record.session.eventRevision)
            }
        }) { model, repository, record in
            await model.adopt(.reading)
            await model.requestListen(expand: true).value
            let choice = try #require(model.unavailableSwitch)
            #expect(choice.hasSavedPosition == hasSavedAudio)
            #expect(choice.context.contains { $0.hasPrefix("Saved listening position") } == hasSavedAudio)
            model.useIndependentPosition(choice)
            #expect(await model.writer?.flush() == true)
            let opened = try await repository.load(record.id).session
            #expect(opened.mode == "listening" && opened.synchronization == nil)
            #expect(opened.audioTime == (hasSavedAudio ? 39 : nil))
            #expect(opened.sourceAnchor == record.session.sourceAnchor && model.player.position == (hasSavedAudio ? 39 : 0) && !model.playing)
        }
    }

    @Test func reflowWhileFlushingAnEarlierWriteDisarmsRecoveryBeforeAnySeek() async throws {
        try await withReader(scenario: .lowConfidence) { model, repository, record in
            await model.adopt(.reading)
            await model.requestListen(expand: true).value
            let choice = try #require(model.unavailableSwitch)
            var writing: CheckedContinuation<Void, Never>?
            model.beforeNextSessionWrite { await withCheckedContinuation { writing = $0 } }
            defer { writing?.resume() }
            model.persistProgress()
            try #require(try await waitForReaderState { writing != nil })
            let pending = try #require(model.useMatchedPassage(choice))
            await model.refreshReaderLayout()
            let gate = try #require(writing)
            writing = nil
            gate.resume()
            await pending.value
            let saved = try await repository.load(record.id).session
            #expect(saved.sourceAnchor == record.session.sourceAnchor && saved.mode == "reading" && saved.audioTime == 39)
            #expect(saved.synchronization?.pendingSeekTarget == nil)
            #expect(model.player.position == 39 && !model.playing && !model.seeking && !model.pendingListen)
        }
    }

    @Test(arguments: [false, true]) func staleGapChoiceCannotUseAReplacedMap(afterNativeMove: Bool) async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            let reader = try #require(model.navigator)
            try #require(await model.seekAudio(to: 29.5)?.value == true)
            await model.requestRead().value
            let choice = try #require(model.unavailableSwitch)
            let state = try #require(model.coordinator)
            let source = try #require(model.session).sentences
            let index = try BookAnchorIndex(sentences: source.map(AlignmentSentence.init))
            let current = try await repository.load(record.id)
            let bytes = try state.map.encoded()
            let startingResource = try #require(reader.currentLocation?.href.string)
            #expect(startingResource.hasSuffix("one.xhtml"))
            var movedToCandidate = false
            var changedGeneration: UUID?
            if afterNativeMove {
                model.mappedReadLocator = { navigator in
                    movedToCandidate = navigator.currentLocation?.href.string.hasSuffix("two.xhtml") == true
                    let changed = try? await repository.publishMap(bytes, id: record.id, expected: state.map.provenance,
                        index: index, terminalJob: current.job)
                    changedGeneration = changed?.map?.generation
                    return nil
                }
            } else {
                let changed = try await repository.publishMap(bytes, id: record.id, expected: state.map.provenance,
                    index: index, terminalJob: current.job)
                changedGeneration = changed.map?.generation
            }
            await model.useMatchedPassage(choice)?.value
            let generation = try #require(changedGeneration)
            #expect(generation != choice.generation && movedToCandidate == afterNativeMove)
            if afterNativeMove {
                #expect(model.unavailableSwitch?.nearby == nil)
                #expect(try await waitForReaderState { reader.currentLocation?.href.string == startingResource })
            }
            let after = try await repository.load(record.id).session
            #expect(after == current.session)
            #expect(model.player.position == 29.5 && !model.playing && model.coordinator?.progress.authority == .listening)
        }
    }

    @Test func backgroundingPausedAudioDoesNotOverwriteAPendingMatchedRead() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            try #require(await model.seekAudio(to: 29.5)?.value == true)
            await model.requestRead().value
            let choice = try #require(model.unavailableSwitch)
            try #require(!model.playing && model.coordinator?.progress.authority == .listening)
            var writing: CheckedContinuation<Void, Never>?
            defer { writing?.resume() }
            model.beforeNextSessionWrite { await withCheckedContinuation { writing = $0 } }
            let recovery = try #require(model.useMatchedPassage(choice))
            try #require(try await waitForReaderState { writing != nil })
            model.setSceneActive(false)
            let finish = try #require(writing)
            writing = nil
            finish.resume()
            await recovery.value
            #expect(await model.writer?.flush() == true)
            let saved = try await repository.load(record.id).session
            #expect(!model.writingFailed && model.coordinator?.progress.authority == .reading)
            #expect(saved.mode == "reading" && saved.sourceAnchor == choice.nearby?.sentence)
            #expect(saved.audioTime == 29.5 && !model.playing)
        }
    }

    @Test func recoveryReadRemainsProvisionalUntilItsWriterAcceptsTheMap() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            try #require(await model.seekAudio(to: 29.5)?.value == true)
            await model.requestRead().value
            let choice = try #require(model.unavailableSwitch)
            let reader = try #require(model.navigator)
            let state = try #require(model.coordinator)
            let source = try #require(model.session).sentences
            let index = try BookAnchorIndex(sentences: source.map(AlignmentSentence.init))
            let current = try await repository.load(record.id)
            let bytes = try state.map.encoded()
            let previousAnchor = model.readerAnchor
            let previousLocation = reader.currentLocation?.href
            var waiting: CheckedContinuation<Void, Never>?
            defer { waiting?.resume() }
            model.beforeNextSessionWrite { await withCheckedContinuation { waiting = $0 } }
            let recovery = try #require(model.useMatchedPassage(choice))
            try #require(try await waitForReaderState { waiting != nil })
            #expect(reader.currentLocation?.href.string.hasSuffix("two.xhtml") == true)
            #expect(model.coordinator?.progress.authority == .listening && model.readerAnchor == previousAnchor)
            _ = try await repository.publishMap(bytes, id: record.id, expected: state.map.provenance,
                index: index, terminalJob: current.job)
            let gate = try #require(waiting)
            waiting = nil
            gate.resume()
            await recovery.value
            #expect(try await waitForReaderState { reader.currentLocation?.href == previousLocation })
            #expect(model.coordinator?.progress.authority == .listening && model.readerAnchor == previousAnchor)
            #expect(model.player.position == 29.5 && !model.playing)
            #expect(try await repository.load(record.id).session == current.session)
        }
    }

    @Test func reflowDuringReadRecoveryRestoresTheEarlierViewport() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            try #require(await model.seekAudio(to: 29.5)?.value == true)
            await model.requestRead().value
            let choice = try #require(model.unavailableSwitch)
            let reader = try #require(model.navigator)
            let saved = try await repository.load(record.id).session
            let previousLocation = reader.currentLocation?.href
            var locating: CheckedContinuation<Void, Never>?
            defer { locating?.resume() }
            model.mappedReadLocator = { navigator in
                await withCheckedContinuation { locating = $0 }
                return await navigator.firstVisibleElementLocator()
            }
            let recovery = try #require(model.useMatchedPassage(choice))
            try #require(try await waitForReaderState { locating != nil })
            #expect(reader.currentLocation?.href.string.hasSuffix("two.xhtml") == true)
            await model.refreshReaderLayout()
            let gate = try #require(locating)
            locating = nil
            gate.resume()
            await recovery.value
            #expect(try await waitForReaderState { reader.currentLocation?.href == previousLocation })
            #expect(model.coordinator?.progress.authority == .listening && model.player.position == 29.5 && !model.playing)
            #expect(try await repository.load(record.id).session == saved)
        }
    }

    @Test func reflowJoinsAnAcceptedReadRecoveryBeforeTakingItsAnchor() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            try #require(await model.seekAudio(to: 29.5)?.value == true)
            await model.requestRead().value
            let choice = try #require(model.unavailableSwitch)
            let initial = model.readerPreferences
            var changed = initial
            changed.fontScale = initial.fontScale == 1.2 ? 1 : 1.2
            var writing: CheckedContinuation<Void, Never>?
            defer { writing?.resume(); ReaderPreferencesStore().save(initial) }
            model.beforeNextSessionWrite { await withCheckedContinuation { writing = $0 } }
            let recovery = try #require(model.useMatchedPassage(choice))
            try #require(try await waitForReaderState { writing != nil })
            let reflow = Task { await model.setReaderPreferences(changed) }
            try #require(try await waitForReaderState { model.refreshingReaderLayout })
            // Allow the native layout request to begin while the writer stays held.
            try await Task.sleep(for: .milliseconds(250))
            #expect(model.readerPreferences == initial && model.coordinator?.progress.authority == .listening)
            let gate = try #require(writing)
            writing = nil
            gate.resume()
            await recovery.value
            await reflow.value
            let saved = try await repository.load(record.id).session
            #expect(model.readerPreferences == changed && model.coordinator?.progress.authority == .reading)
            #expect(saved.sourceAnchor == choice.nearby?.sentence && saved.audioTime == 29.5)
            #expect(model.navigator?.currentLocation?.href.string.hasSuffix("two.xhtml") == true)
        }
    }

    @Test func aNewerExplicitReaderPositionSurvivesTransportDuringRecoveryWrite() async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            try #require(await model.seekAudio(to: 29.5)?.value == true)
            await model.requestRead().value
            let choice = try #require(model.unavailableSwitch)
            let reader = try #require(model.navigator)
            let chosenText = "At last the river was still."
            let chosen = try #require(model.session?.sentences.first { $0.originalText == chosenText })
            var writing: CheckedContinuation<Void, Never>?
            defer { writing?.resume() }
            model.beforeNextSessionWrite { await withCheckedContinuation { writing = $0 } }
            let recovery = try #require(model.useMatchedPassage(choice))
            try #require(try await waitForReaderState { writing != nil })
            let select = """
            (() => { const n = document.querySelector('p').firstChild;
              const r = document.createRange(); r.selectNodeContents(n);
              const s = getSelection(); s.removeAllRanges(); s.addRange(r); return s.toString(); })()
            """
            try #require(try await reader.evaluateJavaScript(select).get() as? String == chosenText)
            let selecting = model.continueFromSelection()
            try #require(try await waitForReaderState { model.readerAnchor == chosen.id })
            let chosenLocator = try #require(model.writer?.session.readerLocator)
            let newest = try #require(model.seekAudio(to: 10))
            let gate = try #require(writing)
            writing = nil
            gate.resume()
            await recovery.value
            await selecting.value
            try #require(await newest.value)
            let saved = try await repository.load(record.id).session
            #expect(saved.mode == "listening" && saved.audioTime == 10)
            #expect(saved.sourceAnchor == chosen.id && saved.readerLocator == chosenLocator)
        }
    }

    @Test(arguments: [false, true]) func mappedReadClearsUnusableLocatorAndPreviousChapter(wrongResource: Bool) async throws {
        try await withReader { model, repository, record in
            await model.adopt(.reading)
            let opening = try #require(model.chapters.first?.children.first)
            await model.navigateToChapter(opening).value
            let old = try #require(model.savedRawLocator)
            #expect(await model.seekAudio(to: 39.75)?.value == true)
            model.mappedReadLocator = { _ in wrongResource ? old : nil }
            await model.requestRead().value
            let saved = try await repository.load(record.id).session
            #expect(saved.mode == "reading" && saved.resumeTime == 39.75)
            #expect(saved.canonicalSentence == model.coordinator?.map.sentence(at: 39.75))
            #expect(saved.sourceAnchor == saved.canonicalSentence)
            #expect(saved.readerLocator == nil && saved.readerChapter == nil && saved.readerProgression == nil)
        }
    }

}
#endif
