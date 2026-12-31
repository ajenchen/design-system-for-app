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
    /// For a list of cards with a `safeAreaBar`: its cards stand as far from the edges as those of a list without one.
    /// iOS 27 leaves them only 8 or nothing on each side where something else takes room, such as a sidebar, or the
    /// camera of a turned iPhone. `segmentedBar` and `filterBar` do this by themselves. Write it directly behind the
    /// list. Rules: Layout.spec.md.
    @MainActor public func columnMargins() -> some View {
        modifier(CardMargins())
    }
}

/// Gives the cards of a list the margins that iOS forgets as soon as the list has a bar. Rules: Layout.spec.md.
struct CardMargins: ViewModifier {
    /// Rows without a card reach from edge to edge, or are those of a sidebar. Nothing is wrong there.
    var hasCards = true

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

    /// For the content of a list it counts from the edge of the list, which lies below the sidebar or the camera, not
    /// from the safe area. `nil` is what iOS does: it is right where nothing takes room.
    private func margin(_ ofPage: CGFloat?, beside room: CGFloat) -> CGFloat? {
        guard hasCards, room > 0, let ofPage else { return nil }
        return room + ofPage
    }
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
