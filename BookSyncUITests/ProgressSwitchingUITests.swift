import Vision
import XCTest

final class ProgressSwitchingUITests: XCTestCase {
    @MainActor func testSwitchFromSavedReadingAndResumeExactAudio() throws {
        #if targetEnvironment(simulator)
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "local.booksync.BookSync")
        app.launchArguments = ["--progress-review-fixture"]
        app.launch()
        let row = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "BookSync Switch Test,")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 25))
        row.tap()
        app.buttons["Read"].tap()
        let adoption = app.buttons["Use reading position"]
        let listen = app.buttons["Listen"]
        let alert = app.alerts.firstMatch
        let openingState = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            adoption.exists || alert.exists || listen.exists
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [openingState], timeout: 18), .completed)
        if !adoption.exists {
            if app.buttons["Open saved reading position independently"].exists {
                app.buttons["Open saved reading position independently"].tap()
            } else {
                XCTAssertTrue(listen.exists)
                try choose("Lantern Bend", in: app, nested: true)
                listen.tap()
                let independentAudio = app.buttons["Open saved listening position independently"]
                XCTAssertTrue(independentAudio.waitForExistence(timeout: 8))
                capture("Unmatched passage choices", app)
                independentAudio.tap()
            }
            app.navigationBars.buttons.element(boundBy: 0).tap()
            app.buttons["Read"].tap()
        }
        XCTAssertTrue(adoption.waitForExistence(timeout: 18))
        capture("Choose the first synchronized position", app)
        adoption.tap()
        let stayReading = app.alerts.buttons["Stay in reading mode"]
        if stayReading.waitForExistence(timeout: 2) { stayReading.tap() }
        try choose("River Walk", in: app, nested: true)
        XCTAssertTrue(listen.waitForExistence(timeout: 12), "A prepared reader must offer a switch to the mapped audiobook.")
        listen.tap()
        let pause = app.buttons["Pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 10))
        let elapsed = app.staticTexts["Elapsed time"].firstMatch
        func seconds() -> Int? {
            guard let value = elapsed.value as? String else { return nil }
            return value.split(separator: ":").compactMap { Int($0) }.reduce(0) { $0 * 60 + $1 }
        }
        func wait(_ condition: @escaping () -> Bool) -> Bool {
            XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)], timeout: 10) == .completed
        }
        capture("Synchronized full player", app)
        XCTAssertTrue(wait { (seconds() ?? 0) >= 11 })
        XCTAssertLessThan(try XCTUnwrap(seconds()), 24, "Reading the opening must seek into its generated 8–26s span.")
        app.buttons["Read"].tap()
        XCTAssertTrue(listen.waitForExistence(timeout: 10))
        let paused = try XCTUnwrap(seconds())
        XCTAssertGreaterThanOrEqual(paused, 11)
        listen.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(seconds()), paused)
        app.buttons["Collapse player"].tap()
        XCTAssertTrue(app.buttons["Expand player"].waitForExistence(timeout: 5))
        XCTAssertTrue(pause.exists)
        capture("Reader with compact player while listening", app)
        // Keep the media clock fixed while verifying the actual SwiftUI button and reflow.
        pause.tap()
        let previewTime = try XCTUnwrap(seconds())
        XCTAssertTrue((8..<26).contains(previewTime))
        let nextPage = app.buttons["Next"]
        let returnToNarration = app.buttons["Return to narration"]
        XCTAssertFalse(returnToNarration.exists)
        XCTAssertTrue(nextPage.isHittable)
        let originalPageBottom = nextPage.frame.midY
        try choose("Homecoming", in: app, nested: false)
        XCTAssertTrue(returnToNarration.waitForExistence(timeout: 8))
        XCTAssertTrue(wait { self.renders("the river was still", in: app) })
        XCTAssertEqual(nextPage.frame.midY, originalPageBottom, accuracy: 1,
                       "Showing Return to narration must not shrink the reader viewport.")
        XCTAssertEqual(seconds(), previewTime)
        returnToNarration.tap()
        var restoredFrames = 0
        XCTAssertTrue(wait {
            let restored = !returnToNarration.exists && self.renders("River Walk", in: app)
            restoredFrames = restored ? restoredFrames + 1 : 0
            return restoredFrames >= 2
        })
        XCTAssertEqual(nextPage.frame.midY, originalPageBottom, accuracy: 1)
        XCTAssertEqual(seconds(), previewTime)
        capture("Returned to the unchanged narration position", app)
        app.buttons["Read"].tap()
        XCTAssertEqual(nextPage.frame.midY, originalPageBottom, accuracy: 1,
                       "Opening Read from the compact player must preserve the visible reader height.")
        XCTAssertTrue(listen.waitForExistence(timeout: 8))
        XCTAssertEqual(nextPage.frame.midY, originalPageBottom, accuracy: 1)
        try choose("Homecoming", in: app, nested: false)
        listen.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 10))
        XCTAssertTrue(wait { (32..<48).contains(seconds() ?? 0) })
        pause.tap()
        let forward = app.buttons["Forward 15 seconds"], backward = app.buttons["Back 15 seconds"]
        forward.tap()
        forward.tap()
        XCTAssertTrue(wait { seconds() == 60 })
        backward.tap()
        backward.tap()
        XCTAssertTrue(wait { (29...30).contains(seconds() ?? 0) })
        let rawTime = try XCTUnwrap(seconds())
        app.buttons["Read"].tap()
        let stayListening = app.alerts.buttons["Stay in listening mode"]
        XCTAssertTrue(stayListening.waitForExistence(timeout: 8))
        let nearby = app.alerts.buttons["Read matched passage at 0:32"]
        XCTAssertTrue(nearby.exists, "A nearby trusted match must be an explicit choice at the confirmed audio gap.")
        XCTAssertTrue(hasText("Current listening position at", in: app.alerts.firstMatch).exists)
        XCTAssertTrue(hasText("Saved reading position", in: app.alerts.firstMatch).exists)
        XCTAssertTrue(hasText("Last matched reading passage", in: app.alerts.firstMatch).exists)
        capture("Explicit audio-gap recovery choices", app)
        stayListening.tap()
        XCTAssertEqual(seconds(), rawTime)
        XCTAssertTrue(app.buttons["Play"].exists)
        app.buttons["Read"].tap()
        XCTAssertTrue(nearby.waitForExistence(timeout: 8))
        nearby.tap()
        XCTAssertTrue(listen.waitForExistence(timeout: 8))
        XCTAssertTrue(wait { self.renders("the river was still", in: app) })
        XCTAssertEqual(seconds(), rawTime)
        XCTAssertTrue(app.buttons["Play"].exists)
        listen.tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 8))
        XCTAssertTrue(wait { (32..<48).contains(seconds() ?? 0) })
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Read"].waitForExistence(timeout: 8))
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        app.launch()
        let library = app.collectionViews.firstMatch
        XCTAssertTrue(library.waitForExistence(timeout: 18))
        for _ in 0..<5 where !row.isHittable { library.swipeUp() }
        XCTAssertTrue(row.isHittable)
        row.tap()
        app.buttons["Read"].tap()
        XCTAssertTrue(listen.waitForExistence(timeout: 12))
        XCTAssertTrue(app.buttons["Play"].exists)
        XCTAssertTrue((32..<50).contains(try XCTUnwrap(seconds())))
        capture("Reader and compact player at larger text after reopening", app)
        #else
        throw XCTSkip("Requires the generated fixture simulator.")
        #endif
    }

    @MainActor func testLowConfidenceReadingOffersAndOpensAnExplicitListeningMatch() throws {
        #if targetEnvironment(simulator)
        continueAfterFailure = false
        let app = launchFixture("--progress-review-low-confidence")
        XCTAssertTrue(hasText("Reading and listening sync where passages match.", in: app).waitForExistence(timeout: 8))
        app.buttons["Read"].tap()
        let adoption = app.buttons["Use reading position"]
        XCTAssertTrue(adoption.waitForExistence(timeout: 18))
        adoption.tap()
        let alert = app.alerts.firstMatch
        let listen = app.buttons["Listen"]
        XCTAssertTrue(listen.waitForExistence(timeout: 8))
        XCTAssertFalse(alert.exists)
        listen.tap()
        let candidate = alert.buttons["Listen to matched passage at 0:08"]
        XCTAssertTrue(candidate.waitForExistence(timeout: 8))
        XCTAssertTrue(hasText("Current reading position in River Walk", in: alert).exists)
        XCTAssertTrue(hasText("Saved listening position at 0:39", in: alert).exists)
        XCTAssertTrue(alert.buttons["Open saved listening position independently"].exists)
        capture("Explicit reading-gap recovery choices", app)
        alert.buttons["Stay in reading mode"].tap()
        XCTAssertTrue(listen.waitForExistence(timeout: 8))
        XCTAssertEqual(app.staticTexts["Elapsed time"].firstMatch.value as? String, "0:39")
        listen.tap()
        XCTAssertTrue(candidate.waitForExistence(timeout: 8))
        candidate.tap()
        XCTAssertTrue(app.navigationBars["Listen"].waitForExistence(timeout: 8))
        let pause = app.buttons["Pause"]
        XCTAssertTrue(pause.waitForExistence(timeout: 8))
        pause.tap()
        let elapsed = try XCTUnwrap(app.staticTexts["Elapsed time"].firstMatch.value as? String)
        let second = try XCTUnwrap(Int(elapsed.split(separator: ":").last ?? ""))
        XCTAssertTrue((8..<26).contains(second))
        #else
        throw XCTSkip("Requires the generated fixture simulator.")
        #endif
    }

    @MainActor func testMismatchShowsSourceGuidanceAndKeepsBothFormatsIndependent() throws {
        #if targetEnvironment(simulator)
        continueAfterFailure = false
        let app = launchFixture("--progress-review-mismatch")
        XCTAssertTrue(hasText("BookSync found no reliable matches.", in: app).waitForExistence(timeout: 8))
        capture("Book Details reports the mismatch", app)
        let preparation = app.buttons["Preparation and retry"]
        XCTAssertTrue(preparation.waitForExistence(timeout: 8))
        preparation.tap()
        XCTAssertTrue(app.buttons["Retry preparation"].waitForExistence(timeout: 8))
        XCTAssertTrue(hasText("unabridged", in: app).exists)
        capture("Preparation explains edition requirements and retry", app)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Read"].tap()
        XCTAssertTrue(app.buttons["Contents"].waitForExistence(timeout: 12))
        XCTAssertFalse(app.buttons["Listen"].exists)
        try choose("Homecoming", in: app, nested: false)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let listen = app.buttons["Listen"]
        XCTAssertTrue(listen.waitForExistence(timeout: 8))
        listen.tap()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 12))
        XCTAssertFalse(app.buttons["Read"].exists)
        let elapsed = app.staticTexts["Elapsed time"].firstMatch
        XCTAssertEqual(elapsed.value as? String, "0:39")
        app.buttons["Back 15 seconds"].tap()
        let saved = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in elapsed.value as? String == "0:24" }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [saved], timeout: 8), .completed)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Read"].tap()
        let position = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in self.renders("the river was still", in: app) }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [position], timeout: 12), .completed)
        #else
        throw XCTSkip("Requires the generated fixture simulator.")
        #endif
    }

    @MainActor private func launchFixture(_ scenario: String) -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: "local.booksync.BookSync")
        app.launchArguments = ["--progress-review-fixture", scenario]
        app.launch()
        let row = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "BookSync Switch Test,")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 25))
        row.tap()
        return app
    }

    @MainActor private func hasText(_ text: String, in element: XCUIElement) -> XCUIElement {
        element.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
    }

    @MainActor private func renders(_ phrase: String, in app: XCUIApplication) -> Bool {
        guard let image = app.screenshot().image.cgImage else { return false }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        guard (try? VNImageRequestHandler(cgImage: image).perform([request])) != nil else { return false }
        return request.results?.contains { $0.topCandidates(1).first?.string.localizedCaseInsensitiveContains(phrase) == true } == true
    }

    @MainActor private func capture(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor private func choose(_ chapter: String, in app: XCUIApplication, nested: Bool) throws {
        let contents = app.buttons["Contents"]
        XCTAssertTrue(contents.waitForExistence(timeout: 8))
        contents.tap()
        let entry = app.buttons[chapter]
        if nested && !entry.exists {
            app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "Part One")).firstMatch.tap()
        }
        XCTAssertTrue(entry.waitForExistence(timeout: 3))
        entry.tap()
    }
}
