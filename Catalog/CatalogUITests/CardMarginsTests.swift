import SpecRecorderTesting
import XCTest

/// A list with a bar has its rows where iOS puts those of the same list without one, on every device, upright and turned.
/// iOS moves them to the edge on each side where something takes room: `iosfaults-list-beside-sidebar`.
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
            var alone: [String: ClosedRange<CGFloat>] = [:]
            for _ in 0..<7 {
                let next = app.buttons["next"].firstMatch
                guard next.waitForExistence(timeout: 10) else { return XCTFail("No button: \(app.debugDescription)") }
                let kind = next.value as? String ?? "?"
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
                let rows = try places(in: app)
                print("SIDES \(name) \(kind) \(app.frame.size) \(rows)")
                try recorder.shoot("\(name)-\(kind)")
                if !kind.contains("With") { alone = rows }
                for thing in ["投影機", "延長線"] {
                    let ours = try XCTUnwrap(rows[thing], "\(name), \(kind), \(thing)")
                    let ios = try XCTUnwrap(alone[thing], "\(name), \(kind), \(thing): without a bar")
                    XCTAssertEqual(ours.lowerBound, ios.lowerBound, accuracy: 0.5, "\(name), \(kind), \(thing): left")
                    XCTAssertEqual(ours.upperBound, ios.upperBound, accuracy: 0.5, "\(name), \(kind), \(thing): right")
                }
                next.tap()
            }
        }
        try recorder.finish()
    }

    /// The left and the right side of the row that holds each word.
    private func places(in app: XCUIApplication) throws -> [String: ClosedRange<CGFloat>] {
        var found: [String: ClosedRange<CGFloat>] = [:]
        func look(at one: any XCUIElementSnapshot, in cell: CGRect?) {
            let row = one.elementType == .cell ? one.frame : cell
            if one.elementType == .staticText, let row { found[one.label] = row.minX...row.maxX }
            one.children.forEach { look(at: $0, in: row) }
        }
        look(at: try app.snapshot(), in: nil)
        return found
    }

    /// An open iPhone Duo is wide when it is held upright, so what counts is that the screen changes.
    private func turn(_ app: XCUIApplication, to orientation: UIDeviceOrientation) {
        let before = app.frame.size
        XCUIDevice.shared.orientation = orientation
        for _ in 0..<30 where app.frame.size == before { RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1)) }
    }
}
