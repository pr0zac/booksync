import XCTest

final class AccessibilityTests: XCTestCase {
    private let sourceTitle = "BookSync Source Mapping EPUB 3,"

    @MainActor func testClearingTheImportTitleKeepsItReadyForReplacement() throws {
        #if targetEnvironment(simulator)
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "local.booksync.BookSync")
        app.launchArguments = ["--import-review-fixture", "--player-review-m4b"]
        app.launch()
        try require(app.navigationBars["Review"])
        let title = try require(app.textFields["Title"])
        XCTAssertEqual(title.value as? String, "BookSync Source Mapping EPUB 3")
        let add = try require(app.buttons["Add to library"])
        XCTAssertTrue(add.isEnabled)

        let clear = try require(app.buttons["Clear title"])
        XCTAssertGreaterThanOrEqual(clear.frame.width, 44)
        XCTAssertGreaterThanOrEqual(clear.frame.height, 44)
        clear.tap()
        XCTAssertEqual(title.value as? String, title.placeholderValue)
        XCTAssertFalse(add.isEnabled)

        title.typeText("Replacement title")
        XCTAssertEqual(title.value as? String, "Replacement title")
        XCTAssertTrue(add.isEnabled)
        try require(app.buttons["Close"]).tap()
        try require(app.navigationBars["BookSync"])
        #else
        throw XCTSkip("Requires a fresh generated import fixture on the simulator.")
        #endif
    }

    @MainActor func testNativeScreenAudits() throws {
        #if targetEnvironment(simulator)
        continueAfterFailure = true
        let app = XCUIApplication(bundleIdentifier: "local.booksync.BookSync")
        app.launchArguments = ["-AppleInterfaceStyle", "Light"]
        app.launch()
        let library = app.navigationBars["BookSync"]
        try require(library)
        try require(app.staticTexts.matching(NSPredicate(format: "label IN %@", ["BookSync Switch Test", "No books yet", "BookSync Source Mapping EPUB 3"])).firstMatch)
        try audit("Library", in: app)
        app.buttons["Add Book"].firstMatch.tap()
        try require(app.buttons["Close"])
        try audit("Add Book", in: app)
        app.buttons["Close"].tap()

        app.terminate()
        app.launchArguments.append("--import-review-fixture")
        app.launch()
        try require(app.navigationBars["Review"])
        let isDuplicate = existingPairMessage(in: app).exists
        if !isDuplicate {
            let bookFile = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND value == %@", "Book", "booksync-ui-fixture.epub")).firstMatch
            let audioFile = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND value == %@", "Audiobook", "booksync-ui-fixture.mp3")).firstMatch
            try require(bookFile)
            try require(audioFile)
        }
        try audit("Import review", in: app)
        let add = app.buttons["Add to library"]
        if add.exists { add.tap() }
        else { try require(app.buttons["Open Existing"]).tap() }

        let details = app.navigationBars["Book Details"]
        if !details.waitForExistence(timeout: 3) {
            try require(library)
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", sourceTitle)).firstMatch
            try require(row).tap()
        }
        try require(details)
        try audit("Book Details", in: app)
        try require(app.buttons["Preparation and retry"]).tap()
        try require(app.navigationBars["Preparation"])
        try audit("Preparation", in: app)
        app.navigationBars.buttons.element(boundBy: 0).tap()

        try require(app.buttons["Read"]).tap()
        try require(app.buttons["Previous"])
        let heading = app.webViews.descendants(matching: .any)
            .matching(NSPredicate(format: "label IN %@", ["First Chapter", "Last Chapter"])).firstMatch
        try require(heading)
        try audit("Reader", in: app)
        try require(app.buttons["Contents"]).tap()
        try require(app.navigationBars["Contents"])
        try audit("Contents", in: app)
        app.buttons["Done"].tap()
        try require(app.buttons["Appearance"]).tap()
        try require(app.navigationBars["Appearance"])
        try audit("Appearance", in: app)
        app.buttons["Done"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()

        try require(app.buttons["Listen"]).tap()
        try require(app.sliders["Audio position"])
        let collapse = try require(app.buttons["Collapse player"])
        assertPlayerTarget(collapse)
        try audit("Full Player", in: app)
        collapse.tap()
        assertPlayerTarget(try require(app.buttons["Expand player"]))
        try audit("Compact Player", in: app)
        #else
        throw XCTSkip("Requires the generated-fixture simulator.")
        #endif
    }

    @MainActor func testShowsLargeTextAndDarkPlayer() throws {
        #if targetEnvironment(simulator)
        let app = XCUIApplication(bundleIdentifier: "local.booksync.BookSync")
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL", "--player-review-dark", "--import-review-fixture"]
        app.launch()
        try require(app.navigationBars["Review"])
        if existingPairMessage(in: app).exists {
            try show(app.buttons["Open Existing"], in: app).tap()
        } else {
            try show(app.buttons["Add to library"], in: app).tap()
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", sourceTitle)).firstMatch
            try show(row, in: app).tap()
        }
        try require(app.navigationBars["Book Details"])
        try show(app.buttons["Preparation and retry"], in: app).tap()
        try require(app.navigationBars["Preparation"])
        let status = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND value == %@", "Status", "Not prepared")).firstMatch
        try show(status, in: app)
        try show(app.switches["Keep screen awake during preparation"], in: app)
        try audit("Preparation at accessibility text size", in: app)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let listen = app.buttons["Listen"]
        for _ in 0..<5 where !listen.isHittable { app.swipeDown() }
        try require(listen).tap()
        let collapse = try show(app.buttons["Collapse player"], in: app)
        assertPlayerTarget(collapse)
        try audit("Dark Player at accessibility text size", in: app)
        collapse.tap()
        assertPlayerTarget(try require(app.buttons["Expand player"]))
        try audit("Dark compact Player at accessibility text size", in: app)
        #else
        throw XCTSkip("Requires the generated-fixture simulator.")
        #endif
    }

    @MainActor private func existingPairMessage(in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "This pair is already in your library")).firstMatch
    }

    @MainActor @discardableResult
    private func require(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) throws -> XCUIElement {
        try XCTUnwrap(element.waitForExistence(timeout: 12) ? element : nil, file: file, line: line)
    }

    @MainActor @discardableResult
    private func show(_ element: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) throws -> XCUIElement {
        for _ in 0..<6 where !element.isHittable { app.swipeUp() }
        return try XCTUnwrap(element.isHittable ? element : nil, file: file, line: line)
    }

    @MainActor private func assertPlayerTarget(_ button: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertGreaterThanOrEqual(button.frame.width, 44, file: file, line: line)
        XCTAssertGreaterThanOrEqual(button.frame.height, 44, file: file, line: line)
    }

    @MainActor private func audit(_ screen: String, in app: XCUIApplication) throws {
        try XCTContext.runActivity(named: "Audit \(screen)") { activity in
            let screenshot = XCTAttachment(screenshot: app.screenshot())
            screenshot.name = screen
            screenshot.lifetime = .keepAlways
            activity.add(screenshot)
            // Visual findings need the rendered screen to distinguish system
            // styling and accessibility-only labels from clipping or contrast.
            try app.performAccessibilityAudit(for: [.contrast, .dynamicType, .textClipped]) { issue in
                let finding = XCTAttachment(string: "\(issue.element?.label ?? "Unidentified element"): \(issue.compactDescription)")
                finding.name = "Visual audit finding"
                finding.lifetime = .keepAlways
                activity.add(finding)
                return true
            }
            try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription, .trait])
        }
    }
}
