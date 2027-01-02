import SwiftUI
import TipKit
import XCTest

private struct FilterTip: Tip {
    // A new tip every time, so that none of them was closed in an earlier run.
    let id = UUID().uuidString

    var title: Text { Text("只看附近的器材") }
}

/// Only what iOS has: a tip on a button in the title bar.
@MainActor
final class TipTests: XCTestCase {
    /// iOS 27.3 shows none on a `Button(_:systemImage:)`, and says nothing. Once the last line fails iOS has mended it:
    /// then neither Tip.spec.md nor swift-rules.mjs has to ask for the symbol any more.
    func testTipInTheTitleBarComesOnlyOnTheSymbol() throws {
        try Tips.configure([.displayFrequency(.immediate)])
        let isOnButton = try hasTip(within: 10) {
            Button("選取件地點", systemImage: "mappin.and.ellipse") {}.popoverTip($0)
        }
        let isOnSymbol = try hasTip(within: 30) { tip in
            Button {} label: {
                Label { Text("選取件地點") } icon: { Image(systemName: "mappin.and.ellipse").popoverTip(tip) }
            }
        }
        XCTAssertTrue(isOnSymbol, "No tip comes at all: this proves nothing")
        XCTAssertFalse(isOnButton, "iOS shows a tip on the button too")
    }

    /// Whether one comes on this control in the title bar.
    private func hasTip(within seconds: TimeInterval, on control: (FilterTip) -> some View) throws -> Bool {
        let tip = FilterTip(), button = control(tip)
        let shown = try Shown(NavigationStack {
            Color.clear.toolbar { ToolbarItem(placement: .topBarTrailing) { button } }
        })
        defer {
            // So that it cannot stand in the way of the next one.
            tip.invalidate(reason: .tipClosed)
            shown.close()
        }
        return Shown.waits(seconds) { self.isCovered(shown.window.rootViewController) }
    }

    /// Whether something lies above this page or above one in it.
    private func isCovered(_ page: UIViewController?) -> Bool {
        guard let page else { return false }
        return page.presentedViewController != nil || page.children.contains { isCovered($0) }
    }
}
