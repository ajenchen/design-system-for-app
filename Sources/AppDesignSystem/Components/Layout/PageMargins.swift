import SwiftUI
import UIKit

extension View {
    /// Gives content outside a `List` the left and right edges that the groups of a list have in the same place. Those
    /// differ between an iPhone, an iPad, an iPhone Duo, a sheet and a column. Rules: Layout.spec.md.
    public func pageMargins() -> some View {
        modifier(PageMargins(placement: nil))
    }

    /// The same edges for a horizontal `ScrollView`: its content starts there and still scrolls to the edge of the
    /// screen.
    public func pageMargins(for placement: ContentMarginPlacement) -> some View {
        modifier(PageMargins(placement: placement))
    }
}

extension List {
    /// For a list with a `safeAreaBar`: its rows stand as far from the edges as those of a list without one.
    /// iOS 27 leaves them only 8 or nothing on each side where something else takes room, such as a sidebar, or the
    /// camera of a turned iPhone. `segmentedBar` and `filterBar` do this by themselves. Write it directly behind the
    /// list. Rules: Layout.spec.md.
    @MainActor public func columnMargins() -> some View {
        modifier(ColumnMargins())
    }
}

private struct ColumnMargins: ViewModifier {
    /// Until the list has its rows, it is taken for what most lists are.
    @State private var style = UIListEnvironment.insetGrouped

    func body(content: Content) -> some View {
        content
            .overlay {
                SystemReader(read: { nearestList(to: $0)?.rowStyle }, changed: { style = $0 })
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .modifier(CardMargins(style: style))
    }
}

/// Gives the rows of a list the margins that iOS forgets as soon as the list has a bar, with cards and without. Rules:
/// Layout.spec.md.
struct CardMargins: ViewModifier {
    let style: UIListEnvironment

    @State private var margins: EdgeInsets?
    @State private var safeArea = EdgeInsets()

    func body(content: Content) -> some View {
        content
            .contentMargins(.leading, margin(margins?.leading, beside: safeArea.leading), for: .scrollContent)
            .contentMargins(.trailing, margin(margins?.trailing, beside: safeArea.trailing), for: .scrollContent)
            // Not the upper one: it changes all the time while a large title becomes small.
            .onGeometryChange(for: EdgeInsets.self) { proxy in
                let insets = proxy.safeAreaInsets
                return EdgeInsets(top: 0, leading: insets.leading, bottom: 0, trailing: insets.trailing)
            } action: { safeArea = $0 }
            .onPageMarginsChange { margins = $0 }
    }

    /// Cards count it from the edge of the list, which lies below the sidebar or the camera, and rows without a card
    /// from the safe area. `nil` is what iOS does: it is right where nothing takes room, and in a sidebar, which has
    /// other margins than a page.
    private func margin(_ ofPage: CGFloat?, beside room: CGFloat) -> CGFloat? {
        guard !style.isSidebar, room > 0, let ofPage else { return nil }
        return style == .insetGrouped ? room + ofPage : ofPage
    }
}

extension UIListEnvironment {
    var isSidebar: Bool { self == .sidebar || self == .sidebarPlain }
}

private struct PageMargins: ViewModifier {
    let placement: ContentMarginPlacement?

    /// Nothing until the screen has told them, and so long it is what iOS puts there by itself.
    @State private var margins: EdgeInsets?

    func body(content: Content) -> some View {
        Group {
            if let placement {
                content
                    .contentMargins(.leading, margins?.leading, for: placement)
                    .contentMargins(.trailing, margins?.trailing, for: placement)
            } else {
                content.padding(.leading, margins?.leading).padding(.trailing, margins?.trailing)
            }
        }
        .onPageMarginsChange { margins = $0 }
    }
}

private extension View {
    func onPageMarginsChange(_ action: @escaping @MainActor (EdgeInsets) -> Void) -> some View {
        background { SystemReader(read: marginsOfScreen(around:), changed: action).accessibilityHidden(true) }
    }
}

/// `scenePadding` is 16 on an iPad and an open iPhone Duo as well, where a list has 20. A list takes its margins from
/// the view controller around it, and so does this.
@MainActor private func marginsOfScreen(around view: UIView) -> EdgeInsets? {
    var responder = view.next
    while let current = responder, !(current is UIViewController) { responder = current.next }
    guard let system = (responder as? UIViewController)?.systemMinimumLayoutMargins else { return nil }
    return EdgeInsets(top: 0, leading: system.leading, bottom: 0, trailing: system.trailing)
}
