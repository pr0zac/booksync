import ReadiumNavigator

/// Serializes decoration on the navigator, independently of playback and saving.
@MainActor final class NarrationFollower {
    private var sentenceID: String?
    private var work: Task<Void, Never>?
    private var mayHaveHighlight = false
    private(set) var failedSentence: String?

    func display(_ sentence: String?, in session: PublicationSession, navigator: EPUBNavigatorViewController,
                 onFailure: @escaping () -> Void) {
        guard sentence != sentenceID else { return }
        sentenceID = sentence
        failedSentence = nil
        if let work { work.cancel() }
        else { render(in: session, navigator: navigator, onFailure: onFailure) }
    }

    func waitForNavigationSettlement() async -> Bool {
        // Readium rejects a new jump or page move while a submitted jump is settling.
        let deadline = ContinuousClock.now + .seconds(2)
        while work != nil {
            guard ContinuousClock.now < deadline else { return false }
            do { try await Task.sleep(for: .milliseconds(20)) } catch { return false }
        }
        return !Task.isCancelled
    }

    private func render(in session: PublicationSession, navigator: EPUBNavigatorViewController,
                        onFailure: @escaping () -> Void) {
        let sentence = sentenceID
        guard sentence != nil || mayHaveHighlight else { return }
        work = Task { [weak self] in
            guard let self else { return }
            defer {
                self.work = nil
                // An already submitted WebKit call can complete after cancellation.
                // Apply the latest request only after that call has returned.
                if Task.isCancelled { self.render(in: session, navigator: navigator, onFailure: onFailure) }
            }
            guard !Task.isCancelled else { return }
            if let sentence {
                self.mayHaveHighlight = true
                do { try await session.highlight(sentence, in: navigator, following: true, timeout: .seconds(2)) }
                catch {
                    guard !Task.isCancelled else { return }
                    self.mayHaveHighlight = !(await session.clearHighlight(in: navigator))
                    guard !Task.isCancelled else { return }
                    self.failedSentence = sentence
                    onFailure()
                }
            } else {
                self.mayHaveHighlight = !(await session.clearHighlight(in: navigator))
            }
        }
    }
}
