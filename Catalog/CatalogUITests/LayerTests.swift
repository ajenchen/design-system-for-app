import SpecRecorderTesting
import XCTest

/// What nobody sees moves nothing: the pages `Layers` show a part of iOS alone, and below it the same
/// part with what the library puts around, behind or over it.
@MainActor
final class LayerTests: XCTestCase {
    private struct Thing {
        let kind: XCUIElement.ElementType
        let name: String
        let frame: CGRect
    }

    private func open(_ example: String) throws -> ScreenRecorder {
        continueAfterFailure = true
        let isWanted = try ScreenRecorder.isWanted("layout-\(example)", in: "Layout")
        try XCTSkipUnless(isWanted, "This run does not record it")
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
            let (without, with) = (things(in: page, "without"), things(in: page, "with"))
            XCTAssertGreaterThanOrEqual(without.count, count, "\(size): everything is on the page")
            var moved: CGFloat = 0
            for one in without {
                guard let other = with.first(where: { $0.name == one.name }) else {
                    XCTFail("\(size), \(one.name): gone")
                    continue
                }
                let down = other.frame.midY - one.frame.midY, across = other.frame.midX - one.frame.midX
                print("LAYER \(example) \(size) \(one.name) \(one.frame) \(other.frame)")
                // What stands below something that moved is not at fault as well.
                // iOS puts each line on a whole pixel, and a text above has two of them.
                XCTAssertEqual(down, moved, accuracy: 0.7, "\(size), \(one.name): down")
                if abs(down - moved) > 0.7 { moved = down }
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
                // gives both of them numbers that differ far behind the point.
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

    private func isSame(_ one: CGRect, _ other: CGRect) -> Bool {
        one.insetBy(dx: -0.1, dy: -0.1).contains(other) && other.insetBy(dx: -0.1, dy: -0.1).contains(one)
    }

    private func find(_ name: String, in one: any XCUIElementSnapshot) -> (any XCUIElementSnapshot)? {
        one.identifier == name ? one : one.children.lazy.compactMap { self.find(name, in: $0) }.first
    }
}
