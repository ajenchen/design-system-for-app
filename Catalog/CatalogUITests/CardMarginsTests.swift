import SpecRecorderTesting
import XCTest

/// A list with a bar has its rows where iOS puts those of the same list without one, on every device, upright and turned.
/// iOS moves them to the edge on each side where something takes room: `iosfaults-list-beside-sidebar`. With something
/// beside it on the same page the list begins later, and its rows as far behind its beginning as before.
@MainActor
final class CardMarginsTests: XCTestCase {
    func testABarDoesNotMoveTheCards() throws {
        continueAfterFailure = true
        let isWanted = try ScreenRecorder.isWanted(
            "layout-card-margins", in: "Layout", devices: ["ipad", "duo", "duo-folded"]
        )
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("layout-card-margins-walk", scene: "Layout/card-margins"), app = recorder.app
        defer { XCUIDevice.shared.orientation = .portrait }
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            let name = orientation == .portrait ? "upright" : "turned"
            turn(app, to: orientation)
            var alone: [String: CGRect] = [:], seen: Set<String> = []
            while true {
                let next = app.buttons["next"].firstMatch
                guard next.waitForExistence(timeout: 10) else { return XCTFail("No button: \(app.debugDescription)") }
                let kind = next.value as? String ?? "?"
                guard seen.insert(kind).inserted else { break }
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
                let rows = try places(in: app)
                print("SIDES \(name) \(kind) \(app.window.frame.size) \(rows)")
                try recorder.shoot("\(name)-\(kind)")
                if !kind.contains("With") { alone = rows }
                if kind.hasPrefix("plain") {
                    XCTAssertLessThan(rows["投影機"]?.width ?? .infinity, app.window.frame.width, "\(name), \(kind): no line")
                }
                let beside: CGFloat = kind.hasSuffix("WithNeighbour") ? 120 : 0
                for thing in ["投影機", "延長線"] {
                    let ours = try XCTUnwrap(rows[thing], "\(name), \(kind), \(thing)")
                    let ios = try XCTUnwrap(alone[thing], "\(name), \(kind), \(thing): without a bar")
                    XCTAssertEqual(ours.minX, ios.minX + beside, accuracy: 0.5, "\(name), \(kind), \(thing): left")
                    XCTAssertEqual(ours.maxX, ios.maxX, accuracy: 0.5, "\(name), \(kind), \(thing): right")
                    // A bar moves the rows of its own page down, and nothing in a sheet that is opened from there.
                    guard kind.hasPrefix("sheet") else { continue }
                    XCTAssertEqual(ours.minY, ios.minY, accuracy: 0.5, "\(name), \(kind), \(thing): top")
                }
                next.tap()
                // A sheet that closes still has the button of before.
                let isNext = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", kind), object: next)
                _ = XCTWaiter.wait(for: [isNext], timeout: 10)
            }
        }
        try recorder.finish()
    }

    /// The row that holds each word. Without a card a row is always as wide as the screen, so its sides are those of the
    /// line below it, which begins and ends with its words.
    private func places(in app: XCUIApplication) throws -> [String: CGRect] {
        var found: [String: CGRect] = [:], lines: [CGRect] = []
        func look(at one: any XCUIElementSnapshot, in cell: CGRect?) {
            let row = one.elementType == .cell ? one.frame : cell
            if one.elementType == .staticText, let row { found[one.label] = row }
            if one.elementType == .other, one.frame.height <= 1, one.frame.width > 100 { lines.append(one.frame) }
            one.children.forEach { look(at: $0, in: row) }
        }
        look(at: try app.snapshot(), in: nil)
        return found.mapValues { row in
            guard let line = lines.first(where: { $0.midY > row.minY + 1 && $0.midY <= row.maxY }) else { return row }
            return CGRect(x: line.minX, y: row.minY, width: line.width, height: row.height)
        }
    }

    /// An open iPhone Duo is wide when it is held upright, so what counts is that the screen changes.
    private func turn(_ app: XCUIApplication, to orientation: UIDeviceOrientation) {
        let before = app.window.frame.size
        XCUIDevice.shared.orientation = orientation
        for _ in 0..<30 where app.window.frame.size == before { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) }
    }
}
