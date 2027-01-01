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
    @State private var top = ListTop(isSidebar: false, isCard: true)
    /// The first group can change while the list stays, and then the list is higher or less high.
    @State private var height: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .contentMargins(
                .top, isPresented && top.isCard ? BarMetrics.toCard - BarMetrics.toEdge : nil, for: .scrollContent
            )
            // In front of the list, so it is asked after the list has put its rows, before anybody sees them.
            .overlay {
                SystemReader(after: height, read: topOfList(around:), changed: { top = $0 })
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentSize.height } action: { height = $1 }
            .modifier(CardMargins(isSidebar: top.isSidebar))
            .safeAreaBar(edge: .top) {
                if isPresented { bar.padding(.bottom, BarMetrics.toEdge) }
            }
    }
}

private struct ListTop: Equatable {
    let isSidebar: Bool
    /// Whether the list begins with a card: a sidebar and a plain list have none, and above the title of a group iOS
    /// leaves nothing.
    let isCard: Bool
}

/// Where the list has no card at its top, it keeps the distance of iOS.
@MainActor private func topOfList(around view: UIView) -> ListTop? {
    guard let list = nearestList(to: view), let row = list.visibleCells.first else { return nil }
    let page = CGRect(origin: .zero, size: list.bounds.size)
    let parts = list.collectionViewLayout.layoutAttributesForElements(in: page) ?? []
    let first = parts.filter { $0.representedElementCategory != .decorationView }.min { $0.frame.minY < $1.frame.minY }
    guard let first else { return nil }
    let style = row.traitCollection.listEnvironment
    return ListTop(
        isSidebar: style == .sidebar || style == .sidebarPlain,
        isCard: style == .insetGrouped && first.representedElementCategory == .cell
    )
}

/// In front of a list, so the list is beside it or beside one of the views around it, on the same screen.
@MainActor private func nearestList(to view: UIView) -> UICollectionView? {
    func search(in view: UIView) -> UICollectionView? {
        (view as? UICollectionView) ?? view.subviews.lazy.compactMap { search(in: $0) }.first
    }
    var place = view.superview
    while let current = place {
        if let list = search(in: current) { return list }
        if current.next is UIViewController { return nil }
        place = current.superview
    }
    return nil
}
