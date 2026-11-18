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
        let independentRead = app.buttons["Open saved reading position independently"]
        if !adoption.waitForExistence(timeout: 3) {
            if independentRead.waitForExistence(timeout: 2) {
                independentRead.tap()
            } else {
                XCTAssertTrue(listen.waitForExistence(timeout: 12))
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
        XCTAssertTrue(adoption.waitForExistence(timeout: 10))
        capture("Choose the first synchronized position", app)
        adoption.tap()
        let stay = app.buttons["Stay here"]
        if stay.waitForExistence(timeout: 2) { stay.tap() }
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
        try choose("Homecoming", in: app, nested: false)
        let returnToNarration = app.buttons["Return to narration"]
        XCTAssertTrue(returnToNarration.waitForExistence(timeout: 8))
        XCTAssertTrue(wait { self.renders("the river was still", in: app) })
        XCTAssertEqual(seconds(), previewTime)
        returnToNarration.tap()
        var restoredFrames = 0
        XCTAssertTrue(wait {
            let restored = !returnToNarration.exists && self.renders("River Walk", in: app)
            restoredFrames = restored ? restoredFrames + 1 : 0
            return restoredFrames >= 2
        })
        XCTAssertEqual(seconds(), previewTime)
        capture("Returned to the unchanged narration position", app)
        app.buttons["Read"].tap()
        XCTAssertTrue(listen.waitForExistence(timeout: 8))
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
        app.buttons["Read"].tap()
        XCTAssertTrue(stay.waitForExistence(timeout: 8))
        stay.tap()
        app.buttons["Play"].tap()
        XCTAssertTrue(pause.waitForExistence(timeout: 8))
        XCTAssertTrue(wait { (32..<48).contains(seconds() ?? 0) })
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Read"].waitForExistence(timeout: 8))
        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        app.launch()
        XCTAssertTrue(row.waitForExistence(timeout: 18))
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
