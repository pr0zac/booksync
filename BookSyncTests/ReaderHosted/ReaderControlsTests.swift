import BookSyncStorage
import ReadiumNavigator
import ReadiumShared
import SwiftUI
import Testing
import UIKit
import WebKit
@testable import BookSync

private final class ReaderFixtureToken {}

@MainActor private final class ReaderRangeProbe: NSObject, WKScriptMessageHandler {
    let received: () -> Void
    init(_ received: @escaping () -> Void) { self.received = received }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        received()
    }
}

@Suite(.serialized) @MainActor struct ReaderControlsTests {
    private func pair(in repository: LibraryRepository) async throws -> LibraryRecord {
        let bundle = Bundle(for: ReaderFixtureToken.self)
        let staging = try await repository.beginImport()
        for (name, ext, destination) in [("ReaderControls", "epub", staging.bookURL), ("AudioPulses", "mp3", staging.audioURL)] {
            try FileManager.default.copyItem(at: #require(bundle.url(forResource: name, withExtension: ext)), to: destination)
        }
        return try await repository.commitImport(staging.id, title: "Generated reader controls", author: nil,
            format: .mp3, duration: 4, session: SessionSnapshot(mode: "reading", audioTime: 1.5),
            job: JobSnapshot(status: "notPrepared", stage: "notStarted"))
    }

    private func navigator(in controller: UIViewController) -> EPUBNavigatorViewController? {
        if let reader = controller as? EPUBNavigatorViewController { return reader }
        return controller.children.compactMap { navigator(in: $0) }.first
    }

    private func select(_ selector: String, in navigator: EPUBNavigatorViewController) async throws {
        let js = """
        (() => { const node = document.querySelector('\(selector)').firstChild;
          const r = document.createRange(); r.selectNodeContents(node);
          const s = getSelection(); s.removeAllRanges(); s.addRange(r); return s.toString(); })()
        """
        let result = try await navigator.evaluateJavaScript(js).get()
        try #require(result as? String == "café")
    }

    @Test func nativeActionSavesTheSecondInlineOccurrence() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await pair(in: repository)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: NavigationStack {
            IndependentUseView(bookID: record.id, mode: .reading, repository: repository)
        })
        window.rootViewController = host; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        for _ in 0..<160 where navigator(in: host) == nil { try await Task.sleep(for: .milliseconds(50)) }
        let reader = try #require(navigator(in: host)), session = try #require(reader.delegate as? PublicationSession)
        let repeated = session.sentences.filter { $0.originalText == "The café lantern shines." }
        try #require(repeated.count == 2)
        try await session.go(to: repeated[1].id, in: reader, origin: .programmatic)
        try await select("#second em", in: reader)
        let action = NSSelectorFromString("continueFromSelection:")
        var responder: UIResponder? = reader
        while let candidate = responder, !candidate.responds(to: action) { responder = candidate.next }
        _ = responder?.perform(action, with: nil)
        for _ in 0..<40 {
            if try await repository.load(record.id).session.sourceAnchor != nil { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        let saved = try await repository.load(record.id)
        #expect(saved.session.sourceAnchor == repeated[1].id)
        #expect(saved.session.readerLocator != nil)
        #expect(saved.session.audioTime == 1.5)
        #expect(saved.job == record.job)

        // Rotate the actual UIKit scene hosting the ordinary SwiftUI reader.
        // Two consecutive settled probes avoid accepting the outgoing portrait page.
        let visible = """
        (() => { const r=document.querySelector('#second em')?.getBoundingClientRect();
          return innerWidth > innerHeight && r && r.left >= -1 && r.right <= innerWidth+1 &&
                 r.top >= -1 && r.bottom <= innerHeight+1; })()
        """
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
        defer { scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait)) }
        var seen = 0
        for _ in 0..<60 {
            let result = try? await reader.evaluateJavaScript(visible).get()
            seen = result as? Bool == true ? seen + 1 : 0
            if seen >= 4 { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(seen >= 4)
        #expect(try await repository.load(record.id).session == saved.session)
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait))
        var portrait = 0
        for _ in 0..<80 {
            let page = try? await reader.evaluateJavaScript("innerHeight > innerWidth").get()
            portrait = window.bounds.height > window.bounds.width && page as? Bool == true ? portrait + 1 : 0
            if portrait >= 5 { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(portrait >= 5)
    }

    @Test func savedSelectionFeedbackMarksOnlyTheCommittedSentence() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await pair(in: repository)
        let model = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await model.open()
        let nav = try #require(model.navigator), session = try #require(nav.delegate as? PublicationSession)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let prior = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = nav; window.makeKeyAndVisible()
        defer { window.isHidden = true; prior?.makeKeyAndVisible() }
        await model.restore()
        await model.navigateToChapter(try #require(model.chapters.first?.children.last)).value
        func marked() async throws -> [String] {
            let js = """
            (() => { const marker = CSS.highlights.get('booksync-saved'); if (!marker) return [];
              return [...marker].flatMap(range => [range.startContainer.parentElement.closest('p').id,
                                                   range.endContainer.parentElement.closest('p').id, range.toString()]); })()
            """
            return try #require(try await nav.evaluateJavaScript(js).get() as? [String])
        }
        let before = try await repository.load(record.id)
        let viewport = try #require(await session.viewport(in: nav))
        try await select("#second em", in: nav)
        await model.continueFromSelection().value
        let firstFeedback = try #require(model.savedSentenceFeedback)
        #expect(try await marked() == ["second", "second", "The café lantern shines."])
        #expect(await session.viewport(in: nav) == viewport)
        let saved = try await repository.load(record.id)
        #expect(saved.session.eventRevision == before.session.eventRevision + 1)
        #expect(saved.session.audioTime == before.session.audioTime && saved.job == before.job)
        #expect(try await nav.evaluateJavaScript("CSS.highlights.has('booksync-current')").get() as? Bool == false)

        // A later selection owns its own expiry and range on this same page.
        try await Task.sleep(for: .seconds(2))
        let next = try #require(try await nav.evaluateJavaScript("""
            (() => { const node=document.querySelector('#next').firstChild, r=document.createRange();
              r.setStart(node, 0); r.setEnd(node, 2); const s=getSelection(); s.removeAllRanges(); s.addRange(r);
              return node.data; })()
            """).get() as? String)
        await model.continueFromSelection().value
        let nextFeedback = try #require(model.savedSentenceFeedback)
        #expect(firstFeedback != nextFeedback)
        session.clearSavedSelection(firstFeedback, in: nav)
        try await Task.sleep(for: .milliseconds(1800))
        #expect(model.savedSentenceFeedback == nextFeedback)
        #expect(try await marked() == ["next", "next", next])
        let second = try await repository.load(record.id)
        #expect(second.session.eventRevision == saved.session.eventRevision + 1)
        try await Task.sleep(for: .seconds(2))
        #expect(model.savedSentenceFeedback == nil)
        #expect(try await marked().isEmpty)
        #expect(try await repository.load(record.id).session == second.session)
        #expect(await session.viewport(in: nav) == viewport)

        // A competing durable revision rejects this writer's next update.
        let newer = IndependentSessionWriter(id: record.id, repository: repository, session: second.session)
        newer.opened(.reading)
        try #require(await newer.close())
        let durable = try await repository.load(record.id)
        try await select("#second em", in: nav)
        await model.continueFromSelection().value
        #expect(try await marked().isEmpty)
        #expect(model.savedSentenceFeedback == nil)
        #expect(model.message?.contains("Unable to save") == true)
        #expect(try await repository.load(record.id).session == durable.session)
        #expect(await model.beginClose().value == false)
    }

    @Test func appearanceSurvivesStoreRecreation() throws {
        let name = "BookSync.T09." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = ReaderPreferencesStore(defaults: defaults)
        #expect(store.load() == ReaderPreferences())
        store.save(ReaderPreferences(fontScale: 1.6, theme: .dark))
        #expect(ReaderPreferencesStore(defaults: defaults).load() == ReaderPreferences(fontScale: 1.6, theme: .dark))
        let key = try #require(defaults.persistentDomain(forName: name)?.keys.first)
        defaults.set(Data([0, 1]), forKey: key)
        #expect(store.load() == ReaderPreferences())
        defaults.set(try JSONEncoder().encode(ReaderPreferences(fontScale: -4, theme: .dark)), forKey: key)
        #expect(store.load() == ReaderPreferences())
    }

    @Test func contentsSelectionAndReflowUseExactSource() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let name = "BookSync.T09." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = ReaderPreferencesStore(defaults: defaults)
        let repository = try LibraryRepository(root: root), record = try await pair(in: repository)
        func open() async -> IndependentUseModel {
            let reader = IndependentUseModel(id: record.id, mode: .reading, repository: repository, preferencesStore: store)
            await reader.open()
            return reader
        }
        let model = await open(), reader = try #require(model.navigator)
        let session = try #require(reader.delegate as? PublicationSession)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = reader; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        await model.restore()
        func visible(_ selector: String, in nav: EPUBNavigatorViewController) async throws -> Bool {
            let js = """
            (() => { const node = document.querySelector(\(String(decoding: try JSONEncoder().encode(selector), as: UTF8.self)));
              if (!node) return false;
              const r = document.createRange(); r.selectNodeContents(node); const b = r.getBoundingClientRect();
              return b.width > 0 && b.left >= -1 && b.right <= innerWidth + 1 && b.bottom <= innerHeight + 1 && b.top >= -1; })()
            """
            return try await nav.evaluateJavaScript(js).get() as? Bool == true
        }
        let group = try #require(model.chapters.first)
        #expect(group.title == "Part One" && group.link == nil)
        #expect(group.children.map(\.title) == ["River Walk", "Lantern Bend"])
        let bend = try #require(group.children.last), home = try #require(model.chapters.last)
        await model.navigateToChapter(home).value
        #expect(try await visible("#home", in: reader))
        await model.navigateToChapter(bend).value
        #expect(try await visible("#second em", in: reader))
        // The fragment can render while a UIKit transition still blocks the
        // embedded web view. The actual generated text must receive touches.
        let pointJS = "(() => { const r=document.querySelector('#second em').getBoundingClientRect(); return [r.x+r.width/2,r.y+r.height/2]; })()"
        let point = try #require(try await reader.evaluateJavaScript(pointJS).get() as? [Double])
        func webViews(_ view: UIView) -> [WKWebView] {
            (view as? WKWebView).map { [$0] } ?? view.subviews.flatMap(webViews)
        }
        let interactive = webViews(reader.view).contains { web in
            let target = web.convert(CGPoint(x: point[0], y: point[1]), to: window)
            guard let hit = window.hitTest(target, with: nil), hit.isDescendant(of: web) else { return false }
            return web.configuration.preferences.isTextInteractionEnabled
        }
        #expect(interactive)
        #expect(try await reader.evaluateJavaScript("getComputedStyle(document.querySelector('#second em')).webkitUserSelect !== 'none'").get() as? Bool == true)
        let afterContents = try await repository.load(record.id).session
        #expect(afterContents.sourceAnchor != nil)
        #expect(afterContents.readerLocator != nil)
        for href in ["EPUB/one.xhtml#missing", "../one.xhtml", "https://example.invalid/one.xhtml", "EPUB/nav.xhtml"] {
            let invalid = ReaderChapter(id: href, title: "Unavailable", link: Link(href: href), children: [])
            await model.navigateToChapter(invalid).value
            #expect(model.message != nil)
            #expect(try await repository.load(record.id).session == afterContents)
        }
        await model.navigateToChapter(bend).value
        let beforeSelection = try await repository.load(record.id).session
        let multi = """
        (() => { const r = document.createRange(); r.setStart(document.querySelector('#second em').firstChild, 1);
          r.setEnd(document.querySelector('#next').firstChild, 4); const s=getSelection(); s.removeAllRanges(); s.addRange(r); return s.rangeCount; })()
        """
        _ = try await reader.evaluateJavaScript(multi).get()
        await model.continueFromSelection().value
        #expect(model.message != nil)
        #expect(try await repository.load(record.id).session == beforeSelection)
        _ = try await reader.evaluateJavaScript("getSelection().collapseToStart()").get()
        await model.continueFromSelection().value
        #expect(model.message != nil)
        #expect(try await repository.load(record.id).session == beforeSelection)
        // The visual aside sits inside the sentence's outer boundaries but it
        // contributes no indexed text. Publishing its enclosing sentence is wrong.
        let aside = """
        (() => { const em=document.querySelector('#second em'), span=document.createElement('span');
          span.setAttribute('aria-hidden','true'); span.textContent='Extra'; em.appendChild(span);
          const r=document.createRange(); r.selectNodeContents(span); const s=getSelection();
          s.removeAllRanges(); s.addRange(r); return s.toString(); })()
        """
        try #require(try await reader.evaluateJavaScript(aside).get() as? String == "Extra")
        await model.continueFromSelection().value
        #expect(try await repository.load(record.id).session == beforeSelection)
        _ = try await reader.evaluateJavaScript("document.querySelector('#second em span').remove()").get()

        // An old range whose source text changed must fail the exact-source proof.
        _ = try await reader.evaluateJavaScript("document.querySelector('#second').lastChild.data = ' no longer matches.'").get()
        try await select("#second em", in: reader)
        await model.continueFromSelection().value
        #expect(model.message != nil)
        #expect(try await repository.load(record.id).session == beforeSelection)
        _ = try await reader.evaluateJavaScript("document.querySelector('#second').lastChild.data = ' lantern shines.'").get()
        let repeated = session.sentences.filter { $0.originalText == "The café lantern shines." }
        try #require(repeated.count == 2)
        // A stale unrelated midpoint must not invalidate a verified target elsewhere.
        _ = try await reader.evaluateJavaScript("""
          for (const p of document.querySelectorAll('p:not([id])')) {
              if (p.firstChild?.nodeType === 3) p.firstChild.replaceData(0,1,'Z');
          }
          """).get()
        try await select("#second em", in: reader)
        await model.continueFromSelection().value
        let selected = try await repository.load(record.id)
        _ = try await reader.evaluateJavaScript("""
          for (const p of document.querySelectorAll('p:not([id])')) {
              if (p.firstChild?.nodeType === 3) p.firstChild.replaceData(0,1,'A');
          }
          """).get()
        #expect(selected.session.sourceAnchor == repeated[1].id)
        #expect(selected.session.readerLocator != nil && selected.session.eventRevision == beforeSelection.eventRevision + 1)
        #expect(selected.session.audioTime == 1.5 && selected.job == record.job && selected.map == record.map)
        let bodySize = "parseFloat(getComputedStyle(document.body).fontSize)"
        let initialSize = try #require(try await reader.evaluateJavaScript(bodySize).get() as? Double)
        let intermediate = Task { await model.setReaderPreferences(.init(fontScale: 1.4, theme: .light)) }
        for _ in 0..<100 where model.readerPreferences.fontScale != 1.4 { await Task.yield() }
        try #require(model.readerPreferences.fontScale == 1.4)
        await model.setReaderPreferences(.init(fontScale: 1.8, theme: .dark))
        await intermediate.value
        let size = try #require(try await reader.evaluateJavaScript(bodySize).get() as? Double)
        #expect(size > initialSize * 1.5)
        #expect(try await reader.evaluateJavaScript("document.documentElement.style.getPropertyValue('--USER__appearance')").get() as? String == "readium-night-on")
        let layout = try await reader.evaluateJavaScript("JSON.stringify([scrollX,innerWidth,innerHeight,document.querySelector('#second em').getBoundingClientRect().toJSON()])").get()
        #expect(try await visible("#second em", in: reader), "Reflow \(layout), source \(session.lastResolutionCode), message \(model.message ?? "none")")
        #expect(try await repository.load(record.id).session == selected.session)
        #expect(model.savedSentenceFeedback == nil)
        #expect(try await reader.evaluateJavaScript("CSS.highlights.has('booksync-saved')").get() as? Bool == false)
        #expect(await model.beginClose().value)
        let reopened = await open(), other = try #require(reopened.navigator)
        window.rootViewController = other
        await reopened.restore()
        #expect(reopened.readerPreferences == ReaderPreferences(fontScale: 1.8, theme: .dark))
        #expect(try await visible("#second em", in: other))
        #expect(try await repository.load(record.id).session.sourceAnchor == repeated[1].id)
        await reopened.close()
    }


    @Test func layoutWaitsForConfirmedCaptureAndSelectionSupersedesAnOlderCapture() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let suite = "BookSync.T09." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let repository = try LibraryRepository(root: root), record = try await pair(in: repository)
        var held: CheckedContinuation<Void, Never>?
        var captured: String?
        var capturedGeometry = ""
        let model = IndependentUseModel(id: record.id, mode: .reading, repository: repository,
            preferencesStore: ReaderPreferencesStore(defaults: defaults)) { session, navigator, viewport in
            let result = await session.firstFullyVisibleSentence(in: navigator, at: viewport)
            captured = result
            let actual = await session.viewport(in: navigator)
            capturedGeometry = "confirmed \(viewport), actual \(String(describing: actual))"
            await withCheckedContinuation { held = $0 }
            return result
        }
        await model.open()
        let reader = try #require(model.navigator), session = try #require(reader.delegate as? PublicationSession)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = reader; window.makeKeyAndVisible()
        defer { held?.resume(); window.isHidden = true; old?.makeKeyAndVisible() }
        await model.restore()
        func turnAndHold(_ stage: String) async throws -> String {
            model.page(true)
            for _ in 0..<120 where held == nil { try await Task.sleep(for: .milliseconds(50)) }
            try #require(held != nil, "\(stage) capture did not start; last viewport \(capturedGeometry)")
            return try #require(captured, "\(stage) \(capturedGeometry)")
        }
        let id = try await turnAndHold("before appearance")
        let initial = model.readerPreferences
        let superseded = Task { await model.setReaderPreferences(.init(fontScale: 1.4, theme: .dark)) }
        try await Task.sleep(for: .milliseconds(100))
        let request = session.navigationRequest
        for (phase, x) in [("down", 100), ("move", 80), ("cancel", 80)] {
            _ = try await reader.evaluateJavaScript("""
            document.body.dispatchEvent(new PointerEvent('pointer\(phase)', {
                pointerId:7, pointerType:'touch', bubbles:true, clientX:\(x), clientY:60
            }))
            """).get()
        }
        for _ in 0..<50 where session.navigationRequest == request { try await Task.sleep(for: .milliseconds(20)) }
        try #require(session.navigationRequest != request)
        await superseded.value
        #expect(model.readerPreferences == initial && ReaderPreferencesStore(defaults: defaults).load() == initial)
        #expect(try await reader.evaluateJavaScript("parseFloat(document.documentElement.style.getPropertyValue('--USER__fontSize'))").get() as? Double == 100)
        await model.setReaderPreferences(.init(fontScale: 1.6, theme: .light))
        #expect(model.message != nil)
        #expect(model.readerPreferences == initial)
        #expect(ReaderPreferencesStore(defaults: defaults).load() == initial)
        let layout = Task { await model.setReaderPreferences(.init(fontScale: 1.6, theme: .light)) }
        try await Task.sleep(for: .milliseconds(150))
        let scale = "parseFloat(document.documentElement.style.getPropertyValue('--USER__fontSize'))"
        #expect(try await reader.evaluateJavaScript(scale).get() as? Double == 100)
        held?.resume(); held = nil
        await layout.value
        let saved = try await repository.load(record.id).session
        #expect(model.message == nil)
        #expect(saved.sourceAnchor == id)
        let sentence = try #require(session.sentences.first { $0.id == id })
        let query = try PreciseSentenceScript.make(sentence: sentence, scroll: false, follow: false, query: true)
        let result = try #require(try await reader.evaluateJavaScript(query).get() as? [String: Any])
        #expect(result["ok"] as? Bool == true)
        #expect(try await reader.evaluateJavaScript(scale).get() as? Double == 160)
        let oldCapture = try await turnAndHold("before explicit selection")
        let second = try #require(session.sentences.last { $0.originalText == "The café lantern shines." })
        try #require(oldCapture != second.id)
        try await session.restoreReaderAnchor(second.id, in: reader, origin: .programmatic, whileCurrent: { true })
        try await select("#second em", in: reader)
        let settled = try #require(await session.viewport(in: reader))
        try await Task.sleep(for: .milliseconds(100))
        try #require(await session.viewport(in: reader) == settled)
        try #require(try await reader.evaluateJavaScript("getSelection().anchorNode?.parentElement === document.querySelector('#second em')").get() as? Bool == true)
        await model.continueFromSelection().value
        let selected = try await repository.load(record.id).session
        #expect(selected.sourceAnchor == second.id)
        held?.resume(); held = nil
        #expect(await model.beginClose().value)
        #expect(try await repository.load(record.id).session == selected)
    }


    @Test func systemThemeFollowsTheReadingWindowWithoutSavingProgress() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let suite = "BookSync.T09." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let repository = try LibraryRepository(root: root), record = try await pair(in: repository)
        let model = IndependentUseModel(id: record.id, mode: .reading, repository: repository,
                                      preferencesStore: ReaderPreferencesStore(defaults: defaults))
        await model.open()
        let navigator = try #require(model.navigator)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = .dark
        window.rootViewController = ReaderHostController(navigator: navigator, model: model)
        window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        await model.restore()
        let snapshot = try await repository.load(record.id).session
        let appearance = "document.documentElement.style.getPropertyValue('--USER__appearance')"
        #expect(try await navigator.evaluateJavaScript(appearance).get() as? String == "readium-night-on")
        window.overrideUserInterfaceStyle = .light
        var isLight = false
        for _ in 0..<60 {
            if try await navigator.evaluateJavaScript(appearance).get() as? String == "" { isLight = true; break }
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(isLight)
        #expect(try await repository.load(record.id).session == snapshot)
        #expect(model.readerPreferences.theme == .system)
        await model.close()
    }


    @Test func rawContentsTargetSurvivesReopenWithoutAnIndexedSentenceOnItsPage() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await pair(in: repository)
        func open() async -> IndependentUseModel {
            let model = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
            await model.open()
            return model
        }
        let first = await open(), nav = try #require(first.navigator)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = nav; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        await first.restore()
        let target = try #require(first.chapters.first?.children.last)
        // Display a generated illustration alone on the same mid-resource
        // fragment page. Its ID survives when the original EPUB is reopened.
        _ = try await nav.evaluateJavaScript("""
          (() => { const heading=document.getElementById("bend's");
              const graphic=document.createElementNS('http://www.w3.org/2000/svg','svg');
              graphic.setAttribute('width','80'); graphic.setAttribute('height','80');
              heading.replaceChildren(graphic); heading.style.breakAfter='column';
              return true; })()
          """).get()
        let session = try #require(nav.delegate as? PublicationSession)
        let verified = try await session.openChapter(#require(target.link), in: nav)
        try #require(await nav.goForward(options: .none))
        await #expect(throws: PublicationSessionError.self) { try await session.position(at: verified, in: nav) }
        await first.navigateToChapter(target).value
        let saved = try await repository.load(record.id).session
        #expect(first.message == nil)
        #expect(saved.readerLocator != nil && saved.sourceAnchor == nil)
        #expect(await first.beginClose().value)
        let second = await open(), restored = try #require(second.navigator)
        window.rootViewController = restored
        await second.restore()
        let visible = "(() => { const r=document.getElementById(\"bend's\").getBoundingClientRect(); return r.left>=0 && r.right<=innerWidth+1 && scrollX>0; })()"
        #expect(try await restored.evaluateJavaScript(visible).get() as? Bool == true)
        #expect(try await repository.load(record.id).session.readerLocator == saved.readerLocator)
        await second.close()
    }

    @Test(arguments: [false, true], [false, true]) func immediateBackJoinsExplicitUserAction(selection: Bool, layout: Bool) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await pair(in: repository)
        let model = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await model.open()
        let nav = try #require(model.navigator), session = try #require(nav.delegate as? PublicationSession)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = nav; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        await model.restore()
        let destination = try #require(model.chapters.first?.children.last)
        let exact = try #require(session.sentences.last { $0.originalText == "The café lantern shines." })
        if selection {
            try await session.go(to: exact.id, in: nav, origin: .programmatic)
            try await select("#second em", in: nav)
        }
        let command = selection ? model.continueFromSelection() : model.navigateToChapter(destination)
        if layout { await model.refreshReaderLayout() }
        let closing = model.beginClose()
        let reopened = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await reopened.open()
        await command.value
        #expect(await closing.value)
        let saved = try await repository.load(record.id).session
        #expect(saved.readerLocator != nil)
        if selection { #expect(saved.sourceAnchor == exact.id) }
        let reopenedNavigator = try #require(reopened.navigator)
        window.rootViewController = reopenedNavigator
        await reopened.restore()
        let visible = "(() => { const r=document.querySelector('#second em').getBoundingClientRect(); return r.left>=-1 && r.right<=innerWidth+1 && scrollX>0; })()"
        #expect(try await reopened.navigator?.evaluateJavaScript(visible).get() as? Bool == true)
        await reopened.close()
    }


    @Test func unrelatedUnresolvedImageLetterDoesNotExcludeTheSelectedSentence() async throws {
        let url = try #require(Bundle(for: ReaderFixtureToken.self).url(forResource: "SourceMapping3", withExtension: "epub"))
        let indexed = try await PublicationSession.open(file: url)
        let before = try #require(indexed.sentences.first { $0.originalText == "Repeat." })
        let image = try #require(indexed.sentences.first { $0.originalText == "WHEN the blue lantern glowed." })
        let after = try #require(indexed.sentences.first { $0.originalText == "A café 🌙 gleamed." })
        let session = PublicationSession(publication: indexed.publication, sentences: [before, image, after])
        let nav = try session.makeNavigator()
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = nav; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        try await session.go(to: after.id, in: nav, origin: .programmatic)
        let selected = try await nav.evaluateJavaScript("""
        (() => { document.getElementById('letter').style.opacity='0';
          const node=document.getElementById('dropcap').lastChild, start=node.data.indexOf('gleamed');
          const r=document.createRange(); r.setStart(node,start); r.setEnd(node,start+7);
          const s=getSelection(); s.removeAllRanges(); s.addRange(r); return s.toString(); })()
        """).get()
        try #require(selected as? String == "gleamed")
        #expect(await session.selectedPosition(in: nav)?.1 == after.id)
    }

    @Test func stalledExplicitSelectionWarnsAndCannotWriteAfterReopen() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await pair(in: repository)
        let model = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await model.open()
        let nav = try #require(model.navigator)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = nav; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        await model.restore()
        try await select("#first em", in: nav)
        // Delay exactly one WebKit response past the production close deadline.
        _ = try await nav.evaluateJavaScript("""
        (() => { const original=readium.findFirstVisibleLocator;
          readium.findFirstVisibleLocator=function(...args) {
            readium.findFirstVisibleLocator=original;
            const end=performance.now()+4500; while(performance.now()<end) {}
            return original.apply(this,args);
          }; return true; })()
        """).get()
        let pending = model.continueFromSelection()
        let close = model.beginClose()
        let reopened = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await reopened.open()
        #expect(await close.value == false)
        #expect(reopened.message != nil)
        let current = try await repository.load(record.id).session
        await pending.value
        #expect(model.savedSentenceFeedback == nil && reopened.savedSentenceFeedback == nil)
        #expect(try await nav.evaluateJavaScript("CSS.highlights.has('booksync-saved')").get() as? Bool == false)
        await reopened.close()
        let final = try await repository.load(record.id).session
        #expect(final.readerLocator == nil && final.sourceAnchor == nil)
        #expect(final.readerLocator == current.readerLocator && final.audioTime == current.audioTime)
    }


    @Test(arguments: [false, true]) func verifiedContentsCaptureOutlivesNoOpAndYieldsToConfirmedPage(move: Bool) async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let repository = try LibraryRepository(root: root), record = try await pair(in: repository)
        let model = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await model.open()
        let nav = try #require(model.navigator), session = try #require(nav.delegate as? PublicationSession)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        window.rootViewController = nav; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        await model.restore()
        let chapter = try #require(move ? model.chapters.first?.children.last : model.chapters.last)
        let target = try await session.openChapter(#require(chapter.link), in: nav)
        let originalID = try #require(await session.firstFullyVisibleSentence(in: nav, at: target.viewport))
        var fired = false
        let probe = ReaderRangeProbe {
            guard !fired else { return }
            fired = true
            model.page(true)
        }
        func controllers(_ view: UIView) -> [WKUserContentController] {
            if let web = view as? WKWebView { return [web.configuration.userContentController] }
            return view.subviews.flatMap(controllers)
        }
        let bridges = controllers(nav.view)
        for bridge in bridges { bridge.add(probe, name: "readerTargetProbe") }
        defer { for bridge in bridges { bridge.removeScriptMessageHandler(forName: "readerTargetProbe") } }
        // Notify native test code inside the actual sentence-range query, once
        // the target element's two consecutive verification passes finished.
        let targetID = move ? "bend's" : "home"
        let jsID = String(decoding: try JSONEncoder().encode(targetID), as: UTF8.self)
        _ = try await nav.evaluateJavaScript("""
        (() => { const el=document.getElementById(\(jsID)), oldTarget=el.getClientRects.bind(el);
          let targetReads=0;
          el.getClientRects=() => { targetReads++; return oldTarget(); };
          const rects=Range.prototype.getClientRects;
          Range.prototype.getClientRects=function() {
            if (targetReads>=4) {
              Range.prototype.getClientRects=rects;
              webkit.messageHandlers.readerTargetProbe.postMessage(true);
              const end=performance.now()+200; while(performance.now()<end) {}
            }
            return rects.call(this);
          };
          return true; })()
        """).get()
        let contents = model.navigateToChapter(chapter)
        await contents.value
        try #require(fired)
        for _ in 0..<100 where session.hasPendingUserMove { try await Task.sleep(for: .milliseconds(50)) }
        let current = try #require(await session.viewport(in: nav))
        let expected = try #require(await session.firstFullyVisibleSentence(in: nav, at: current))
        #expect(move ? current != target.viewport && expected != originalID : current == target.viewport && expected == originalID)
        #expect(await model.beginClose().value)
        let saved = try await repository.load(record.id).session
        #expect(saved.readerLocator != nil)
        #expect(saved.sourceAnchor == expected)
        let reopened = IndependentUseModel(id: record.id, mode: .reading, repository: repository)
        await reopened.open()
        let restored = try #require(reopened.navigator)
        window.rootViewController = restored
        await reopened.restore()
        let actual = await session.firstFullyVisibleSentence(in: restored)
        #expect(actual == expected)
        await reopened.close()
    }

}
