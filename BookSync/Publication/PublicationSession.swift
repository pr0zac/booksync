import BookSyncPublication
import Foundation
@preconcurrency import ReadiumNavigator
@preconcurrency import ReadiumShared
import UIKit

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
        return navigator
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
