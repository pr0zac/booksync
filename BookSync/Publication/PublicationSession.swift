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
    private(set) var navigationRequest = UUID()
    private(set) var lastResolutionCode = "none"
    private(set) var lastNavigatorError: NavigatorError?
    var onUserAnchor: ((String) -> Void)?
    var onUserPageTurn: ((Locator) -> Void)?
    var onUserBrowse: (() -> Void)?
    var onUserSettled: (() -> Void)?
    var onUserMoveCancelled: (() -> Void)?
    var onUserMoveUnresolved: (() -> Void)?
    var awaitUserNavigation: (() async -> Bool)?
    // A focused seam for delayed or rejected native narration navigation in generated tests.
    var submitNarrationResource: (EPUBNavigatorViewController, Locator) async -> Bool = {
        await $0.go(to: $1, options: .none)
    }
    private var dragToken: InputObservableToken?
    private struct UserDrag {
        let request: UUID
        let layout: CGSize
        let initialViewport: NavigatorViewport?
        let renderedStart: Task<Viewport?, Never>
    }
    private var userDrag: UserDrag?
    private var pendingUserRequest: UUID?
    private var acceptingUserInput = true
    private(set) var confirmedViewport: Viewport?
    var hasPendingUserMove: Bool { pendingUserRequest == navigationRequest }

    func beginClosing(preservingExplicitCommand: Bool = false) {
        acceptingUserInput = false
        if !hasPendingUserMove && !preservingExplicitCommand { cancelNavigation() }
    }

    private func finishUserRequest(_ request: UUID) {
        if pendingUserRequest == request { pendingUserRequest = nil }
    }

    init(publication: Publication, sentences: [IndexedSentence]) {
        self.publication = publication
        self.sentences = sentences
        byID = Dictionary(uniqueKeysWithValues: sentences.map { ($0.id, $0) })
    }

    func makeNavigator(initialLocation: Locator? = nil, preferences: EPUBPreferences = .init(columnCount: .one, fontSize: 1.0, scroll: false),
                       editingActions: [EditingAction] = EditingAction.defaultActions) throws -> EPUBNavigatorViewController {
        let navigator = try EPUBNavigatorViewController(
            publication: publication,
            initialLocation: initialLocation,
            config: .init(preferences: preferences, editingActions: editingActions)
        )
        navigator.delegate = self
        dragToken = navigator.addObserver(.drag(onStart: { [weak self, weak navigator] _ in
            guard let self, let navigator, self.acceptingUserInput else { return false }
            self.cancelNavigation(); self.pendingUserRequest = self.navigationRequest; self.onUserBrowse?()
            self.userDrag = UserDrag(request: self.navigationRequest, layout: navigator.view.bounds.size,
                                     initialViewport: navigator.viewport,
                                     renderedStart: Task { await self.viewport(in: navigator) })
            return false
        }, onEnd: { [weak self, weak navigator] _ in
            guard let self, let navigator else { return false }
            self.finishDrag(in: navigator, cancelled: false)
            return false
        }, onCancel: { [weak self, weak navigator] _ in
            guard let self, let navigator else { return false }
            self.finishDrag(in: navigator, cancelled: true)
            return false
        }))
        return navigator
    }

    func detach(from navigator: EPUBNavigatorViewController) {
        if let dragToken { navigator.removeObserver(dragToken); self.dragToken = nil }
        cancelNavigation()
    }

    // WebKit cancels the DOM pointer when UIKit takes over a native page pan.
    // A cancelled touch alone is insufficient evidence that a page turned.
    private func isUserScrolling(_ view: UIView) -> Bool {
        if let scroll = view as? UIScrollView, scroll.isDragging || scroll.isDecelerating { return true }
        return view.subviews.contains(where: isUserScrolling)
    }

    private func finishDrag(in navigator: EPUBNavigatorViewController, cancelled: Bool) {
        guard let drag = userDrag else { return }
        userDrag = nil
        guard navigationRequest == drag.request else { return }
        if cancelled && !isUserScrolling(navigator.view) { finishUserRequest(drag.request); onUserMoveCancelled?(); return }
        guard let before = drag.initialViewport else { finishUserRequest(drag.request); onUserMoveUnresolved?(); return }
        Task {
            defer { finishUserRequest(drag.request) }
            // A user can hold the page midway. Wait for the native drag and
            // deceleration to finish before reading Readium's settled viewport.
            while isUserScrolling(navigator.view) {
                guard navigationRequest == drag.request else { return }
                try? await Task.sleep(for: .milliseconds(50))
            }
            guard let renderedStart = await drag.renderedStart.value else {
                if navigationRequest == drag.request { onUserMoveUnresolved?() }
                return
            }
            var previous: NavigatorViewport?
            var observedMovement = false
            for _ in 0..<20 {
                try? await Task.sleep(for: .milliseconds(100))
                guard navigationRequest == drag.request else { return }
                guard navigator.view.bounds.size == drag.layout else { onUserMoveCancelled?(); return }
                let current = navigator.viewport
                if let current, current != before { observedMovement = true }
                if let current, current != before, current == previous,
                   let viewport = await viewport(in: navigator) {
                    guard navigationRequest == drag.request, navigator.view.bounds.size == drag.layout,
                          navigator.viewport == current, !isUserScrolling(navigator.view) else { return }
                    // Readium can change the visible progression range when offscreen
                    // content reflows, even though the reader is still on the same page.
                    guard viewport.hasSameLayout(as: renderedStart), !viewport.isOnSamePage(as: renderedStart) else {
                        onUserMoveCancelled?(); return
                    }
                    confirmedViewport = viewport
                    onUserSettled?()
                    return
                }
                previous = current
            }
            if observedMovement { onUserMoveUnresolved?() } else { onUserMoveCancelled?() }
        }
    }

    private func settleUserMove(from before: Viewport?, in navigator: EPUBNavigatorViewController) async {
        let request = navigationRequest
        guard let before else { onUserMoveUnresolved?(); return }
        var observedMovement = false
        for _ in 0..<20 {
            try? await Task.sleep(for: .milliseconds(100))
            guard navigationRequest == request else { return }
            guard let first = await viewport(in: navigator), first != before else { continue }
            guard first.hasSameLayout(as: before) else { onUserMoveCancelled?(); return }
            observedMovement = true
            try? await Task.sleep(for: .milliseconds(150))
            guard navigationRequest == request else { return }
            let second = await viewport(in: navigator)
            guard navigationRequest == request else { return }
            if second == first { confirmedViewport = first; onUserSettled?(); return }
        }
        if observedMovement { onUserMoveUnresolved?() } else { onUserMoveCancelled?() }
    }

    func navigator(_ navigator: VisualNavigator, shouldNavigateToLink link: Link) -> Bool {
        guard acceptingUserInput else { return false }
        cancelNavigation(); onUserBrowse?()
        if let navigator = navigator as? EPUBNavigatorViewController {
            let request = navigationRequest
            pendingUserRequest = request
            Task {
                defer { self.finishUserRequest(request) }
                if let awaitUserNavigation, !(await awaitUserNavigation()) { self.onUserMoveCancelled?(); return }
                guard self.navigationRequest == request, !Task.isCancelled else { return }
                let before = await self.viewport(in: navigator)
                guard self.navigationRequest == request else { return }
                guard await navigator.go(to: link, options: .none) else { self.onUserMoveCancelled?(); return }
                guard self.navigationRequest == request else { return }
                await self.settleUserMove(from: before, in: navigator)
            }
        }
        return false
    }

    func cancelNavigation() { navigationRequest = UUID(); pendingUserRequest = nil; userDrag = nil }

    @discardableResult
    static func clearHighlights(in webViews: [WKWebView], whileCurrent: () -> Bool) async -> Bool {
        for webView in webViews {
            guard !Task.isCancelled, whileCurrent() else { return false }
            _ = try? await webView.evaluateJavaScript("CSS.highlights?.delete('booksync-current')")
            guard !Task.isCancelled, whileCurrent() else { return false }
        }
        return !Task.isCancelled && whileCurrent()
    }

    static func webViews(in view: UIView) -> [WKWebView] {
        (view as? WKWebView).map { [$0] } ?? view.subviews.flatMap { webViews(in: $0) }
    }

    @discardableResult
    func clearHighlight(in navigator: EPUBNavigatorViewController, whileCurrent: () -> Bool = { true }) async -> Bool {
        // Readium can keep adjacent chapters loaded off screen. Clearing only
        // its current JavaScript context allows an old highlight to reappear.
        guard !Task.isCancelled, whileCurrent() else { return false }
        return await Self.clearHighlights(in: Self.webViews(in: navigator.view), whileCurrent: whileCurrent)
    }

    func highlight(_ sentenceID: String, in navigator: EPUBNavigatorViewController, following: Bool,
                   timeout: Duration = .seconds(30), whileCurrent: () -> Bool = { true }) async throws {
        guard !Task.isCancelled, whileCurrent() else { throw CancellationError() }
        guard navigator.publication === publication, let sentence = byID[sentenceID] else { throw PublicationSessionError.unknownSentence }
        let request = UUID(); navigationRequest = request
        func current() -> Bool { !Task.isCancelled && navigationRequest == request && whileCurrent() }
        // Same-document narration replaces the CSS range in one call.
        if !following {
            guard await clearHighlight(in: navigator, whileCurrent: current), current() else { throw CancellationError() }
        }
        let script = try PreciseSentenceScript.make(sentence: sentence, scroll: navigator.presentation.scroll, follow: following)
        let deadline = ContinuousClock.now + timeout
        var requestedResource = false
        for attempt in 0..<300 where ContinuousClock.now < deadline {
            try Task.checkCancellation()
            guard current() else { throw CancellationError() }
            let evaluated = await navigator.evaluateJavaScript(script)
            guard current() else { throw CancellationError() }
            let result = (try? evaluated.get()) as? [String: Any]
            if result?["ok"] as? Bool == true { return }
            let reason = result?["reason"] as? String ?? "unknown"
            // Clear stale ranges on resolution failure and before requesting a different resource.
            if following, reason != "resource" || !requestedResource {
                guard await clearHighlight(in: navigator, whileCurrent: current), current() else { throw CancellationError() }
            }
            if reason == "resource" {
                guard following, let href = AnyURL(string: sentence.href) else { throw PublicationSessionError.unresolvedSource(reason) }
                if !requestedResource {
                    guard ContinuousClock.now < deadline else { break }
                    requestedResource = await submitNarrationResource(navigator,
                        Locator(href: href, mediaType: .xhtml, locations: .init(progression: 0)))
                    guard current() else { throw CancellationError() }
                }
            } else if result != nil, attempt > 20 {
                throw PublicationSessionError.unresolvedSource(reason)
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        throw PublicationSessionError.unresolvedSource("timeout")
    }

    func firstFullyVisibleSentence(in navigator: EPUBNavigatorViewController, at expected: Viewport? = nil) async -> String? {
        guard let viewport = await viewport(in: navigator), expected == nil || viewport == expected else { return nil }
        let path = viewport.path
        let candidates = sentences.filter { path.hasSuffix("/" + ($0.href.removingPercentEncoding ?? $0.href).trimmingCharacters(in: CharacterSet(charactersIn: "/"))) }
        // Batch exact-range queries to avoid a WebKit round trip for every
        // sentence in a long chapter. The scripts do not scroll or highlight.
        for start in stride(from: 0, to: candidates.count, by: 16) {
            guard !Task.isCancelled else { return nil }
            let batch = Array(candidates[start..<min(start + 16, candidates.count)])
            guard let scripts = try? batch.map({ try PreciseSentenceScript.make(sentence: $0, scroll: false, follow: false, query: true) }) else { return nil }
            // Return the geometry and sentence from one JavaScript evaluation.
            // A pan or reflow cannot substitute a sentence from another page.
            let expression = "[\(Viewport.script), [" + scripts.joined(separator: ",") + "].findIndex(v => v.ok)]"
            guard case let .success(value) = await navigator.evaluateJavaScript(expression),
                  let result = value as? [Any], result.count == 2, Viewport(result[0]) == viewport,
                  let index = result[1] as? Int else { return nil }
            if batch.indices.contains(index) { return batch[index].id }
        }
        return nil
    }

    func go(to sentenceID: String, in navigator: EPUBNavigatorViewController, origin: ReaderNavigationOrigin, decorate: Bool = true) async throws {
        guard navigator.publication === publication, let sentence = byID[sentenceID],
              let href = AnyURL(string: sentence.href) else { throw PublicationSessionError.unknownSentence }
        let request = UUID()
        navigationRequest = request
        lastNavigatorError = nil
        let resourceLocator = Locator(href: href, mediaType: .xhtml, locations: .init(progression: 0))
        let script = try PreciseSentenceScript.make(sentence: sentence, scroll: navigator.presentation.scroll,
                                                    readerOperation: decorate ? nil : .navigate)
        // A same-resource layout restore already has the correct DOM. Sending a
        // second jump to progression zero can race the exact source scroll.
        var resourceLoaded = !decorate && navigator.currentLocation?.href == href
        for _ in 0..<300 {
            try Task.checkCancellation()
            guard navigationRequest == request else { throw CancellationError() }
            if !resourceLoaded { resourceLoaded = await navigator.go(to: resourceLocator, options: .none) }
            guard navigationRequest == request, !Task.isCancelled else { throw CancellationError() }
            guard lastNavigatorError == nil else { throw PublicationSessionError.unresolvedSource("navigator-error") }
            if resourceLoaded {
                switch await navigator.evaluateJavaScript(script) {
                case let .success(value):
                    if let result = value as? [String: Any] {
                        lastResolutionCode = result["reason"] as? String ?? "unknown"
                        if lastResolutionCode == "resource" { resourceLoaded = false }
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
        guard acceptingUserInput, navigator.publication === publication, !Task.isCancelled else { return false }
        cancelNavigation()
        let request = navigationRequest
        pendingUserRequest = request
        defer { finishUserRequest(request) }
        guard let before = await viewport(in: navigator), navigationRequest == request, !Task.isCancelled else { return false }
        let moved = forward ? await navigator.goForward(options: .none) : await navigator.goBackward(options: .none)
        guard moved else { return false }
        // Confirm viewport movement before publishing a user reading event.
        for _ in 0..<40 {
            guard navigationRequest == request, !Task.isCancelled else { return false }
            if let after = await viewport(in: navigator), after != before, after.hasSameLayout(as: before),
               let locator = await navigator.firstVisibleElementLocator(),
               await viewport(in: navigator) == after,
               navigationRequest == request, !Task.isCancelled {
                confirmedViewport = after
                onUserPageTurn?(locator)
                return true
            }
            do { try await Task.sleep(for: .milliseconds(50)) } catch { return false }
        }
        onUserMoveUnresolved?()
        return false
    }

    struct Viewport: Equatable {
        static let script = "[decodeURIComponent(location.pathname), scrollX, scrollY, innerWidth, innerHeight]"
        let path: String
        private let x: Double, y: Double, width: Double, height: Double

        func hasSameLayout(as other: Viewport) -> Bool { width == other.width && height == other.height }

        func isOnSamePage(as other: Viewport) -> Bool {
            guard path == other.path, width > 0, height > 0 else { return false }
            return (x / width).rounded() == (other.x / width).rounded() &&
                   (y / height).rounded() == (other.y / height).rounded()
        }

        init?(_ value: Any) {
            guard let parts = value as? [Any], parts.count == 5, let path = parts[0] as? String,
                  let x = parts[1] as? Double, let y = parts[2] as? Double,
                  let width = parts[3] as? Double, let height = parts[4] as? Double else { return nil }
            self.path = path
            self.x = x; self.y = y; self.width = width; self.height = height
        }
    }

    func viewport(in navigator: EPUBNavigatorViewController) async -> Viewport? {
        guard case let .success(value) = await navigator.evaluateJavaScript(Viewport.script) else { return nil }
        return Viewport(value)
    }

    func navigator(_ navigator: Navigator, locationDidChange locator: Locator) {
        // Reflow, restore, and programmatic scroll also produce these callbacks.
        // Progress is emitted only by the originating user command or confirmed gesture.
    }

    func navigator(_ navigator: Navigator, presentExternalURL url: URL) {
        // The local reader does not open external destinations.
    }

    func navigator(_ navigator: Navigator, presentError error: NavigatorError) {
        lastNavigatorError = error
        lastResolutionCode = "navigator-error"
    }
}
