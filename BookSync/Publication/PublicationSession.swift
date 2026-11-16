import BookSyncPublication
import Foundation
@preconcurrency import ReadiumNavigator
@preconcurrency import ReadiumShared
import UIKit
import WebKit

enum PublicationSessionError: Error {
    case unresolvedSource(String)
    case unsupportedPublication
    case unknownSentence
    case resourceLimit
    case unsupportedEncoding
}

enum ReaderNavigationOrigin { case user, programmatic, restoration, layout }

@MainActor
final class PublicationSession: EPUBNavigatorDelegate {
    let publication: Publication
    let sentences: [IndexedSentence]
    private let byID: [String: IndexedSentence]
    private var navigationRequest = UUID()
    private(set) var lastResolutionCode = "none"
    private(set) var lastNavigatorError: NavigatorError?
    var onUserAnchor: ((String) -> Void)?
    var onUserPageTurn: ((Locator) -> Void)?
    var onUserBrowse: (() -> Void)?
    var onUserSettled: (() -> Void)?
    var onUserMoveCancelled: (() -> Void)?
    var onUserMoveUnresolved: (() -> Void)?
    private var dragToken: InputObservableToken?
    private var dragStart: Viewport?
    private var dragStartTask: Task<Viewport?, Never>?

    init(publication: Publication, sentences: [IndexedSentence]) {
        self.publication = publication
        self.sentences = sentences
        byID = Dictionary(uniqueKeysWithValues: sentences.map { ($0.id, $0) })
    }

    func makeNavigator() throws -> EPUBNavigatorViewController {
        let navigator = try EPUBNavigatorViewController(
            publication: publication,
            initialLocation: nil,
            config: .init(preferences: EPUBPreferences(columnCount: .one, fontSize: 1.0, scroll: false))
        )
        navigator.delegate = self
        dragToken = navigator.addObserver(.drag(onStart: { [weak self, weak navigator] _ in
            guard let self, let navigator else { return false }
            self.cancelNavigation(); self.onUserBrowse?()
            self.dragStartTask = Task { await self.viewport(in: navigator) }
            return false
        }, onEnd: { [weak self, weak navigator] _ in
            guard let self, let navigator else { return false }
            let start = self.dragStartTask, request = self.navigationRequest
            Task {
                let before = await start?.value
                guard self.navigationRequest == request else { return }
                self.dragStart = before
                await self.settleUserMove(in: navigator)
            }
            return false
        }, onCancel: { [weak self] _ in
            self?.onUserMoveCancelled?()
            return false
        }))
        return navigator
    }

    func detach(from navigator: EPUBNavigatorViewController) {
        if let dragToken { navigator.removeObserver(dragToken); self.dragToken = nil }
        cancelNavigation()
    }

    private func settleUserMove(in navigator: EPUBNavigatorViewController) async {
        let request = navigationRequest
        guard let before = dragStart else { onUserMoveUnresolved?(); return }
        var observedMovement = false
        for _ in 0..<20 {
            try? await Task.sleep(for: .milliseconds(100))
            guard navigationRequest == request else { return }
            guard let first = await viewport(in: navigator), first != before else { continue }
            observedMovement = true
            try? await Task.sleep(for: .milliseconds(150))
            guard navigationRequest == request else { return }
            if await viewport(in: navigator) == first { onUserSettled?(); return }
        }
        if observedMovement { onUserMoveUnresolved?() } else { onUserMoveCancelled?() }
    }

    func navigator(_ navigator: VisualNavigator, shouldNavigateToLink link: Link) -> Bool {
        cancelNavigation(); onUserBrowse?()
        if let navigator = navigator as? EPUBNavigatorViewController {
            let request = navigationRequest
            Task {
                self.dragStart = await self.viewport(in: navigator)
                guard self.navigationRequest == request else { return }
                guard await navigator.go(to: link, options: .none) else { self.onUserMoveCancelled?(); return }
                guard self.navigationRequest == request else { return }
                await self.settleUserMove(in: navigator)
            }
        }
        return false
    }

    func cancelNavigation() { navigationRequest = UUID() }

    @discardableResult
    static func clearHighlights(in webViews: [WKWebView], whileCurrent: () -> Bool) async -> Bool {
        for webView in webViews {
            guard !Task.isCancelled, whileCurrent() else { return false }
            _ = try? await webView.evaluateJavaScript("CSS.highlights?.delete('booksync-current')")
            guard !Task.isCancelled, whileCurrent() else { return false }
        }
        return !Task.isCancelled && whileCurrent()
    }

    @discardableResult
    func clearHighlight(in navigator: EPUBNavigatorViewController, whileCurrent: () -> Bool = { true }) async -> Bool {
        func webViews(_ view: UIView) -> [WKWebView] {
            (view as? WKWebView).map { [$0] } ?? view.subviews.flatMap(webViews)
        }
        // Readium can keep adjacent chapters loaded off screen. Clearing only
        // its current JavaScript context allows an old highlight to reappear.
        guard !Task.isCancelled, whileCurrent() else { return false }
        return await Self.clearHighlights(in: webViews(navigator.view), whileCurrent: whileCurrent)
    }

    func highlight(_ sentenceID: String, in navigator: EPUBNavigatorViewController, following: Bool,
                   whileCurrent: () -> Bool = { true }) async throws {
        guard !Task.isCancelled, whileCurrent() else { throw CancellationError() }
        guard navigator.publication === publication, let sentence = byID[sentenceID] else { throw PublicationSessionError.unknownSentence }
        let request = UUID(); navigationRequest = request
        func current() -> Bool { !Task.isCancelled && navigationRequest == request && whileCurrent() }
        guard await clearHighlight(in: navigator, whileCurrent: current), current() else { throw CancellationError() }
        let script = try PreciseSentenceScript.make(sentence: sentence, scroll: navigator.presentation.scroll, follow: following)
        var requestedResource = false
        for attempt in 0..<300 {
            try Task.checkCancellation()
            guard current() else { throw CancellationError() }
            let evaluated = await navigator.evaluateJavaScript(script)
            guard current() else { throw CancellationError() }
            if case let .success(value) = evaluated, let result = value as? [String: Any] {
                let reason = result["reason"] as? String ?? "unknown"
                if result["ok"] as? Bool == true { return }
                if reason == "resource" {
                    guard following, let href = AnyURL(string: sentence.href) else { throw PublicationSessionError.unresolvedSource(reason) }
                    if !requestedResource {
                        requestedResource = true
                        guard await clearHighlight(in: navigator, whileCurrent: current), current() else { throw CancellationError() }
                        _ = await navigator.go(to: Locator(href: href, mediaType: .xhtml, locations: .init(progression: 0)), options: .none)
                        guard current() else { throw CancellationError() }
                    }
                } else if attempt > 20 { throw PublicationSessionError.unresolvedSource(reason) }
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw PublicationSessionError.unresolvedSource("timeout")
    }

    func firstFullyVisibleSentence(in navigator: EPUBNavigatorViewController) async -> String? {
        guard case let .success(value) = await navigator.evaluateJavaScript("decodeURIComponent(location.pathname)"), let path = value as? String else { return nil }
        let candidates = sentences.filter { path.hasSuffix("/" + ($0.href.removingPercentEncoding ?? $0.href).trimmingCharacters(in: CharacterSet(charactersIn: "/"))) }
        // Batch exact-range queries to avoid a WebKit round trip for every
        // sentence in a long chapter. The scripts do not scroll or highlight.
        for start in stride(from: 0, to: candidates.count, by: 16) {
            guard !Task.isCancelled else { return nil }
            let batch = Array(candidates[start..<min(start + 16, candidates.count)])
            guard let scripts = try? batch.map({ try PreciseSentenceScript.make(sentence: $0, scroll: false, follow: false, query: true) }) else { return nil }
            let expression = "[" + scripts.joined(separator: ",") + "].findIndex(v => v.ok)"
            if case let .success(value) = await navigator.evaluateJavaScript(expression),
               let index = value as? Int, index >= 0, index < batch.count { return batch[index].id }
        }
        return nil
    }

    func go(to sentenceID: String, in navigator: EPUBNavigatorViewController, origin: ReaderNavigationOrigin) async throws {
        guard navigator.publication === publication, let sentence = byID[sentenceID],
              let href = AnyURL(string: sentence.href) else { throw PublicationSessionError.unknownSentence }
        let request = UUID()
        navigationRequest = request
        lastNavigatorError = nil
        let resourceLocator = Locator(href: href, mediaType: .xhtml, locations: .init(progression: 0))
        let script = try PreciseSentenceScript.make(sentence: sentence, scroll: navigator.presentation.scroll)
        var resourceLoaded = false
        for _ in 0..<300 {
            try Task.checkCancellation()
            guard navigationRequest == request else { throw CancellationError() }
            if !resourceLoaded { resourceLoaded = await navigator.go(to: resourceLocator, options: .none) }
            guard lastNavigatorError == nil else { throw PublicationSessionError.unresolvedSource("navigator-error") }
            if resourceLoaded {
                switch await navigator.evaluateJavaScript(script) {
                case let .success(value):
                    if let result = value as? [String: Any] {
                        lastResolutionCode = result["reason"] as? String ?? "unknown"
                        if result["ok"] as? Bool == true {
                            guard navigationRequest == request else { throw CancellationError() }
                            if origin == .user { onUserAnchor?(sentenceID) }
                            return
                        }
                    }
                case let .failure(error):
                    lastResolutionCode = "javascript-\((error as NSError).code)"
                }
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw PublicationSessionError.unresolvedSource("\(lastResolutionCode)-\(sentenceID.prefix(8))")
    }

    /// UI controls can label intent at its source. A successful explicit page
    /// turn is distinct from source restoration and raw viewport observations.
    @discardableResult
    func turnPage(forward: Bool, in navigator: EPUBNavigatorViewController) async -> Bool {
        guard navigator.publication === publication, !Task.isCancelled else { return false }
        navigationRequest = UUID()
        let request = navigationRequest
        guard let before = await viewport(in: navigator), navigationRequest == request, !Task.isCancelled else { return false }
        let moved = forward ? await navigator.goForward(options: .none) : await navigator.goBackward(options: .none)
        guard moved else { return false }
        // Confirm viewport movement before publishing a user reading event.
        for _ in 0..<40 {
            guard navigationRequest == request, !Task.isCancelled else { return false }
            if let after = await viewport(in: navigator), after != before,
               let locator = await navigator.firstVisibleElementLocator(),
               navigationRequest == request, !Task.isCancelled {
                onUserPageTurn?(locator)
                return true
            }
            do { try await Task.sleep(for: .milliseconds(50)) } catch { return false }
        }
        onUserMoveUnresolved?()
        return false
    }

    private struct Viewport: Equatable {
        let path: String
        let x: Double
        let y: Double
    }

    private func viewport(in navigator: EPUBNavigatorViewController) async -> Viewport? {
        guard case let .success(value) = await navigator.evaluateJavaScript("[location.pathname, scrollX, scrollY]"),
              let parts = value as? [Any], parts.count == 3,
              let path = parts[0] as? String, let x = parts[1] as? Double,
              let y = parts[2] as? Double else { return nil }
        return Viewport(path: path, x: x, y: y)
    }

    func navigator(_ navigator: Navigator, locationDidChange locator: Locator) {
        // Reflow, restore, and programmatic scroll also produce these callbacks.
        // T09 will wire explicit user gestures; T11 owns persisted progress.
    }

    func navigator(_ navigator: Navigator, presentExternalURL url: URL) {
        // The local reader does not open external destinations.
    }

    func navigator(_ navigator: Navigator, presentError error: NavigatorError) {
        lastNavigatorError = error
        lastResolutionCode = "navigator-error"
    }
}
