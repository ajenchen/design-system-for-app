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
        var seen: Set<String> = []
        while true {
            let next = app.buttons["next"].firstMatch
            guard next.waitForExistence(timeout: 10) else { return XCTFail("No button: \(app.debugDescription)") }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 1.2))
            let before = next.value as? String ?? "?"
            let name = before.components(separatedBy: " | ")[0]
            guard seen.insert(name).inserted else { break }
            for _ in 0..<2 {
                let start = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.75))
                let end = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.3))
                start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
            }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
            let field = app.searchFields.firstMatch
            let isBelow = field.exists && field.frame.midY > app.window.frame.midY
            // The glass of the field begins 20 above it, and the bar at the bottom of the screen has 34, on an iPad 20.
            let bar: CGFloat = UIDevice.current.userInterfaceIdiom == .pad ? 20 : 34
            let free = isBelow ? field.frame.minY - 20 : app.window.frame.maxY - bar
            let row = app.cells.containing(.staticText, identifier: "最後一列").firstMatch
            let last = row.exists ? row.frame.maxY : .infinity
            print("BELOW \(name) last \(last) free \(free) | \(before) | \(next.value as? String ?? "?")")
            if name.hasSuffix("-64") { try recorder.shoot(name) }
            if name.hasPrefix("filters") || name.hasPrefix("segments") {
                XCTAssertLessThanOrEqual(last, free + 1, "\(name): nobody can read the last row")
            }
            next.tap()
        }
        try recorder.finish()
    }
}
