import SpecRecorderTesting
import XCTest

/// People can scroll until they see the whole last row of a list, also when the list is only a little too long for the
/// screen. Below a row of controls iOS lets such a list come back as soon as they let go, with its large title:
/// `testListComesBack` has that page of iOS alone.
@MainActor
final class BelowCardsTests: XCTestCase {
    func testLastRowCanBeSeen() throws {
        continueAfterFailure = true
        try skipUnlessWanted("ioslayout-below-cards", in: "IOSLayout", devices: ["ipad", "duo", "duo-folded"])
        let app = try ScreenRecorder("ioslayout-below-cards-walk", scene: "IOSLayout/below-cards").app
        var seen: Set<String> = [], insets: [String: [Int]] = [:]
        while true {
            let next = app.buttons["next"].firstMatch
            guard next.waitForExistence(timeout: 10) else { return XCTFail("No button: \(app.debugDescription)") }
            pause(1.2)
            let before = next.value as? String ?? "?"
            let name = before.components(separatedBy: " | ")[0]
            guard seen.insert(name).inserted else { break }
            // "top, bottom, high, at, of"
            insets[name] = Array(before.split { !"-0123456789".contains($0) }.compactMap { Int($0) }.suffix(5))
            for _ in 0..<2 {
                app.flickUp()
            }
            let page = try app.standing(), window = app.window.frame
            let field = page.first(where: { $0.elementType == .searchField && $0.frame.midY > window.midY })
            // The glass of the field begins 20 above it, and the bar at the bottom of the screen has 34, on an iPad 20.
            let bar: CGFloat = UIDevice.current.userInterfaceIdiom == .pad ? 20 : 34
            let free = field.map { $0.frame.minY - 20 } ?? window.maxY - bar
            let row = page.first(where: { $0.elementType == .cell && $0.first(where: { $0.label == "最後一列" }) != nil })
            let last = row?.frame.maxY ?? .infinity
            let after = page.first(where: { $0.identifier == "next" })?.value as? String ?? "?"
            print("BELOW \(name) last \(last) free \(free) | \(before) | \(after)")
            XCTAssertLessThanOrEqual(last, free + 1, "\(name): nobody can read the last row")
            pause(0.5)
            XCTAssertEqual(next.value as? String, after, "\(name): the bar or the list still moves")
            next.tap()
        }
        XCTAssertEqual(seen.count, 12, "Not every page was looked at")
        // Beside the buttons of an iPhone Duo a large title is as high as a small one, and the list gets no more room.
        for tooLong in [30, 64] {
            let large = try XCTUnwrap(insets["filters-\(tooLong)"])
            let small = try XCTUnwrap(insets["filtersSmall-\(tooLong)"])
            XCTAssertEqual([large.count, small.count], [5, 5], "\(tooLong): \(large), \(small)")
            guard large.first == small.first else { continue }
            XCTAssertEqual(large.dropFirst().first, small.dropFirst().first, "\(tooLong) too long: room for a large title that is small")
        }
    }
}
