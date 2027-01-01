import SpecRecorderTesting
import XCTest

/// People can scroll until they see the whole last row of a list, also when the list is only a little too long for the
/// screen. Below a row of controls iOS lets such a list come back as soon as they let go, with its large title.
@MainActor
final class BelowCardsTests: XCTestCase {
    func testLastRowCanBeSeen() throws {
        continueAfterFailure = true
        let isWanted = try ScreenRecorder.isWanted(
            "ioslayout-below-cards", in: "IOSLayout", devices: ["ipad", "duo", "duo-folded"]
        )
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("ioslayout-below-cards-walk", scene: "IOSLayout/below-cards")
        let app = recorder.app
        var seen: Set<String> = [], hasScrolled = false
        while true {
            let next = app.buttons["next"].firstMatch
            guard next.waitForExistence(timeout: 10) else { return XCTFail("No button: \(app.debugDescription)") }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.2))
            let before = next.value as? String ?? "?"
            let name = before.components(separatedBy: " | ")[0]
            guard seen.insert(name).inserted else { break }
            for _ in 0..<2 {
                app.place(0.25, 0.75).press(
                    forDuration: 0.05, thenDragTo: app.place(0.25, 0.3), withVelocity: .fast, thenHoldForDuration: 0
                )
            }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
            let field = app.searchFields.firstMatch
            let isBelow = field.exists && field.frame.midY > recorder.screen.midY
            // The glass of the field begins 20 above it, and the bar at the bottom of the screen has 34, on an iPad 20.
            let bar: CGFloat = UIDevice.current.userInterfaceIdiom == .pad ? 20 : 34
            let free = isBelow ? field.frame.minY - 20 : recorder.screen.maxY - bar
            let row = app.cells.containing(.staticText, identifier: "最後一列").firstMatch
            let last = row.exists ? row.frame.maxY : .infinity
            let after = next.value as? String ?? "?"
            hasScrolled = hasScrolled || after != before
            print("BELOW \(name) last \(last) free \(free) | \(before) | \(after)")
            if name.hasSuffix("-64") { try recorder.shoot(name) }
            if name.hasPrefix("filters") || name.hasPrefix("segments") {
                XCTAssertLessThanOrEqual(last, free + 1, "\(name): nobody can read the last row")
            }
            next.tap()
        }
        // Otherwise the finger has come down beside the lists, and everything above says nothing.
        XCTAssertTrue(hasScrolled, "No list has scrolled")
        try recorder.finish()
    }
}
