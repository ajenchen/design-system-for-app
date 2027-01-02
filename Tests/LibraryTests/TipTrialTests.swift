import SwiftUI
import TipKit
import XCTest

private struct TrialTip: Tip {
    let id = UUID().uuidString

    var title: Text { Text("只看附近的器材") }
}

/// As `.iconOnly`, but of our own, so that iOS has to draw the button as it is.
private struct OnlyIcon: LabelStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.icon }
}

/// Temporary: on which writing of a button with a symbol in the title bar iOS shows a tip, and whether the name can stay in it.
@MainActor
final class TipTrial: XCTestCase {
    func testWays() throws {
        try Tips.configure([.displayFrequency(.immediate)])
        let image = Image(systemName: "mappin.and.ellipse"), name = Text("選取件地點")
        try say("image") { Button {} label: { image }.accessibilityLabel(name).popoverTip($0) }
        try say("button") { Button("選取件地點", systemImage: "mappin.and.ellipse") {}.popoverTip($0) }
        try say("icon") { tip in Button {} label: { Label { name } icon: { image.popoverTip(tip) } } }
        try say("label") { tip in Button {} label: { Label { name } icon: { image }.popoverTip(tip) } }
        try say("outside") { Button {} label: { Label { name } icon: { image } }.popoverTip($0) }
        try say("icon only, inside") { tip in Button {} label: { Label { name } icon: { image }.labelStyle(.iconOnly).popoverTip(tip) } }
        try say("icon only, outside") { Button {} label: { Label { name } icon: { image }.labelStyle(.iconOnly) }.popoverTip($0) }
        try say("own style, outside") { Button {} label: { Label { name } icon: { image }.labelStyle(OnlyIcon()) }.popoverTip($0) }
        try say("own style on a button") { Button("選取件地點", systemImage: "mappin.and.ellipse") {}.labelStyle(OnlyIcon()).popoverTip($0) }
        try say("image again") { Button {} label: { image }.accessibilityLabel(name).popoverTip($0) }
    }

    private func say(_ way: String, on control: (TrialTip) -> some View) throws {
        let tip = TrialTip(), button = control(tip)
        let shown = try Shown(NavigationStack {
            Color.clear.toolbar { ToolbarItem(placement: .topBarTrailing) { button } }
        })
        defer {
            tip.invalidate(reason: .tipClosed)
            shown.close()
        }
        let start = Date.now
        let isThere = Shown.waits(8) { self.isCovered(shown.window.rootViewController) }
        let items = bars(in: shown.window).flatMap { $0.topItem?.trailingItemGroups.flatMap(\.barButtonItems) ?? [] }
        print("TIPTRIAL \(way): tip \(isThere) after \(Date.now.timeIntervalSince(start)) s; "
            + items.map { "title \($0.title ?? "none"), image \($0.image != nil), view \($0.customView != nil)" }.joined(separator: " / "))
    }

    private func bars(in view: UIView) -> [UINavigationBar] {
        (view as? UINavigationBar).map { [$0] } ?? view.subviews.flatMap { bars(in: $0) }
    }

    private func isCovered(_ page: UIViewController?) -> Bool {
        guard let page else { return false }
        return page.presentedViewController != nil || page.children.contains { isCovered($0) }
    }
}
