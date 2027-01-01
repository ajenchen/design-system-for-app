import SwiftUI

public extension View {
    /// For a page behind the first one with something of its own at the bottom, such as a field for comments: where the
    /// tab bar is at the bottom as well, it is hidden while people are on this page. At the top or at the side it stays.
    /// Rules: TabBar.spec.md.
    func hidesTabBarAtBottom() -> some View { modifier(TabBarAtBottom()) }
}

private struct TabBarAtBottom: ViewModifier {
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.hasBarsAtSide) private var hasBarsAtSide

    func body(content: Content) -> some View {
        content.toolbarVisibility(isAtBottom ? .hidden : .automatic, for: .tabBar)
    }

    /// The width alone does not say it: an open iPhone Duo that is held upright and a large iPhone on its side are as
    /// wide as an iPad, and have it at the bottom.
    private var isAtBottom: Bool {
        // Only an iPad has it near the top: https://developer.apple.com/design/human-interface-guidelines/tab-bars
        UIDevice.current.userInterfaceIdiom == .phone ? !hasBarsAtSide : width == .compact
    }
}

private extension EnvironmentValues {
    /// Where iOS puts the clock and its bars into a column at the side, as on an iPhone Duo.
    var hasBarsAtSide: Bool { self[BarsAtSide.self] }
}

private struct BarsAtSide: UITraitBridgedEnvironmentKey {
    static let defaultValue = false

    static func read(from traits: UITraitCollection) -> Bool {
        guard #available(iOS 27.1, *) else { return false }
        return traits.verticalBarEdge != .unspecified
    }

    static func write(to traits: inout any UIMutableTraits, value: Bool) {}
}
