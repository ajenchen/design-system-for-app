import SpecRecorderTesting
import XCTest

/// A list with a bar has its rows where iOS puts those of the same list without one, on every device, upright and turned.
/// iOS moves them to the edge on each side where something takes room: `iosfaults-list-beside-sidebar`. With something
/// beside it on the same page the list begins later, and its rows as far behind its beginning as before. The same holds
/// for a page that is no list. And what stands in a bar above the cards begins where they begin.
@MainActor
final class CardMarginsTests: XCTestCase {
    func testABarDoesNotMoveTheCards() throws {
        continueAfterFailure = true
        try skipUnlessWanted("layout-card-margins", in: "Layout", devices: ["ipad", "duo", "duo-folded"])
        let recorder = try ScreenRecorder("layout-card-margins-walk", scene: "Layout/card-margins"), app = recorder.app
        // `page-margin-left`
        let margin: CGFloat = ProcessInfo.processInfo.environment["RECORDING_DEVICE"] ?? "iphone" == "iphone" ? 16 : 20
        defer { XCUIDevice.shared.orientation = .portrait }
        for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
            let name = orientation == .portrait ? "upright" : "turned"
            turn(app, to: orientation)
            let wide = app.window.frame.width
            var alone: [String: CGRect] = [:], seen: Set<String> = []
            while true {
                let page = try app.standing()
                let next = try XCTUnwrap(page.first(where: { $0.identifier == "next" }), "No button: \(app.debugDescription)")
                let kind = next.value as? String ?? "?"
                guard seen.insert(kind).inserted else { break }
                let rows = places(in: page)
                print("SIDES \(name) \(kind) \(wide) \(rows)")
                // `composer-sideways-bottom`, the only one that somebody measures.
                if orientation == .landscapeLeft, kind == "cardsWithField" { try recorder.shoot("turned-cardsWithField") }
                if !kind.contains("With") { alone = rows }
                if kind.hasPrefix("plain") {
                    XCTAssertLessThan(rows["投影機"]?.width ?? .infinity, wide, "\(name), \(kind): no line")
                }
                if kind.hasPrefix("cardsWithSegments") {
                    let cards = try XCTUnwrap(rows["投影機"], "\(name), \(kind)")
                    let bar = try XCTUnwrap(
                        page.first(where: { $0.elementType == .segmentedControl }), "\(name), \(kind): no segments"
                    ).frame
                    XCTAssertEqual(bar.minX, cards.minX, accuracy: 0.5, "\(name), \(kind): left of the segments")
                    XCTAssertEqual(bar.maxX, cards.maxX, accuracy: 0.5, "\(name), \(kind): right of the segments")
                } else if kind.hasPrefix("cardsWithFilters") {
                    let cards = try XCTUnwrap(rows["投影機"], "\(name), \(kind)")
                    let filter = try XCTUnwrap(
                        page.first(where: { $0.elementType == .switch && $0.label == "可借用" }), "\(name), \(kind): no filter"
                    ).frame
                    XCTAssertEqual(filter.minX, cards.minX, accuracy: 0.5, "\(name), \(kind): the first filter")
                }
                for thing in ["投影機", "延長線"] {
                    let ours = try XCTUnwrap(rows[thing], "\(name), \(kind), \(thing)")
                    let ios = try XCTUnwrap(alone[thing], "\(name), \(kind), \(thing): without a bar")
                    // Beside another thing the margin of a page, also where a page has none because its clock stands there.
                    let isBeside = kind.hasSuffix("WithNeighbour")
                    let beside = page.first(where: { $0.label == "旁邊" })
                    let left = try isBeside ? XCTUnwrap(beside, "\(name), \(kind)").frame.maxX + margin : ios.minX
                    XCTAssertEqual(ours.minX, left, accuracy: 0.5, "\(name), \(kind), \(thing): left")
                    XCTAssertEqual(ours.maxX, ios.maxX, accuracy: 0.5, "\(name), \(kind), \(thing): right")
                    // A bar moves the rows of its own page down, and nothing in a sheet that is opened from there.
                    guard kind.hasPrefix("sheet") else { continue }
                    XCTAssertEqual(ours.minY, ios.minY, accuracy: 0.5, "\(name), \(kind), \(thing): top")
                }
                let button = app.buttons["next"].firstMatch
                button.tap()
                // A sheet that closes still has the button of before.
                let isNext = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", kind), object: button)
                _ = XCTWaiter.wait(for: [isNext], timeout: 10)
            }
            XCTAssertEqual(seen.count, 17, "\(name): not every kind was looked at")
        }
        try recorder.finish()
    }

    /// The row that holds each word. Without a card a row is always as wide as the screen, so its sides are those of the
    /// line below it, which begins and ends with its words.
    private func places(in page: any XCUIElementSnapshot) -> [String: CGRect] {
        var found: [String: CGRect] = [:], lines: [CGRect] = []
        func look(at one: any XCUIElementSnapshot, in cell: CGRect?) {
            let row = one.elementType == .cell ? one.frame : cell
            if one.elementType == .staticText { found[one.label] = row ?? one.frame }
            if one.elementType == .other, one.frame.height <= 1, one.frame.width > 100 { lines.append(one.frame) }
            one.children.forEach { look(at: $0, in: row) }
        }
        look(at: page, in: nil)
        return found.mapValues { row in
            guard let line = lines.first(where: { $0.midY > row.minY + 1 && $0.midY <= row.maxY }) else { return row }
            return CGRect(x: line.minX, y: row.minY, width: line.width, height: row.height)
        }
    }

    /// An open iPhone Duo is wide when it is held upright, so what counts is that the screen changes.
    private func turn(_ app: XCUIApplication, to orientation: UIDeviceOrientation) {
        let before = app.window.frame.size
        XCUIDevice.shared.orientation = orientation
        for _ in 0..<30 where app.window.frame.size == before { pause(0.1) }
    }
}
