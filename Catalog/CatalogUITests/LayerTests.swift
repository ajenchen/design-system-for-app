import SpecRecorderTesting
import XCTest

/// What nobody sees moves nothing: the pages `Layers` show a part of iOS alone, and below it the same
/// part with what the library puts around, behind or over it.
@MainActor
final class LayerTests: XCTestCase {
    private struct Thing {
        let kind: XCUIElement.ElementType
        let name: String
        var frame: CGRect
    }

    private func open(_ example: String) throws -> ScreenRecorder {
        continueAfterFailure = true
        try skipUnlessWanted("layout-\(example)", in: "Layout")
        return try ScreenRecorder("layout-\(example)-measured", scene: "Layout/\(example)")
    }

    func testNothingMovesForWhatIsBehind() throws { try compare("layers-behind", most: 18) }

    func testNothingMovesForWhatIsAround() throws { try compare("layers-around", most: 25) }

    func testNothingMovesForATouch() throws { try compare("layers-touch", most: 14) }

    /// With the twelve sizes of text, and at last with the largest as the phone itself says it.
    private func compare(_ example: String, most count: Int) throws {
        let recorder = try open(example), app = recorder.app
        let next = app.buttons["下一個字級"].firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 10))
        for step in 0...13 {
            let size = step == 13 ? "largest of the phone" : "step \(step)"
            let page = try app.snapshot()
            let without = onWholePoints(things(in: page, "without")), with = onWholePoints(things(in: page, "with"))
            XCTAssertGreaterThanOrEqual(without.count, count, "\(size): everything is on the page")
            var moved: CGFloat = 0
            for one in without {
                guard let other = with.first(where: { $0.name == one.name }) else {
                    XCTFail("\(size), \(one.name): gone")
                    continue
                }
                let down = other.frame.midY - one.frame.midY, across = other.frame.midX - one.frame.midX
                print("LAYER \(example) \(size) \(one.name) \(one.frame) \(other.frame)")
                // What stands below something that moved is not at fault as well. iOS puts each thing on a whole pixel.
                XCTAssertEqual(down, moved, accuracy: 0.5, "\(size), \(one.name): down")
                if abs(down - moved) > 0.5 { moved = down }
                XCTAssertEqual(across, 0, accuracy: 0.5, "\(size), \(one.name): across")
                guard one.kind == .staticText else { continue }
                XCTAssertEqual(other.frame.width, one.frame.width, accuracy: 0.5, "\(size), \(one.name): width")
                XCTAssertEqual(other.frame.height, one.frame.height, accuracy: 0.5, "\(size), \(one.name): height")
            }
            if step == 12 { try recorder.restart(.largest) } else { next.tap() }
            _ = next.waitForExistence(timeout: 10)
        }
    }

    /// Everything with a name in one half of the page, from top to bottom, counted from the corner of that half.
    private func things(in page: any XCUIElementSnapshot, _ column: String) -> [Thing] {
        guard let column = find(column, in: page) else { return [] }
        let corner = column.frame.origin
        var found: [Thing] = []
        func look(_ one: any XCUIElementSnapshot, in button: (any XCUIElementSnapshot)?) {
            let kinds: [XCUIElement.ElementType] = [.staticText, .button, .textField, .textView, .switch, .popUpButton]
            let words = [one.label, one.value as? String ?? ""].first { !$0.isEmpty }
            if kinds.contains(one.elementType), let words, !found.contains(where: { $0.name == words }) {
                // The words of a button that are as large as the button are its name, and no text that somebody sees. iOS
                // puts each of them on whole pixels by itself.
                let isName = button.map { isSame($0.frame, one.frame) } ?? false
                found.append(Thing(
                    kind: isName ? .button : one.elementType, name: words,
                    frame: one.frame.offsetBy(dx: -corner.x, dy: -corner.y)
                ))
            }
            let isButton = one.elementType == .button || one.elementType == .popUpButton
            one.children.forEach { look($0, in: isButton ? one : button) }
        }
        look(column, in: nil)
        return found.sorted { ($0.frame.midY, $0.frame.midX) < ($1.frame.midY, $1.frame.midX) }
    }

    /// iOS makes a field either as high as its lines or rounds that up to a whole point, also where nothing of ours is:
    /// at the first accessibility size the two lines of 「備註」 are 68.33 high and those of 「留言」 69. So each field counts
    /// with the whole point, and what is below it as much further down.
    private func onWholePoints(_ things: [Thing]) -> [Thing] {
        var added: CGFloat = 0
        return things.map { one in
            var thing = one
            thing.frame.origin.y += added
            guard one.kind == .textField || one.kind == .textView else { return thing }
            // A hundredth more than a whole point is the noise of the numbers.
            let height = (one.frame.height - 0.01).rounded(.up)
            thing.frame.size.height = height
            added += height - one.frame.height
            return thing
        }
    }

    private func isSame(_ one: CGRect, _ other: CGRect) -> Bool {
        one.insetBy(dx: -0.5, dy: -0.5).contains(other) && other.insetBy(dx: -0.5, dy: -0.5).contains(one)
    }

    private func find(_ name: String, in one: any XCUIElementSnapshot) -> (any XCUIElementSnapshot)? {
        one.identifier == name ? one : one.children.lazy.compactMap { self.find(name, in: $0) }.first
    }
}
