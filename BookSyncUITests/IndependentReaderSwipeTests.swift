import UIKit
import XCTest

final class IndependentReaderSwipeTests: XCTestCase {
    @MainActor
    func testSwipeBackAndReadRestoresRenderedPage() throws {
        #if targetEnvironment(simulator)
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "local.booksync.BookSync")
        app.launch()
        let row = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "BookSync Source Mapping EPUB 3,")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), "Fixture setup requires the generated SourceMapping3 and AudioPulses pair.")
        row.tap()
        let read = app.buttons["Read"]
        XCTAssertTrue(read.waitForExistence(timeout: 8), "The generated pair did not open.")
        read.tap()

        // Rewind the retained pair with ordinary controls. The generated book
        // fits well within this bound on the scheme's iPhone simulator.
        var first = try renderedPage(in: app, phase: "Initial reader readiness")
        for _ in 0..<24 {
            app.buttons["Previous"].tap()
            let previous = try renderedPage(in: app, phase: "Rewinding the generated book")
            if distance(first, previous) < 25 { break }
            first = previous
        }
        XCTAssertTrue(isFirstFixturePassage(first), "Fixture rewind did not reach the generated opening passage.")
        app.buttons["Previous"].tap()
        _ = try renderedPage(in: app, phase: "Previous at the first page", matching: first)

        let left = app.coordinate(withNormalizedOffset: .init(dx: 0.18, dy: 0.53))
        let right = app.coordinate(withNormalizedOffset: .init(dx: 0.83, dy: 0.53))
        right.press(forDuration: 0.04, thenDragTo: left, withVelocity: .fast, thenHoldForDuration: 0)
        let moved = try renderedPage(in: app, phase: "Forward swipe movement", changedFrom: first)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(read.waitForExistence(timeout: 8), "Forward swipe Back did not reach Book Details.")
        read.tap()
        _ = try renderedPage(in: app, phase: "Forward swipe restoration", matching: moved)

        // Swiping back removes the restored heading's yellow highlight.
        // Compare text ink across every row of the opening, allowing for
        // that background and fractional horizontal page alignment.
        let openingInk = textRows(first)
        let separation = rowDifference(openingInk, textRows(moved))
        XCTAssertGreaterThan(separation, 1000, "The opening and numbered page must have distinct text rows.")
        func isOpening(_ page: [UInt8]) -> Bool {
            isFirstFixturePassage(page) && rowDifference(openingInk, textRows(page)) < separation / 4
        }
        left.press(forDuration: 0.04, thenDragTo: right, withVelocity: .fast, thenHoldForDuration: 0)
        _ = try renderedPage(in: app, phase: "Backward swipe movement", changedFrom: moved, accepting: isOpening)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(read.waitForExistence(timeout: 8), "Backward swipe Back did not reach Book Details.")
        read.tap()
        _ = try renderedPage(in: app, phase: "Backward swipe restoration", changedFrom: moved, accepting: isOpening)
        #else
        throw XCTSkip("This test requires the generated-fixture simulator.")
        #endif
    }

    // The central text area excludes navigation chrome, the clock and page controls.
    // Require rendered ink and consecutive stable samples to reject loading spinners
    // and pages in flight. Pixel coordinates are solely a same-layout test oracle.
    @MainActor
    private func renderedPage(in app: XCUIApplication, phase: String, changedFrom initial: [UInt8]? = nil,
                              matching expected: [UInt8]? = nil, accepting: ([UInt8]) -> Bool = { _ in true }) throws -> [UInt8] {
        XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 8), "\(phase): reader controls unavailable")
        let deadline = Date().addingTimeInterval(10)
        var previous: [UInt8]?
        while Date() < deadline {
            let image = try XCTUnwrap(app.screenshot().image.cgImage)
            let crop = try XCTUnwrap(image.cropping(to: CGRect(x: image.width / 10, y: image.height / 4,
                                                               width: image.width * 8 / 10, height: image.height / 2)))
            let width = 192, height = 256
            let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                                  bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                                                  bitmapInfo: CGImageAlphaInfo.none.rawValue))
            context.draw(crop, in: CGRect(x: 0, y: 0, width: width, height: height))
            let bytes = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
            let page = Array(UnsafeBufferPointer(start: bytes, count: width * height))
            let hasText = page.filter { $0 < 210 }.count > 800 && page.filter { $0 > 100 }.count > 800
            if hasText, let previous, distance(page, previous) < 25,
               initial.map({ distance($0, page) > 1000 }) ?? true,
               expected.map({ distance($0, page) < 200 }) ?? true, accepting(page) {
                return page
            }
            previous = page
            Thread.sleep(forTimeInterval: 0.2)
        }
        XCTFail("\(phase): generated text did not reach its expected stable rendered page.")
        return previous ?? []
    }

    // The fixture starts with several short lines ("One", "two.", "Before
    // after.", "First. Second."). Its successive numbered paragraphs have
    // long lines. This distinguishes the opening from the repeated prose.
    private func isFirstFixturePassage(_ page: [UInt8]) -> Bool {
        let width = 192
        var left = width, right = -1, shortLines = 0
        for start in stride(from: 0, to: page.count, by: width) {
            let ink = (0..<width).filter { page[start + $0] < 185 }
            if let first = ink.first, let last = ink.last {
                left = min(left, first); right = max(right, last)
            } else if right >= left {
                if right - left + 1 < width / 3 { shortLines += 1 }
                left = width; right = -1
            }
        }
        return shortLines >= 3
    }

    private func textRows(_ page: [UInt8]) -> [Int] {
        stride(from: 0, to: page.count, by: 192).map { start in
            page[start..<(start + 192)].filter { $0 < 145 }.count
        }
    }

    private func rowDifference(_ a: [Int], _ b: [Int]) -> Int {
        zip(a, b).reduce(0) { $0 + abs($1.0 - $1.1) }
    }

    private func distance(_ a: [UInt8], _ b: [UInt8]) -> Int {
        zip(a, b).filter { abs(Int($0.0) - Int($0.1)) > 20 }.count
    }
}
