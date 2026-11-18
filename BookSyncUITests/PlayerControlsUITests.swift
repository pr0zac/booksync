import XCTest

final class PlayerControlsUITests: XCTestCase {
    @MainActor func testGeneratedPlayerControls() throws {
        #if targetEnvironment(simulator)
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "local.booksync.BookSync")
        app.launchArguments = ["-AppleInterfaceStyle", "Light"]
        app.launch()
        let row = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "BookSync Source Mapping EPUB 3,")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 12), "Seed the generated SourceMapping3 and AudioPulses pair.")
        row.tap()
        app.buttons["Listen"].tap()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.sliders["Audio position"].waitForExistence(timeout: 3), "A playable audiobook needs an accessible seek timeline.")
        XCTAssertTrue(app.buttons["Playback speed"].exists)
        capture("Full player - unchaptered MP3")
        app.buttons["Forward 15 seconds"].tap()
        app.buttons["Back 15 seconds"].tap()
        app.buttons["Collapse player"].tap()
        XCTAssertTrue(app.buttons["Play"].exists)
        app.buttons["Expand player"].tap()
        XCTAssertTrue(app.sliders["Audio position"].exists)
        // The longer generated M4B has native chapters and enough space
        // on either side to distinguish the two relative skips.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let chaptersRow = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "BookSync Source Mapping EPUB 2,")).firstMatch
        XCTAssertTrue(chaptersRow.waitForExistence(timeout: 8), "Seed SourceMapping2 with PlayerChapters.m4b.")
        chaptersRow.tap()
        app.buttons["Listen"].tap()
        let middle = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "Middle Tone")).firstMatch
        XCTAssertTrue(middle.waitForExistence(timeout: 10))
        capture("Chaptered M4B - full player")
        middle.tap()
        let elapsed = app.staticTexts["Elapsed time"]
        func reaches(_ time: String) -> Bool {
            XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", time), object: elapsed)], timeout: 4) == .completed
        }
        XCTAssertTrue(reaches("0:20"))
        let slider = app.sliders["Audio position"]
        slider.coordinate(withNormalizedOffset: .init(dx: 0.34, dy: 0.5)).press(
            forDuration: 0.3, thenDragTo: slider.coordinate(withNormalizedOffset: .init(dx: 0.60, dy: 0.5)))
        let dragged = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value IN %@", (36...42).map { "0:" + String($0) }), object: elapsed)
        XCTAssertEqual(XCTWaiter.wait(for: [dragged], timeout: 4), .completed)
        middle.tap()
        XCTAssertTrue(reaches("0:20"))
        app.buttons["Forward 15 seconds"].tap()
        XCTAssertTrue(reaches("0:35"))
        app.buttons["Back 15 seconds"].tap()
        XCTAssertTrue(reaches("0:20"))
        app.buttons["Playback speed"].tap()
        XCTAssertTrue(app.buttons["1.5×"].waitForExistence(timeout: 4))
        capture("Playback speed presets")
        app.buttons["1.5×"].tap()
        app.buttons["Collapse player"].tap()
        XCTAssertTrue(reaches("0:20"))
        capture("Compact player")
        app.buttons["Play"].tap()
        app.buttons["Pause"].tap()
        app.buttons["Expand player"].tap()
        XCTAssertEqual(app.buttons["Playback speed"].value as? String, "1.5×")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Listen"].tap()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["Playback speed"].value as? String, "1.5×")
        app.buttons["Playback speed"].tap()
        app.buttons["1×"].tap()

        app.terminate()
        app.launchArguments = ["--player-review-dark", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        app.launch()
        XCTAssertTrue(app.navigationBars["BookSync"].waitForExistence(timeout: 10))
        reveal(chaptersRow, in: app)
        XCTAssertTrue(chaptersRow.isHittable)
        chaptersRow.tap()
        let listen = app.buttons["Listen"]
        reveal(listen, in: app)
        XCTAssertTrue(listen.isHittable)
        listen.tap()
        let collapse = app.buttons["Collapse player"]
        XCTAssertTrue(collapse.waitForExistence(timeout: 10))
        capture("Dark full player - accessibility text")
        let speed = app.buttons["Playback speed"]
        reveal(speed, in: app)
        XCTAssertTrue(speed.isHittable)
        reveal(middle, in: app)
        XCTAssertTrue(middle.isHittable)
        capture("Dark chapters - accessibility text")
        middle.tap()
        for _ in 0..<5 where !collapse.isHittable { app.swipeDown() }
        collapse.tap()
        XCTAssertTrue(app.buttons["Play"].isHittable && app.buttons["Forward 15 seconds"].isHittable)
        capture("Dark compact player - accessibility text")
        #else
        throw XCTSkip("Requires the generated-fixture simulator.")
        #endif
    }

    @MainActor func testGeneratedPlaybackContinuesThroughHomeAndRestoresPausedTime() throws {
        #if targetEnvironment(simulator)
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "local.booksync.BookSync")
        app.launch()
        let row = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "BookSync Source Mapping EPUB 2,")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 12), "Seed SourceMapping2 with PlayerChapters.m4b.")
        row.tap()
        app.buttons["Listen"].tap()
        let middle = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "Middle Tone")).firstMatch
        XCTAssertTrue(middle.waitForExistence(timeout: 10))
        let speed = app.buttons["Playback speed"]
        if speed.value as? String != "1×" {
            speed.tap()
            app.buttons["1×"].tap()
        }
        let elapsed = app.staticTexts["Elapsed time"]
        middle.tap()
        XCTAssertTrue(elapsed.waitForExistence(timeout: 5))
        let atChapterStart = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "0:20"), object: elapsed)
        XCTAssertEqual(XCTWaiter.wait(for: [atChapterStart], timeout: 5), .completed)
        app.buttons["Play"].tap()
        XCTAssertTrue(app.buttons["Pause"].exists)
        let moved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value IN %@", (21...25).map { "0:\($0)" }), object: elapsed)
        XCTAssertEqual(XCTWaiter.wait(for: [moved], timeout: 5), .completed)
        let beforeHome = try originalMediaSeconds(elapsed)

        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 5) || app.state == .runningBackgroundSuspended)
        Thread.sleep(forTimeInterval: 8)
        app.activate()
        XCTAssertTrue(elapsed.waitForExistence(timeout: 5))
        let afterHome = try originalMediaSeconds(elapsed)
        XCTAssertGreaterThanOrEqual(afterHome - beforeHome, 7, "Original media time should advance while the app is on Home.")
        let pause = app.buttons["Pause"]
        XCTAssertTrue(pause.exists)
        pause.tap()
        XCTAssertTrue(app.buttons["Play"].exists)
        let paused = try originalMediaSeconds(elapsed)

        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Listen"].tap()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 10))
        XCTAssertEqual(try originalMediaSeconds(elapsed), paused)
        #else
        throw XCTSkip("Requires the generated-fixture simulator.")
        #endif
    }

    @MainActor private func originalMediaSeconds(_ elapsed: XCUIElement) throws -> Int {
        let label = try XCTUnwrap(elapsed.value as? String)
        let parts = label.split(separator: ":").compactMap { Int($0) }
        XCTAssertEqual(parts.count, 2, "Expected the generated one-minute fixture's elapsed time.")
        return parts.reduce(0) { $0 * 60 + $1 }
    }

    @MainActor private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<5 where !element.isHittable { app.swipeUp() }
    }

    @MainActor private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
