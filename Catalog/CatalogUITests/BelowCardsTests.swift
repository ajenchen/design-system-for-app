import SpecRecorderTesting
import XCTest

/// People can scroll until the last row of a list stands above the search field, whatever is fixed above the list, and
/// whether the list is a little too long for the screen or much.
@MainActor
final class BelowCardsTests: XCTestCase {
    func testLastRowComesOutFromBehindTheSearchField() throws {
        continueAfterFailure = true
        let isWanted = try ScreenRecorder.isWanted(
            "ioslayout-below-cards", in: "IOSLayout", devices: ["ipad", "duo", "duo-folded"]
        )
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("ioslayout-below-cards-walk", scene: "IOSLayout/below-cards")
        let app = recorder.app
        var seen: Set<String> = []
        while true {
            let next = app.buttons["next"].firstMatch
            guard next.waitForExistence(timeout: 10) else { return XCTFail("No button: \(app.debugDescription)") }
            let name = said(by: next).components(separatedBy: " | ")[0]
            guard seen.insert(name).inserted else { break }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.5))
            let (before, first) = (end(in: app), said(by: next))
            for _ in 0..<2 { app.swipeUp(velocity: .fast) }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
            let after = end(in: app)
            let field = app.searchFields.firstMatch
            let search = field.exists && field.frame.midY > app.frame.midY ? field.frame.minY : app.frame.maxY
            print("BELOW \(name) before \(before) after \(after) search \(search) | \(first) | \(said(by: next))")
            if after > search || name.hasSuffix("-40") { try recorder.shoot(name) }
            if name.hasPrefix("filters") || name.hasPrefix("segments") {
                XCTAssertLessThanOrEqual(after, search, "\(name): the last row stays behind the search field")
            }
            next.tap()
        }
        try recorder.finish()
    }

    private func said(by next: XCUIElement) -> String { next.value as? String ?? "?" }

    /// The lower edge of the last row. A list does not make a row that is far below the screen.
    private func end(in app: XCUIApplication) -> CGFloat {
        let row = app.cells.containing(.staticText, identifier: "最後一列").firstMatch
        return row.exists ? row.frame.maxY : .infinity
    }
}
