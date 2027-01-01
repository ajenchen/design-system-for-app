import SpecRecorderTesting
import XCTest

/// On an iPhone Duo iOS puts the clock and its buttons into a column beside the cards. What scrolls sideways ends where
/// the cards end, or that column would cover it: Layout.spec.md 「左右邊距」.
///
///     Record now: filterbar-editor-duo-folded,layout-margins-duo-folded on duo-folded
///     Record now: layout-margins-duo on duo
///     Record now: layout-margins on iphone
///     Record now: layout-margins-ipad on ipad
@MainActor
final class RowBesideBarsTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testFiltersEndBeforeTheClock() throws {
        try check("FilterBar", "editor", on: ["duo-folded"], row: "可借用") { app in
            app.cells.firstMatch.frame.maxX
        }
    }

    func testPicturesEndBeforeTheClock() throws {
        // Its text is as far from the edge of the box on the right as on the left.
        try check("Layout", "margins", on: ["duo", "duo-folded"], row: "三腳架") { app in
            let text = app.staticTexts["準時歸還、4次"].firstMatch.frame
            return text.maxX + text.minX - app.otherElements["三腳架"].firstMatch.frame.minX
        }
    }

    func testPicturesScrollToTheEdge() throws {
        let isWanted = try ScreenRecorder.isWanted("layout-margins", in: "Layout", devices: ["ipad"])
        try XCTSkipUnless(isWanted, "This run does not record it")
        let app = try ScreenRecorder("layout-margins-to-edge", scene: "Layout/margins").app
        let rows = app.scrollViews.containing(NSPredicate(format: "label == %@", "三腳架"))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 20), app.debugDescription)
        let row = try XCTUnwrap(rows.allElementsBoundByIndex.last).frame, screen = app.window.frame
        XCTAssertEqual(row.minX, screen.minX, accuracy: 1)
        XCTAssertEqual(row.maxX, screen.maxX, accuracy: 1)
    }

    /// - Parameter edge: Where what stands on the page ends, beside the column.
    private func check(
        _ component: String, _ example: String, on devices: [String], row first: String,
        edge: (XCUIApplication) -> CGFloat
    ) throws {
        let name = "\(component.lowercased())-\(example)"
        let isWanted = try ScreenRecorder.isWanted(name, in: component, devices: devices, iphone: false)
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("\(name)-beside-clock", scene: "\(component)/\(example)"), app = recorder.app
        for look in [ScreenRecorder.Look.standard, .largest] {
            if look == .largest { try recorder.restart(.largest) }
            // The page around it can scroll too, and comes first.
            let rows = app.scrollViews.containing(NSPredicate(format: "label == %@", first))
            XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 20), app.debugDescription)
            let row = try XCTUnwrap(rows.allElementsBoundByIndex.last).frame, side = edge(app)
            print("ROW \(name) \(look): \(row), the page ends at \(side)")
            XCTAssertEqual(row.maxX, side, accuracy: 1, "\(name), \(look)")
        }
    }
}
