import SpecRecorderTesting
import XCTest

/// What a list keeps free above its first group below a row of controls of ours, from the first frame that people see,
/// and while the first group loses its title.
@MainActor
final class AboveCardsTests: XCTestCase {
    func testAboveCards() throws {
        continueAfterFailure = true
        try skipUnlessWanted("ioslayout-above-cards", in: "IOSLayout", devices: ["ipad", "duo", "duo-folded"])
        let app = try ScreenRecorder("ioslayout-above-cards-walk", scene: "IOSLayout/above-cards").app
        var seen: Set<String> = []
        while true {
            var page = try app.standing()
            let next = try XCTUnwrap(page.first(where: { $0.identifier == "next" }), "No button: \(app.debugDescription)")
            let name = next.value as? String ?? "?"
            guard seen.insert(name).inserted else { break }
            if name.hasSuffix("pushed") {
                app.buttons["打開"].firstMatch.tap()
                page = try app.standing()
            }
            let says = try said(name, in: page)
            // From the first frame on. The first one of a sheet is still below the screen, where nobody sees it.
            let first = distances("first", in: says), wanted = name.contains("plain") ? 25 : 0
            XCTAssertEqual(name.hasSuffix("sheet") ? first.suffix(1) : first, [wanted], name)
            let sides = distances("side", in: says)
            XCTAssertEqual(sides.count, 1, "\(name): \(sides)")
            if name.contains("changing") {
                app.buttons["拿掉標題"].firstMatch.tap()
                let cards = distances("card", in: try said("\(name) without title", in: app.standing()))
                XCTAssertEqual(cards.last, 25, name)
                XCTAssertGreaterThanOrEqual(cards.min() ?? 0, 25, "\(name): \(cards)")
            }
            app.buttons["next"].firstMatch.tap()
        }
        XCTAssertEqual(seen.count, 14, "Not every page was looked at")
    }

    /// What the page tells about its list, also for somebody who reads why it is wrong.
    private func said(_ name: String, in page: any XCUIElementSnapshot) throws -> String {
        let probe = page.first(where: { $0.identifier == "probe" })
        let says = try XCTUnwrap(probe, "\(name): nothing tells where the list stands").label
        print("ABOVE \(name) \(says)")
        return says
    }

    /// The distances from the lower edge of the bar that the page has shown, in their order.
    private func distances(_ what: String, in says: String) -> [Int] {
        let words = says.components(separatedBy: " | ")
        let said = words.first { $0.hasPrefix(what) } ?? ""
        return said.dropFirst(what.count).split(whereSeparator: { !"-0123456789".contains($0) }).compactMap { Int($0) }
    }
}
