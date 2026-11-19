import BookSyncPublication
import BookSyncAlignment
import BookSyncCore
import Foundation
import ReadiumNavigator
import ReadiumShared
import Testing
import UIKit
import WebKit
@testable import BookSync

private final class FixtureBundleToken: NSObject {}

@Suite(.serialized)
@MainActor
struct PublicationRenderingTests {
    @Test("Rendered publication policy blocks remote resources and inline scripts")
    func blocksRemoteResourcesInNavigator() async throws {
        let url = try #require(Bundle(for: FixtureBundleToken.self).url(forResource: "SourceMapping3", withExtension: "epub"))
        let document = try await PublicationSession.open(file: url)
        let sentence = try #require(document.sentences.first)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        let navigator = try document.makeNavigator()
        window.rootViewController = navigator; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        try await document.go(to: sentence.id, in: navigator, origin: .restoration)

        _ = try await javascript("""
        (() => {
          window.booksyncTestViolations = [];
          document.addEventListener('securitypolicyviolation', event => {
            window.booksyncTestViolations.push([event.effectiveDirective, event.blockedURI]);
          });
          const image = document.createElement('img');
          image.src = 'https://example.invalid/booksync-test.png';
          document.body.append(image);
          const stylesheet = document.createElement('link');
          stylesheet.rel = 'stylesheet';
          stylesheet.href = 'https://example.invalid/booksync-test.css';
          document.head.append(stylesheet);
          const script = document.createElement('script');
          script.textContent = 'window.booksyncTestScriptRan = true;';
          document.body.append(script);
          return true;
        })()
        """, in: navigator)
        try await waitUntil("""
        (() => {
          const violations = window.booksyncTestViolations;
          const blockedRemote = prefix => violations.some(([directive, uri]) =>
            directive.startsWith(prefix) && uri.startsWith('https://example.invalid'));
          return blockedRemote('img-src') && blockedRemote('style-src') &&
            violations.some(([directive, uri]) => directive.startsWith('script-src') && uri === 'inline');
        })()
        """, in: navigator)
        #expect(try await javascript("window.booksyncTestScriptRan === undefined", in: navigator) as? Bool == true)
    }

    @Test("A superseded cached-view clear does not erase a newer highlight")
    func supersededCachedClear() async throws {
        let slow = WKWebView(), cached = WKWebView()
        for web in [slow, cached] {
            web.loadHTMLString("<html><body>Example sentence.</body></html>", baseURL: nil)
            for _ in 0..<100 {
                if (try? await web.evaluateJavaScript("document.body?.textContent")) as? String == "Example sentence." { break }
                try await Task.sleep(for: .milliseconds(50))
            }
        }
        let put = "(() => { const r=document.createRange(); r.selectNodeContents(document.body); CSS.highlights.set('booksync-current',new Highlight(r)); return CSS.highlights.has('booksync-current'); })()"
        #expect(try await cached.evaluateJavaScript(put) as? Bool == true)
        _ = try await slow.evaluateJavaScript("(() => { const del=CSS.highlights.delete.bind(CSS.highlights); CSS.highlights.delete = k => { const end=performance.now()+500; while(performance.now()<end) {} return del(k); }; })()")
        var current = true, began = false
        let old = Task { await PublicationSession.clearHighlights(in: [slow, cached], whileCurrent: { began = true; return current }) }
        for _ in 0..<100 where !began { try await Task.sleep(for: .milliseconds(10)) }
        #expect(began)
        try await Task.sleep(for: .milliseconds(100))
        current = false
        #expect(try await cached.evaluateJavaScript(put) as? Bool == true)
        _ = await old.value
        #expect(try await cached.evaluateJavaScript("CSS.highlights.has('booksync-current')") as? Bool == true)
    }
    @Test("A cancelled highlight cannot clear an existing range")
    func cancelledHighlight() async throws {
        let url = try #require(Bundle(for: FixtureBundleToken.self).url(forResource: "SourceMapping3", withExtension: "epub"))
        let document = try await PublicationSession.open(file: url)
        let sentences = document.sentences.filter { $0.originalText == "Repeat." }
        let original = try #require(sentences.first), other = try #require(sentences.last)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        let navigator = try document.makeNavigator()
        window.rootViewController = navigator; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        try await document.go(to: original.id, in: navigator, origin: .restoration)
        let expected = try PreciseSentenceScript.make(sentence: original, scroll: false, follow: false, compareHighlight: true)
        let operation = Task { try await document.highlight(other.id, in: navigator, following: false) }
        operation.cancel()
        _ = try? await operation.value
        let value = try #require(try await javascript(expected, in: navigator) as? [String: Any])
        #expect(value["ok"] as? Bool == true)
    }

    @Test("Same-chapter narration replaces the visible range without first deleting it")
    func sameChapterNarrationReplacesHighlight() async throws {
        let url = try #require(Bundle(for: FixtureBundleToken.self).url(forResource: "SourceMapping3", withExtension: "epub"))
        let document = try await PublicationSession.open(file: url)
        let original = try #require(document.sentences.first { $0.originalText == "Repeat." })
        let next = try #require(document.sentences.first {
            $0.href == original.href && $0.source.start.cssSelector != original.source.start.cssSelector
        })
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        let navigator = try document.makeNavigator()
        window.rootViewController = navigator; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        try await document.go(to: original.id, in: navigator, origin: .restoration)
        #expect(try await javascript("CSS.highlights.has('booksync-current')", in: navigator) as? Bool == true)
        _ = try await javascript("""
        (() => {
            const remove = CSS.highlights.delete.bind(CSS.highlights);
            window.booksyncTestRemovedVisibleRange = false;
            CSS.highlights.delete = key => {
                if (key === 'booksync-current' && CSS.highlights.has(key)) window.booksyncTestRemovedVisibleRange = true;
                return remove(key);
            };
            return true;
        })()
        """, in: navigator)

        try await document.highlight(next.id, in: navigator, following: true)

        let expected = try PreciseSentenceScript.make(sentence: next, scroll: false, follow: false, compareHighlight: true)
        let result = try #require(try await javascript(expected, in: navigator) as? [String: Any])
        #expect(result["ok"] as? Bool == true)
        #expect(try await javascript("window.booksyncTestRemovedVisibleRange", in: navigator) as? Bool == false)

        let selector = String(decoding: try JSONEncoder().encode(original.source.start.cssSelector), as: UTF8.self)
        _ = try await javascript("document.querySelector(\(selector)).remove(); true;", in: navigator)
        #expect(try await javascript("CSS.highlights.has('booksync-current')", in: navigator) as? Bool == true)
        let unresolved = Task { try await document.highlight(original.id, in: navigator, following: true, timeout: .seconds(2)) }
        defer { unresolved.cancel() }
        var rangeCleared = false
        for _ in 0..<20 {
            if try await javascript("CSS.highlights.has('booksync-current')", in: navigator) as? Bool == false {
                rangeCleared = true
                break
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        unresolved.cancel()
        _ = try? await unresolved.value
        #expect(rangeCleared, "An unresolved target must clear the previous highlight during the retry.")
    }

    @Test("A same-resource highlight does not reset the page and can be cleared")
    func highlightWithoutFollowing() async throws {
        let url = try #require(Bundle(for: FixtureBundleToken.self).url(forResource: "SourceMapping3", withExtension: "epub"))
        let document = try await PublicationSession.open(file: url)
        let sentence = try #require(document.sentences.first { $0.originalText == "Repeat." })
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        let navigator = try document.makeNavigator()
        window.rootViewController = navigator; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        try await document.go(to: sentence.id, in: navigator, origin: .restoration)
        let before = try await javascript("scrollX", in: navigator) as? Double
        try await document.highlight(sentence.id, in: navigator, following: false)
        #expect(try await javascript("scrollX", in: navigator) as? Double == before)
        let visible = try #require(await document.firstFullyVisibleSentence(in: navigator))
        let visibleSentence = try #require(document.sentences.first { $0.id == visible })
        let query = try PreciseSentenceScript.make(sentence: visibleSentence, scroll: false, follow: false, query: true)
        let result = try #require(try await javascript(query, in: navigator) as? [String: Any])
        #expect(result["ok"] as? Bool == true)
        #expect(try await javascript("scrollX", in: navigator) as? Double == before)
        await document.clearHighlight(in: navigator)
        #expect(try await javascript("CSS.highlights.has('booksync-current')", in: navigator) as? Bool == false)
    }
    @Test("An image drop cap resolves through actual DOM boundaries and restores after reflow", arguments: [2, 3])
    func imageDropCapRoundtrip(version: Int) async throws {
        let url = try #require(Bundle(for: FixtureBundleToken.self).url(forResource: "SourceMapping\(version)", withExtension: "epub"))
        let document = try await PublicationSession.open(file: url)
        let sentence = try #require(document.sentences.first { $0.originalText == "WHEN the blue lantern glowed." })
        #expect(sentence.source.start.kind == .beforeNode)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where: \.isKeyWindow), window = UIWindow(windowScene: scene)
        let navigator = try document.makeNavigator()
        window.rootViewController = navigator; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        try await document.go(to: sentence.id, in: navigator, origin: .restoration)
        let actualRange = """
        (() => { const r = [...CSS.highlights.get('booksync-current')][0];
          return r.startContainer.nodeType === Node.ELEMENT_NODE &&
            r.startContainer.childNodes[r.startOffset].id === 'letter' &&
            r.cloneContents().querySelector('img')?.getAttribute('alt') === 'W' &&
            r.toString() === 'HEN the blue lantern glowed.'; })()
        """
        #expect(try await javascript(actualRange, in: navigator) as? Bool == true)
        #expect(try await javascript("document.getElementById('letter').naturalWidth > 0", in: navigator) as? Bool == true)
        // Attribute-only qualification must not alter layout or original Text nodes.
        #expect(try await javascript("""
        (() => { const i = document.getElementById('letter'), p = document.getElementById('dropcap');
          const rect = () => { const r = i.getBoundingClientRect(); return [r.x,r.y,r.width,r.height].join(','); };
          const before = rect(), text = p.textContent, marker = i.getAttribute('data-booksync-image-letter');
          i.removeAttribute('data-booksync-image-letter'); const same = before === rect() && text === p.textContent;
          i.setAttribute('data-booksync-image-letter', marker); return same; })()
        """, in: navigator) as? Bool == true)
        let script = try PreciseSentenceScript.make(sentence: sentence, scroll: false)
        _ = try await javascript("document.getElementById('letter').style.opacity = '0'", in: navigator)
        let hidden = try #require(try await javascript(script, in: navigator) as? [String: Any])
        #expect(hidden["ok"] as? Bool == false)
        #expect(hidden["reason"] as? String == "image-visibility")
        _ = try await javascript("document.getElementById('letter').style.opacity = ''", in: navigator)
        _ = try await javascript("document.getElementById('letter').alt = 'X'", in: navigator)
        let changed = try #require(try await javascript(script, in: navigator) as? [String: Any])
        #expect(changed["reason"] as? String == "image-source")
        _ = try await javascript("document.getElementById('letter').alt = 'W'", in: navigator)
        let before = try #require(try await javascript("parseFloat(getComputedStyle(document.body).fontSize)", in: navigator) as? Double)
        navigator.submitPreferences(EPUBPreferences(fontSize: 1.5))
        try await waitUntil("parseFloat(getComputedStyle(document.body).fontSize) > \(before)", in: navigator)
        try await document.go(to: sentence.id, in: navigator, origin: .layout)
        #expect(try await javascript(actualRange, in: navigator) as? Bool == true)
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
        try await waitUntil("innerWidth > innerHeight", in: navigator)
        try await document.go(to: sentence.id, in: navigator, origin: .layout)
        #expect(try await javascript(actualRange, in: navigator) as? Bool == true)
        let reopened = try await PublicationSession.open(file: url)
        #expect(reopened.sentences.map(\.id) == document.sentences.map(\.id))
        let restored = try reopened.makeNavigator(); window.rootViewController = restored
        try await reopened.go(to: sentence.id, in: restored, origin: .restoration)
        #expect(try await javascript(actualRange, in: restored) as? Bool == true)
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait))
        try await waitUntil("innerHeight > innerWidth", in: restored)
    }

    @Test("A human-checked public audio anchor restores its mapped EPUB sentence through reflow and reopening",
          .enabled(if:DeviceExperiments.publicSamplesRequested),
          arguments:[TranscriptionBenchmarkSample.publicAlice,.publicOz,.publicPride])
    func mappedPublicSentence(_ sample: TranscriptionBenchmarkSample) async throws {
        let filename = try #require(sample.bookFilename)
        let stem = filename.replacingOccurrences(of:".epub",with:"")
        let bookURL = URL.cachesDirectory.appending(path:filename)
        let report = try JSONDecoder().decode(AlignmentBenchmarkReport.self,from:Data(contentsOf:URL.cachesDirectory.appending(path:stem+".report.json")))
        let labels = try JSONDecoder().decode(EvaluationLabelSet.self,from:Data(contentsOf:URL.cachesDirectory.appending(path:stem+".labels.json")))
        let anchor = try #require(labels.anchors.first { $0.role == .mainNarration })
        let document = try await PublicationSession.open(file:bookURL)
        let index = try BookAnchorIndex(sentences:document.sentences.map(AlignmentSentence.init))
        let data = try Data(contentsOf:URL.cachesDirectory.appending(path:stem+".map.json"))
        #expect(TranscriptCheckpointStore.digest(data) == report.serializedMapSHA256)
        let map = try AlignmentMap.decode(data,expected:report.provenance,index:index)
        let evaluation = try AlignmentEvaluator.evaluate(map:map,labels:labels)
        #expect(evaluation.correctTrusted == labels.anchors.filter { $0.role == .mainNarration }.count)
        let sampleTime = try #require(anchor.sampleTime)
        let id = try #require(map.sentence(at:sampleTime))
        #expect(id == anchor.sentenceID)
        let sentence = try #require(document.sentences.first { $0.id == id })
        let expected = sentence.originalText.split(whereSeparator:\.isWhitespace).joined(separator:" ")
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let old = scene.windows.first(where:\.isKeyWindow), window = UIWindow(windowScene:scene)
        let navigator = try document.makeNavigator()
        window.rootViewController = navigator; window.makeKeyAndVisible()
        defer { window.isHidden = true; old?.makeKeyAndVisible() }
        let highlightedText = "[...CSS.highlights.get('booksync-current')][0].toString().replace(/\\s+/gu, ' ').trim()"
        try await document.go(to:id,in:navigator,origin:.restoration)
        #expect(try await javascript(highlightedText,in:navigator) as? String == expected)
        let before = try #require(try await javascript("parseFloat(getComputedStyle(document.body).fontSize)",in:navigator) as? Double)
        navigator.submitPreferences(EPUBPreferences(fontSize:1.5))
        try await waitUntil("parseFloat(getComputedStyle(document.body).fontSize) > \(before)",in:navigator)
        try await document.go(to:id,in:navigator,origin:.layout)
        #expect(try await javascript(highlightedText,in:navigator) as? String == expected)
        let reopened = try await PublicationSession.open(file:bookURL)
        let restoredNavigator = try reopened.makeNavigator(); window.rootViewController = restoredNavigator
        try await reopened.go(to:id,in:restoredNavigator,origin:.restoration)
        #expect(try await javascript(highlightedText,in:restoredNavigator) as? String == expected)
    }

    @Test("EPUB source anchors resolve, highlight, reflow, and reopen", arguments: [2, 3])
    func sourceRoundtrip(version: Int) async throws {
        let url = try #require(Bundle(for: FixtureBundleToken.self).url(
            forResource: "SourceMapping\(version)", withExtension: "epub"
        ))
        let document = try await PublicationSession.open(file: url)
        let repetitions = document.sentences.filter { $0.originalText == "Repeat." }
        #expect(repetitions.count == 2)
        let second = try #require(repetitions.last)
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let oldWindow = scene.windows.first(where: \.isKeyWindow)
        let window = UIWindow(windowScene: scene)
        let navigator = try document.makeNavigator()
        try #require(navigator.settings.fontSize == 1.0)
        window.rootViewController = navigator
        window.makeKeyAndVisible()
        defer { window.isHidden = true; oldWindow?.makeKeyAndVisible() }
        var userAnchors: [String] = []
        var userPages: [Locator] = []
        document.onUserAnchor = { userAnchors.append($0) }
        document.onUserPageTurn = { userPages.append($0) }

        try await document.go(to: second.id, in: navigator, origin: .restoration)
        #expect(try await javascript("[...CSS.highlights.get('booksync-current')][0].toString()", in: navigator) as? String == "Repeat.")
        #expect(try await javascript("[...CSS.highlights.get('booksync-current')][0].startOffset", in: navigator) as? Int == 17)
        #expect(try await javascript("[...CSS.highlights.get('booksync-current')][0].startContainer.parentElement.id", in: navigator) as? String == "unicode")
        #expect(try await javascript("typeof window.publisherScriptExecuted", in: navigator) as? String == "undefined")
        #expect(userAnchors.isEmpty)
        #expect(userPages.isEmpty)
        try await attachSnapshot(in: navigator, expectedParent: "unicode", named: "EPUB\(version)-portrait-highlight.png")
        let beforePage = try #require(try await javascript("scrollX", in: navigator) as? Double)
        #expect(await document.turnPage(forward: true, in: navigator))
        try await waitUntil("scrollX > \(beforePage)", in: navigator)
        #expect(userPages.count == 1)
        try await document.go(to: second.id, in: navigator, origin: .restoration)
        #expect(userPages.count == 1)

        let linebreak = try #require(document.sentences.first { $0.originalText == "One\ntwo." })
        try await document.go(to: linebreak.id, in: navigator, origin: .programmatic)
        #expect(try await javascript("[...CSS.highlights.get('booksync-current')][0].toString()", in: navigator) as? String == "Onetwo.")
        let hidden = try #require(document.sentences.first { $0.originalText == "Before after." })
        try await document.go(to: hidden.id, in: navigator, origin: .programmatic)
        #expect(try await javascript("[...CSS.highlights.get('booksync-current')][0].startContainer.parentElement.id", in: navigator) as? String == "hidden")
        let crlf = try #require(document.sentences.first { $0.originalText == "Second." })
        try await document.go(to: crlf.id, in: navigator, origin: .programmatic)
        #expect(try await javascript("[...CSS.highlights.get('booksync-current')][0].startOffset", in: navigator) as? Int == 7)
        let encodedCRLF = try #require(document.sentences.first { $0.originalText == "Encoded second." })
        try await document.go(to: encodedCRLF.id, in: navigator, origin: .programmatic)
        #expect(try await javascript("[...CSS.highlights.get('booksync-current')][0].startOffset", in: navigator) as? Int == 15)

        let fontBefore = try await javascript("parseFloat(getComputedStyle(document.body).fontSize)", in: navigator) as? Double ?? 0
        #expect(fontBefore > 0 && fontBefore < 64)
        navigator.submitPreferences(EPUBPreferences(fontSize: 1.75))
        try await waitUntil("parseFloat(getComputedStyle(document.body).fontSize) > \(fontBefore)", in: navigator)
        try await document.go(to: second.id, in: navigator, origin: .layout)
        #expect(try await javascript("[...CSS.highlights.get('booksync-current')][0].startOffset", in: navigator) as? Int == 17)
        #expect(userAnchors.isEmpty)

        let inline = try #require(document.sentences.first { $0.originalText == "The lantern glowed." })
        try await document.go(to: inline.id, in: navigator, origin: .programmatic)
        #expect(try await javascript("[...CSS.highlights.get('booksync-current')][0].toString()", in: navigator) as? String == "The lantern glowed.")

        let lastRepeat = try #require(document.sentences.last { $0.originalText == "The lantern glowed." })
        try await document.go(to: lastRepeat.id, in: navigator, origin: .user)
        #expect(try await javascript("[...CSS.highlights.get('booksync-current')][0].startContainer.parentElement.id", in: navigator) as? String == "again-b")
        #expect(userAnchors == [lastRepeat.id])
        #expect(userPages.count == 1)
        try await waitUntil("(() => { const r = [...CSS.highlights.get('booksync-current')][0].getClientRects()[0]; return r && r.right > 0 && r.left < innerWidth; })()", in: navigator)

        // Ask UIKit for an actual scene rotation, then wait for WebKit reflow.
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight))
        for _ in 0..<100 {
            if scene.effectiveGeometry.interfaceOrientation.isLandscape { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(scene.effectiveGeometry.interfaceOrientation.isLandscape)
        try await waitUntil("innerWidth > innerHeight", in: navigator)
        try await document.go(to: lastRepeat.id, in: navigator, origin: .layout)
        #expect(try await javascript("[...CSS.highlights.get('booksync-current')][0].startContainer.parentElement.id", in: navigator) as? String == "again-b")
        #expect(userAnchors == [lastRepeat.id])
        try await attachSnapshot(in: navigator, expectedParent: "again-b", named: "EPUB\(version)-landscape-highlight.png")

        let encoded = try JSONEncoder().encode(lastRepeat)
        let restored = try JSONDecoder().decode(IndexedSentence.self, from: encoded)
        let reopened = try await PublicationSession.open(file: url)
        #expect(reopened.sentences.map(\.id) == document.sentences.map(\.id))
        let newNavigator = try reopened.makeNavigator()
        window.rootViewController = newNavigator
        try await reopened.go(to: restored.id, in: newNavigator, origin: .restoration)
        #expect(try await javascript("[...CSS.highlights.get('booksync-current')][0].startContainer.parentElement.id", in: newNavigator) as? String == "again-b")
        let destination = try #require(reopened.sentences.first { $0.originalText == "After many pages, the silver bird returned." })
        try await reopened.go(to: destination.id, in: newNavigator, origin: .programmatic)
        #expect(try await javascript("[...CSS.highlights.get('booksync-current')][0].toString()", in: newNavigator) as? String == "After many pages, the silver bird returned.")

        let finalSentence = try #require(reopened.sentences.last)
        try await reopened.go(to: finalSentence.id, in: newNavigator, origin: .restoration)
        var boundaryEvents = 0
        reopened.onUserPageTurn = { _ in boundaryEvents += 1 }
        // A sentence can span pages; reach the actual viewport boundary before
        // asserting that a further turn cannot emit an event.
        var reachedEnd = false
        for _ in 0..<10 {
            if await !reopened.turnPage(forward: true, in: newNavigator) {
                reachedEnd = true
                break
            }
        }
        #expect(reachedEnd)
        let eventsAtEnd = boundaryEvents
        #expect(await !reopened.turnPage(forward: true, in: newNavigator))
        #expect(boundaryEvents == eventsAtEnd)
        #expect(userPages.count == 1)
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait))
        for _ in 0..<100 {
            if scene.effectiveGeometry.interfaceOrientation.isPortrait { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(scene.effectiveGeometry.interfaceOrientation.isPortrait)
    }

    private func javascript(_ expression: String, in navigator: EPUBNavigatorViewController) async throws -> Any {
        try await navigator.evaluateJavaScript(expression).get()
    }

    private func attachSnapshot(in navigator: EPUBNavigatorViewController, expectedParent: String, named name: String) async throws {
        func webViews(in view: UIView) -> [WKWebView] {
            (view as? WKWebView).map { [$0] } ?? view.subviews.flatMap { webViews(in: $0) }
        }
        // Readium preloads spreads and briefly hides their scroll views while
        // laying out. Wait for the onscreen, drawn view with the expected range.
        for _ in 0..<100 {
            for webView in webViews(in: navigator.view) {
                guard webView.scrollView.alpha == 1, !webView.isHidden,
                      webView.convert(webView.bounds, to: navigator.view).intersects(navigator.view.bounds),
                      let parent = try? await webView.evaluateJavaScript("CSS.highlights.has('booksync-current') ? [...CSS.highlights.get('booksync-current')][0].startContainer.parentElement.id : null"),
                      parent as? String == expectedParent else { continue }
                let visible = try await webView.evaluateJavaScript("(() => { const r = [...CSS.highlights.get('booksync-current')][0].getClientRects()[0]; return !!r && r.right > 0 && r.left < innerWidth && r.bottom > 0 && r.top < innerHeight; })()")
                try #require(visible as? Bool == true)
                // Synchronize animation frames before capturing the native view.
                // WK takeSnapshot can return stale tiles despite correct DOM geometry.
                _ = try await webView.callAsyncJavaScript(
                    "await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(() => resolve(true)))); return true;",
                    arguments: [:], in: nil, contentWorld: .page
                )
                var drewView = false
                let image = UIGraphicsImageRenderer(bounds: navigator.view.bounds).image { _ in
                    drewView = navigator.view.drawHierarchy(in: navigator.view.bounds, afterScreenUpdates: true)
                }
                try #require(drewView)
                let stillVisible = try await webView.evaluateJavaScript("(() => { const r = [...CSS.highlights.get('booksync-current')][0].getClientRects()[0]; return !!r && r.right > 0 && r.left < innerWidth && r.bottom > 0 && r.top < innerHeight; })()")
                try #require(stillVisible as? Bool == true)
                Attachment.record(try #require(image.pngData()), named: name)
                Attachment.record("webView=\(webView.bounds); scroll=\(webView.scrollView.contentOffset); content=\(webView.scrollView.contentSize)", named: name + ".geometry.txt")
                return
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        Issue.record("No highlighted fixture WebView to snapshot")
    }

    private func waitUntil(_ expression: String, in navigator: EPUBNavigatorViewController) async throws {
        for _ in 0..<150 {
            if let result = try? await javascript(expression, in: navigator), result as? Bool == true { return }
            try await Task.sleep(for: .milliseconds(100))
        }
        Issue.record("Timed out waiting for rendered fixture state")
        throw PublicationSessionError.unresolvedSource("fixture-state-timeout")
    }
}
