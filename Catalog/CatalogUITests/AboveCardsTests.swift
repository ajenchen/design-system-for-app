import SpecRecorderTesting
import XCTest

/// What a list keeps free above its first group below a row of controls of ours, from the first frame that people see,
/// and while the first group loses its title.
@MainActor
final class AboveCardsTests: XCTestCase {
    func testAboveCards() throws {
        continueAfterFailure = true
        let isWanted = try ScreenRecorder.isWanted(
            "ioslayout-above-cards", in: "IOSLayout", devices: ["ipad", "duo", "duo-folded"]
        )
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("ioslayout-above-cards-walk", scene: "IOSLayout/above-cards")
        let app = recorder.app
        var seen: Set<String> = []
        while true {
            let next = app.buttons["next"].firstMatch
            guard next.waitForExistence(timeout: 10) else { return XCTFail("No button: \(app.debugDescription)") }
            let name = next.value as? String ?? "?"
            guard seen.insert(name).inserted else { break }
            if name.hasSuffix("pushed") { app.buttons["打開"].firstMatch.tap() }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
            tell(name, app)
            // From the first frame on. The first one of a sheet is still below the screen, where nobody sees it.
            let first = distances("first", in: app), wanted = name.contains("plain") ? 25 : 0
            XCTAssertEqual(name.hasSuffix("sheet") ? first.suffix(1) : first, [wanted], name)
            let sides = distances("side", in: app)
            XCTAssertEqual(sides.count, 1, "\(name): \(sides)")
            try recorder.shoot(name)
            if name.contains("changing") {
                app.buttons["拿掉標題"].firstMatch.tap()
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
                tell("\(name) without title", app)
                try recorder.shoot("\(name)-changed")
                let cards = distances("card", in: app)
                XCTAssertEqual(cards.last, 25, name)
                XCTAssertGreaterThanOrEqual(cards.min() ?? 0, 25, "\(name): \(cards)")
            }
            if name.hasSuffix("plain-first") {
                // Slowly, so that a large title is seen on its way to a small one.
                for step in 1...4 {
                    let start = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                    let end = start.withOffset(CGVector(dx: 0, dy: -30))
                    start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.4)
                    tell("\(name) dragged \(step)", app)
                }
                try recorder.shoot("\(name)-scrolled")
            }
            next.tap()
        }
        try recorder.finish()
    }

    /// The distances from the lower edge of the bar that the page has shown, in their order.
    private func distances(_ what: String, in app: XCUIApplication) -> [Int] {
        let words = app.otherElements["probe"].firstMatch.label.components(separatedBy: " | ")
        let said = words.first { $0.hasPrefix(what) } ?? ""
        return said.dropFirst(what.count).split(whereSeparator: { !"-0123456789".contains($0) }).compactMap { Int($0) }
    }

    /// The control, and every cell of the list below it until the fourth.
    private func tell(_ name: String, _ app: XCUIApplication) {
        let control = app.buttons["可借用"].firstMatch.frame
        var cells: [CGRect] = []
        var texts: [String] = []
        func look(at element: any XCUIElementSnapshot, isInside: Bool) {
            if element.elementType == .cell { cells.append(element.frame) }
            let isHere = isInside || element.elementType == .collectionView
            if isHere, element.elementType == .staticText { texts.append("\(element.label) \(element.frame)") }
            element.children.forEach { look(at: $0, isInside: isHere) }
        }
        if let window = try? app.snapshot() { look(at: window, isInside: false) }
        let bar = app.navigationBars["器材借用"].firstMatch
        print("ABOVE \(name) control \(control) bar \(bar.exists ? "\(bar.frame)" : "none")")
        print("ABOVE \(name) cells \(cells.sorted { $0.minY < $1.minY }.prefix(6)) texts \(texts.prefix(5))")
        let probe = app.otherElements["probe"].firstMatch
        print("ABOVE \(name) probe \(probe.exists ? probe.label : "none")")
    }
}
