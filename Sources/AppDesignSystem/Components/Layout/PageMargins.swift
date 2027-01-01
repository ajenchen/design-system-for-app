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
        modifier(CardMargins())
    }
}

/// Gives the rows of a list the margins that iOS forgets as soon as the list has a bar, with cards and without. Rules:
/// Layout.spec.md.
struct CardMargins: ViewModifier {
    /// Until the list has its rows, it is taken for what most lists are.
    @State private var rows = ListRows(style: .insetGrouped, margins: EdgeInsets())
    @State private var margins: EdgeInsets?
    @State private var safeArea = EdgeInsets()

    func body(content: Content) -> some View {
        content
            .safeAreaPadding(.leading, missing(\.leading))
            .safeAreaPadding(.trailing, missing(\.trailing))
            .contentMargins(.leading, ofCards(\.leading), for: .scrollContent)
            .contentMargins(.trailing, ofCards(\.trailing), for: .scrollContent)
            // In front of the list, so it is asked after the list has put its rows, before anybody sees them.
            .overlay {
                SystemReader(after: safeArea.leading + safeArea.trailing, read: rowsOfList, changed: { rows = $0 })
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            // Not the upper one: it changes all the time while a large title becomes small.
            .onGeometryChange(for: EdgeInsets.self) { proxy in
                let insets = proxy.safeAreaInsets
                return EdgeInsets(top: 0, leading: insets.leading, bottom: 0, trailing: insets.trailing)
            } action: { safeArea = $0 }
            .onPageMarginsChange { margins = $0 }
    }

    /// Cards count it from the edge of the list, which lies below the sidebar or the camera. `nil` is what iOS does: it
    /// is right where nothing takes room, and in a sidebar, which has other margins than a page.
    private func ofCards(_ side: KeyPath<EdgeInsets, CGFloat>) -> CGFloat? {
        guard rows.style == .insetGrouped, safeArea[keyPath: side] > 0, let margins else { return nil }
        return safeArea[keyPath: side] + margins[keyPath: side]
    }

    /// What iOS leaves too little beside rows without a card. As a margin of the content it would move the lines below
    /// the rows twice at the end.
    private func missing(_ side: KeyPath<EdgeInsets, CGFloat>) -> CGFloat {
        guard rows.style != .insetGrouped, !rows.style.isSidebar, safeArea[keyPath: side] > 0, let margins else {
            return 0
        }
        return max(0, margins[keyPath: side] - rows.margins[keyPath: side])
    }
}

/// What kind of list this is, and what iOS leaves on each side of a row, beside the safe area.
private struct ListRows: Equatable {
    let style: UIListEnvironment
    let margins: EdgeInsets
}

@MainActor private func rowsOfList(around view: UIView) -> ListRows? {
    guard let row = nearestList(to: view)?.visibleCells.first else { return nil }
    let sides = row.contentView.directionalLayoutMargins
    return ListRows(
        style: row.traitCollection.listEnvironment,
        margins: EdgeInsets(top: 0, leading: sides.leading, bottom: 0, trailing: sides.trailing)
    )
}

private extension UIListEnvironment {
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
