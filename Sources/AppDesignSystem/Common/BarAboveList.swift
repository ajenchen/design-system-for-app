import SwiftUI
import UIKit

/// A row of controls of ours below the title and above a list: the segments that switch the page, the filters. Rules
/// and measures: Layout.spec.md 「卡片上面留多少」.
enum BarMetrics {
    /// From the row to the lower edge of the bar, where the list disappears behind it: what iOS leaves below its own
    /// search field in the same place.
    static let toEdge: CGFloat = 10
    /// From the row to the first card: as far as from one card to the next.
    static let toCard: CGFloat = 35
}

extension View {
    func barAboveList<Bar: View>(isPresented: Bool = true, @ViewBuilder _ bar: () -> Bar) -> some View {
        modifier(BarAboveList(isPresented: isPresented, bar: bar()))
    }
}

/// The list keeps its part whatever the title is. By itself it keeps 35 below a small title and nothing below a large
/// one, and the card would jump while a large title becomes small.
private struct BarAboveList<Bar: View>: ViewModifier {
    let isPresented: Bool
    let bar: Bar

    /// Until the list has its rows, it is taken for what most lists are.
    @State private var top = ListTop(hasCards: true, isCard: true)
    /// The first group can change while the list stays, and then the list is higher or less high.
    @State private var length = ListLength()
    @State private var barHeight: CGFloat = 0
    @State private var bottom: CGFloat = 0
    @State private var titleGoesAway = false
    @State private var isBesideBars = false
    /// A little more than half of what a large title has more than a small one: that is 52.
    @ScaledMetric(relativeTo: .largeTitle) private var halfTitle: CGFloat = 29

    func body(content: Content) -> some View {
        content
            .contentMargins(
                .top, isPresented && top.isCard ? BarMetrics.toCard - BarMetrics.toEdge : nil, for: .scrollContent
            )
            .safeAreaPadding(.bottom, missing)
            // In front of the list, so it is asked after the list has put its rows, before anybody sees them.
            .overlay {
                SystemReader(
                    after: length.content, list: nearestList(to:), read: topOfList(around:), changed: { top = $0 }
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .background {
                SystemReader(read: titleGoesAway(above:), changed: { titleGoesAway = $0 })
                    .accessibilityHidden(true)
            }
            .onScrollGeometryChange(for: ListLength.self) { place in
                ListLength(content: place.contentSize.height, top: place.contentInsets.top, screen: place.containerSize)
            } action: { length = $1.after(length) }
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottom = $0 }
            .modifier(CardMargins())
            .onBesideBarsChange { isBesideBars = $0 }
            .safeAreaBar(edge: .top) {
                if isPresented {
                    bar.padding(.bottom, BarMetrics.toEdge)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
                }
            }
    }

    /// What a list that is only a little too long needs below its last row, or nobody can read that row. When people
    /// let go, iOS brings the large title back unless more than half of it is gone, and the list comes back with it. It
    /// does not count the bar, so the list ends too early by the height of the bar: `iosfaults-list-comes-back`.
    private var missing: CGFloat {
        guard isPresented, titleGoesAway, !isBesideBars else { return 0 }
        let tooLong = length.content + length.top + bottom - length.screen.height
        // What iOS keeps free below the last card may stay out of sight.
        let hidden = tooLong - (top.hasCards ? 20 : 0)
        let needed = halfTitle + barHeight
        return hidden > 0.5 && tooLong < needed ? needed - tooLong : 0
    }
}

private extension View {
    /// Whether the clock and the buttons of an iPhone Duo stand in a column beside this page. There iOS writes a large
    /// title small too, and the list stays at its last row: `testLastRowCanBeSeen`. The first column of an open one is
    /// not beside them, and its title is large.
    @ViewBuilder func onBesideBarsChange(_ action: @escaping (Bool) -> Void) -> some View {
        if #available(iOS 27.1, *) { modifier(BesideBars(action: action)) } else { self }
    }
}

@available(iOS 27.1, *)
private struct BesideBars: ViewModifier {
    let action: (Bool) -> Void
    @Environment(\.toolbarVerticalEdge) private var bars

    func body(content: Content) -> some View {
        content.onGeometryChange(for: Bool.self) { [bars] page in
            let taken = page.safeAreaInsets
            return bars == .leading && taken.leading > 0 || bars == .trailing && taken.trailing > 0
        } action: { action($0) }
    }
}

private struct ListLength: Equatable {
    var content: CGFloat = 0
    /// What stands above the list while the title is large.
    var top: CGFloat = 0
    var screen = CGSize.zero

    /// A large title becomes small while the list scrolls. On another screen it starts again.
    func after(_ last: ListLength) -> ListLength {
        ListLength(content: content, top: screen == last.screen ? max(top, last.top) : top, screen: screen)
    }
}

private struct ListTop: Equatable {
    let hasCards: Bool
    /// Whether the list begins with a card: a sidebar and a plain list have none, and above the title of a group iOS
    /// leaves nothing.
    let isCard: Bool
}

/// Where the list has no card at its top, it keeps the distance of iOS.
@MainActor private func topOfList(around view: UIView) -> ListTop? {
    guard let list = nearestList(to: view), let style = list.visibleCells.listStyle else { return nil }
    let page = CGRect(origin: .zero, size: list.bounds.size)
    let parts = list.collectionViewLayout.layoutAttributesForElements(in: page) ?? []
    let first = parts.filter { $0.representedElementCategory != .decorationView }.min { $0.frame.minY < $1.frame.minY }
    guard let first else { return nil }
    let hasCards = style == .insetGrouped
    // A row that begins at the edge of the list has no card: a name that people change, `ItemHeader`.
    let isCard = first.representedElementCategory == .cell && first.frame.minX > 0
    return ListTop(hasCards: hasCards, isCard: hasCards && isCard)
}

/// Whether iOS may bring a list back with its title: a large one opens again together with the list. An iPhone Duo, open
/// or folded, takes the whole bar away while people scroll down, also with a small title, and brings it back alone. The
/// list stays at its last row, too long by 30, 54 and 64: `filtersSmall` in `testLastRowCanBeSeen`. So a small title
/// needs nothing from us there either. Where the page is low, as on an iPhone held sideways, iOS writes a large one
/// small: `testLargeTitleIsSmallOnAPhoneHeldSideways`.
@MainActor private func titleGoesAway(above view: UIView) -> Bool? {
    guard view.window != nil, let screen = view.controllerAround else { return nil }
    guard let pages = screen.navigationController else { return false }
    let isLow = screen.traitCollection.verticalSizeClass == .compact
    guard pages.navigationBar.prefersLargeTitles, !isLow else { return false }
    switch screen.navigationItem.largeTitleDisplayMode {
    case .always: return true
    case .never: return false
    // As on the page before it, and large on the first one.
    default:
        let before = pages.viewControllers.prefix { $0 !== screen }.map(\.navigationItem.largeTitleDisplayMode)
        return before.last { $0 != .automatic } != .never
    }
}

/// In front of a list, so the list is beside it or beside one of the views around it, on the same screen, and has the
/// middle of this view in it. Two lists can stand side by side, and one in front of another: a thread in front of its
/// page, `replyThread`. So the nearest one behind this view comes first.
@MainActor func nearestList(to view: UIView) -> UICollectionView? {
    let middle = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
    func search(in place: UIView) -> UICollectionView? {
        if let list = place as? UICollectionView, list.bounds.contains(view.convert(middle, to: list)) { return list }
        return place.subviews.lazy.compactMap { search(in: $0) }.first
    }
    var inner = view
    while let place = inner.superview {
        if let list = place as? UICollectionView, list.bounds.contains(view.convert(middle, to: list)) { return list }
        let parts = place.subviews, own = parts.firstIndex(of: inner) ?? parts.endIndex
        let order = Array(parts[..<own].reversed()) + Array(parts[own...])
        if let list = order.lazy.compactMap({ search(in: $0) }).first { return list }
        if place.next is UIViewController { return nil }
        inner = place
    }
    return nil
}
