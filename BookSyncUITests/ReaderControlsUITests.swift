import UIKit
import Vision
import XCTest

final class ReaderControlsUITests: XCTestCase {
    @MainActor func testContentsAppearanceSelectionRotationAndReopen() throws {
        #if targetEnvironment(simulator)
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication(bundleIdentifier: "local.booksync.BookSync")
        app.launch()
        let row = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "BookSync Reader Controls,")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Import the generated ReaderControls and AudioPulses pair.")
        row.tap()
        let read = app.buttons["Read"]
        read.tap()
        let contents = app.buttons["Contents"], appearance = app.buttons["Appearance"]
        XCTAssertTrue(contents.waitForExistence(timeout: 10))
        appearance.tap()
        app.buttons["System"].tap()
        try setTextSize(100, in: app)
        app.buttons["Done"].tap()
        contents.tap()
        capture("Nested contents", app)
        app.buttons.containing(NSPredicate(format: "label CONTAINS %@", "Part One")).firstMatch.tap()
        app.buttons["Lantern Bend"].tap()
        _ = try renderedWord("Bend", in: app)
        let action = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Continue from this sentence")).firstMatch
        for _ in 0..<3 {
            let word = try renderedWord("café", in: app)
            app.coordinate(withNormalizedOffset: word).press(forDuration: 1.2)
            if action.waitForExistence(timeout: 3) { break }
        }
        XCTAssertTrue(action.exists, "Native long press must offer the reader’s sentence action.")
        capture("Native sentence menu", app)
        action.tap()
        XCTAssertTrue(app.staticTexts["Reading position saved."].waitForExistence(timeout: 5))
        capture("Saved sentence confirmation", app)
        appearance.tap()
        app.buttons["Dark"].tap()
        try setTextSize(120, in: app)
        capture("Dark larger type settings", app)
        app.buttons["Done"].tap()
        _ = try renderedWord("café", in: app)
        capture("Dark larger type passage", app)
        XCUIDevice.shared.orientation = .landscapeRight
        _ = try renderedWord("café", in: app)
        capture("Landscape passage", app)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(read.waitForExistence(timeout: 5))
        XCUIDevice.shared.orientation = .portrait
        read.tap()
        _ = try renderedWord("Bend", in: app)
        _ = try renderedWord("café", in: app)
        appearance.tap()
        app.buttons["System"].tap()
        try setTextSize(100, in: app)
        app.buttons["Done"].tap()
        _ = try renderedWord("café", in: app)
        capture("Restored system appearance", app)
        #else
        throw XCTSkip("Requires the generated-fixture simulator.")
        #endif
    }

    @MainActor private func setTextSize(_ target: Int, in app: XCUIApplication) throws {
        let stepper = app.steppers.firstMatch
        XCTAssertTrue(stepper.waitForExistence(timeout: 5))
        for _ in 0..<14 {
            let value = try XCTUnwrap(stepper.value as? String)
            let size = try XCTUnwrap(Int(value.filter(\.isNumber)))
            if size == target { return }
            stepper.buttons[size < target ? "Increment" : "Decrement"].tap()
        }
        XCTFail("The text size did not settle at \(target) percent.")
    }

    // OCR locates a generated word on the rendered page independently of the
    // application's source index and the platform's WebKit accessibility tree.
    @MainActor private func renderedWord(_ word: String, in app: XCUIApplication) throws -> CGVector {
        let deadline = Date().addingTimeInterval(15)
        while Date() < deadline {
            // XCUIApplication can crop its window with stale portrait bounds
            // after rotation. Use the full generated-fixture simulator screen.
            let screenshot = XCUIScreen.main.screenshot().image
            let image = try XCTUnwrap(screenshot.cgImage)
            let rotated = XCUIDevice.shared.orientation.isLandscape && image.width < image.height
            let orientation: CGImagePropertyOrientation = rotated
                ? (XCUIDevice.shared.orientation == .landscapeRight ? .right : .left) : .up
            let recognize = VNRecognizeTextRequest()
            recognize.recognitionLevel = .accurate
            try VNImageRequestHandler(cgImage: image, orientation: orientation).perform([recognize])
            for observation in recognize.results ?? [] {
                guard let line = observation.topCandidates(1).first,
                      let match = line.string.range(of: word, options: [.caseInsensitive, .diacriticInsensitive]),
                      let box = try line.boundingBox(for: match)?.boundingBox else { continue }
                return .init(dx: box.midX, dy: 1 - box.midY)
            }
            Thread.sleep(forTimeInterval: 0.15)
        }
        capture("Missing rendered word \(word)", app)
        XCTFail("The generated word \(word) did not become visible.")
        throw NSError(domain: "ReaderControlsUITests", code: 1)
    }
    @MainActor private func capture(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways
        add(attachment)
    }
}
