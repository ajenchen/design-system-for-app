import AppDesignSystem
import SwiftUI
import XCTest

/// A switch and an open group put one thing in a set or take it out: Toggle.spec.md.
@MainActor
final class SetBindingTests: XCTestCase {
    private final class Days { var chosen: Set = ["星期三"] }

    func testSwitchPutsInAndTakesOut() {
        let days = Days()
        let chosen = Binding { days.chosen } set: { days.chosen = $0 }
        XCTAssertTrue(chosen.holds("星期三").wrappedValue)
        XCTAssertFalse(chosen.holds("星期五").wrappedValue)
        chosen.holds("星期五").wrappedValue = true
        XCTAssertEqual(days.chosen, ["星期三", "星期五"])
        chosen.holds("星期三").wrappedValue = false
        XCTAssertEqual(days.chosen, ["星期五"])
    }
}
