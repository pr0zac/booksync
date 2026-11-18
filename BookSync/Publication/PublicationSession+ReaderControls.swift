import Foundation
import ReadiumNavigator
import ReadiumShared
import UIKit
import WebKit

extension PublicationSession {
    /// Child-node indices distinguish repeated words without copying selected text.
    private static let selectionIdentity = """
    (() => {
        const s = getSelection();
        if (!s || s.rangeCount !== 1 || s.isCollapsed) return '';
        const r = s.getRangeAt(0);
        function address(node) {
            const result = [];
            while (node.parentNode) {
                result.push(Array.prototype.indexOf.call(node.parentNode.childNodes, node));
                node = node.parentNode;
            }
            return result.reverse();
        }
        return JSON.stringify([location.pathname, address(r.startContainer), r.startOffset,
                               address(r.endContainer), r.endOffset]);
    })()
    """

    func selectedPosition(in navigator: EPUBNavigatorViewController, feedbackToken: UUID? = nil,
                          awaitNavigationSettlement: (@MainActor () async -> Bool)? = nil) async -> (Locator, String)? {
        let request = navigationRequest
        guard let before = await viewport(in: navigator),
              case let .success(raw) = await navigator.evaluateJavaScript(Self.selectionIdentity),
              let signature = raw as? String, !signature.isEmpty,
              let locator = await navigator.firstVisibleElementLocator(), request == navigationRequest else { return nil }
        // Indexed sentences are ordered and disjoint. Compare DOM boundaries in
        // the live document and verify the semantic source of the containing range.
        let candidates = sentences.filter { $0.href == locator.href.string }
        var search = 0..<candidates.count
        while !search.isEmpty, !Task.isCancelled, request == navigationRequest {
            let middle = search.lowerBound + search.count / 2
            let candidate = candidates[middle]
            guard let script = try? PreciseSentenceScript.make(sentence: candidate, scroll: false, readerOperation: .select, selectionToken: feedbackToken),
                  case let .success(value) = await navigator.evaluateJavaScript("[\(Self.selectionIdentity), \(script)]"),
                  let parts = value as? [Any], parts.first as? String == signature,
                  let result = parts.last as? [String: Any] else { return nil }
            if result["ok"] as? Bool == true {
                // Keep the original source, locator, and selection checks across an issued narration jump.
                if let awaitNavigationSettlement, !(await awaitNavigationSettlement()) { return nil }
                guard request == navigationRequest, !Task.isCancelled,
                      await viewport(in: navigator) == before, request == navigationRequest,
                      case let .success(last) = await navigator.evaluateJavaScript(Self.selectionIdentity),
                      last as? String == signature, request == navigationRequest, !Task.isCancelled else { return nil }
                return (locator, candidate.id)
            }
            switch result["side"] as? Int {
            case -1: search = search.lowerBound..<middle
            case 1: search = (middle + 1)..<search.upperBound
            default: return nil
            }
        }
        return nil
    }

    // The selection resolver staged this exact, semantically verified whole range.
    // Only a durable save promotes it into a visible, non-scrolling decoration.
    func markSavedSelection(_ token: UUID, in navigator: EPUBNavigatorViewController) async {
        _ = await navigator.evaluateJavaScript("""
            (() => {
                const pending = document.__bookSyncPendingSentence;
                if (pending?.token !== '\(token.uuidString)') return;
                delete document.__bookSyncPendingSentence;
                if (!pending.range.startContainer.isConnected || !pending.range.endContainer.isConnected) return;
                if (![...pending.range.getClientRects()].some(r => r.width && r.height && r.right > 0 &&
                    r.left < innerWidth && r.bottom > 0 && r.top < innerHeight)) return;
                if (!document.getElementById('booksync-saved-style')) {
                    const style = document.createElementNS('http://www.w3.org/1999/xhtml', 'style');
                    style.id = 'booksync-saved-style';
                    style.textContent = '::highlight(booksync-saved) { background-color: #ffdc4d; color: #151515; }';
                    document.head.appendChild(style);
                }
                document.__bookSyncSavedToken = pending.token;
                CSS.highlights.set('booksync-saved', new Highlight(pending.range));
            })()
            """)
    }

    func clearSavedSelection(_ token: UUID, in navigator: EPUBNavigatorViewController) {
        guard let view = navigator.viewIfLoaded else { return }
        let script = """
            (() => {
                const token = '\(token.uuidString)';
                if (document.__bookSyncPendingSentence?.token === token) delete document.__bookSyncPendingSentence;
                if (document.__bookSyncSavedToken === token) {
                    delete document.__bookSyncSavedToken;
                    CSS.highlights.delete('booksync-saved');
                }
            })()
            """
        for web in Self.webViews(in: view) { web.evaluateJavaScript(script, completionHandler: nil) }
    }

    struct ChapterTarget {
        let locator: Locator
        let viewport: Viewport
    }

    func position(at target: ChapterTarget, in navigator: EPUBNavigatorViewController) async throws -> (Locator, String?) {
        let anchor = await firstFullyVisibleSentence(in: navigator, at: target.viewport)
        guard await viewport(in: navigator) == target.viewport else {
            throw PublicationSessionError.unresolvedSource("chapter-position")
        }
        return (target.locator, anchor)
    }

    /// The SDK interpolates locator fragments into its page script. Pass only
    /// the spine resource to the navigator and look up the decoded ID as data.
    @discardableResult func openChapter(_ link: Link, in navigator: EPUBNavigatorViewController) async throws -> ChapterTarget {
        let request = navigationRequest
        let parts = link.href.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
        guard !link.templated, let rawPath = parts.first,
              let path = String(rawPath).removingPercentEncoding, !path.isEmpty,
              !path.hasPrefix("/"), !path.contains("\\"), !path.contains(":"),
              !path.split(separator: "/").contains(".."),
              let spine = publication.readingOrder.first(where: { $0.href == rawPath }),
              let href = AnyURL(string: spine.href) else { throw PublicationSessionError.unresolvedSource("chapter") }
        let fragment: String?
        if parts.count == 2, !parts[1].isEmpty {
            guard let id = String(parts[1]).removingPercentEncoding else { throw PublicationSessionError.unresolvedSource("fragment") }
            fragment = id
        } else { fragment = nil }
        let locator = Locator(href: href, mediaType: spine.mediaType ?? .xhtml, locations: .init(progression: 0))
        if navigator.currentLocation?.href != href || fragment == nil {
            guard await navigator.go(to: locator, options: .none) else { throw PublicationSessionError.unresolvedSource("chapter") }
        }
        let id = String(decoding: try JSONEncoder().encode(fragment), as: UTF8.self)
        let suffix = String(decoding: try JSONEncoder().encode("/" + path), as: UTF8.self)
        let script = """
        (() => {
            if (!decodeURIComponent(location.pathname).endsWith(\(suffix)) || !innerWidth) return 'loading';
            const id = \(id);
            if (id === null) return scrollX < 1 ? 'ready' : 'loading';
            const target = document.getElementById(id);
            if (!target) return 'missing';
            const rect = target.getClientRects()[0];
            if (!rect || !rect.height) return 'missing';
            const left = Math.floor((rect.left + scrollX + 1) / innerWidth) * innerWidth;
            document.scrollingElement.scrollTo({left, top: 0, behavior: 'instant'});
            const actual = target.getClientRects()[0];
            return actual && actual.right > 0 && actual.left < innerWidth &&
                actual.bottom > 0 && actual.top < innerHeight ? 'ready' : 'loading';
        })()
        """
        var matches = 0, previous: Viewport?
        for _ in 0..<60 {
            guard request == navigationRequest, !Task.isCancelled else { throw CancellationError() }
            if case let .success(raw) = await navigator.evaluateJavaScript("[\(script), \(Viewport.script)]"),
               let pair = raw as? [Any], pair.count == 2, let current = Viewport(pair[1]) {
                let value = pair[0]
                if value as? String == "missing" { throw PublicationSessionError.unresolvedSource("fragment") }
                if value as? String == "ready", navigator.currentLocation?.href == href {
                    matches = current == previous ? matches + 1 : 1
                    if matches >= 2, request == navigationRequest {
                        let raw = locator.copy(locations: { $0.fragments = fragment.map { [$0] } ?? [] })
                        return ChapterTarget(locator: raw, viewport: current)
                    }
                    previous = current
                } else { matches = 0 }
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw PublicationSessionError.unresolvedSource("chapter-layout")
    }

    func restoreReaderAnchor(_ id: String, in navigator: EPUBNavigatorViewController, origin: ReaderNavigationOrigin,
                             whileCurrent: () -> Bool) async throws {
        guard let source = sentences.first(where: { $0.id == id }) else { throw PublicationSessionError.unknownSentence }
        let query = try PreciseSentenceScript.make(sentence: source, scroll: false, readerOperation: .checkStart)
        for _ in 0..<3 {
            guard whileCurrent(), !Task.isCancelled else { throw CancellationError() }
            try await go(to: id, in: navigator, origin: origin, decorate: false)
            let request = navigationRequest
            var previous: Viewport?, stable = 0
            for _ in 0..<16 {
                try await Task.sleep(for: .milliseconds(50))
                guard whileCurrent(), request == navigationRequest else { throw CancellationError() }
                guard case let .success(raw) = await navigator.evaluateJavaScript(query),
                      (raw as? [String: Any])?["ok"] as? Bool == true else { break }
                let current = await viewport(in: navigator)
                guard whileCurrent(), request == navigationRequest else { throw CancellationError() }
                stable = current != nil && current == previous ? stable + 1 : 1
                if stable >= 9 { return }
                previous = current
            }
        }
        throw PublicationSessionError.unresolvedSource("source-layout")
    }

    func waitForAppearance(_ preferences: ReaderPreferences, style: UIUserInterfaceStyle,
                           in navigator: EPUBNavigatorViewController, whileCurrent: () -> Bool) async throws {
        let night = preferences.resolvedTheme(for: style) == .dark
        let script = """
        (() => {
            const css = document.documentElement.style;
            const scale = parseFloat(css.getPropertyValue('--USER__fontSize'));
            const theme = css.getPropertyValue('--USER__appearance').trim();
            if (Math.abs(scale - \(preferences.fontScale * 100)) > 0.01 || !Number.isFinite(scale) ||
                theme !== '\(night ? "readium-night-on" : "")' || !innerWidth) return null;
            return JSON.stringify([location.pathname, innerWidth, innerHeight, document.scrollingElement.scrollWidth,
                                   getComputedStyle(document.body).fontSize, scrollX, scrollY]);
        })()
        """
        var previous: String?, stable = 0
        for _ in 0..<80 {
            guard whileCurrent(), !Task.isCancelled else { throw CancellationError() }
            if case let .success(raw) = await navigator.evaluateJavaScript(script), let geometry = raw as? String {
                stable = geometry == previous ? stable + 1 : 1
                // The pinned navigator defers final page/snap updates by 0.3 seconds.
                if stable >= 9, whileCurrent() { return }
                previous = geometry
            } else { stable = 0 }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw PublicationSessionError.unresolvedSource("appearance")
    }
}
