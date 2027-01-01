import SwiftUI
import UIKit

extension EnvironmentValues {
    /// Whether this view stands in a list: in a row, or in the title or the note of a section. `RowOrTitle` tells them
    /// apart.
    var isInList: Bool { listEnvironment != .none && listEnvironment != .unspecified }

    /// Which kind of list this view stands in.
    var listEnvironment: UIListEnvironment { self[ListEnvironment.self] }
}

private struct ListEnvironment: UITraitBridgedEnvironmentKey {
    static let defaultValue = UIListEnvironment.unspecified

    static func read(from traits: UITraitCollection) -> UIListEnvironment { traits.listEnvironment }

    static func write(to traits: inout any UIMutableTraits, value: UIListEnvironment) {}
}

/// Our row, and in the title or the note of a section and outside of a list what iOS draws there: `.rows(…)` reaches
/// them as well.
struct RowOrTitle<Row: View, Title: View>: View {
    let row: Row
    let title: Title
    /// `false` when iOS draws the row as well.
    var isOurs = true
    /// Where the arrow of a link stands, or `nil` in the middle.
    var arrow: RowStackPlacement? = .asInList
    @Environment(\.isInList) private var isInList
    @State private var isInTitle = false

    var body: some View {
        // A list takes a switch or a value that is a row by itself apart before it makes the row, and there `isInList`
        // is not known yet. What stands in a `ZStack` is asked in the row:
        // `testWhatIsTouchedStandsBesideThePicture`.
        ZStack {
            Choice(row: row, title: title, isOurs: isOurs, isAsked: isOurs || arrow != nil, isInTitle: $isInTitle)
        }
        // Around the choice. In one side of an `if` the arrow does not hear it: `testWhatIsReadStandsOnTheFirstLine`.
        .linkArrow(as: isInList && !isInTitle ? arrow : nil)
    }

    private struct Choice: View {
        let row: Row
        let title: Title
        let isOurs: Bool
        /// Whether it makes a difference where this stands.
        let isAsked: Bool
        @Binding var isInTitle: Bool
        @Environment(\.isInList) private var isInList

        var body: some View {
            Group { if isOurs, isInList, !isInTitle { row } else { title } }
                .background {
                    if isInList, isAsked {
                        SectionTitleReader(isInTitle: $isInTitle).accessibilityHidden(true).allowsHitTesting(false)
                    }
                }
        }
    }
}

/// Asks the list whether it stands in a title or a note. SwiftUI does not say it.
private struct SectionTitleReader: UIViewRepresentable {
    @Binding var isInTitle: Bool

    func makeUIView(context: Context) -> SectionTitleView { SectionTitleView() }

    func updateUIView(_ view: SectionTitleView, context: Context) { view.found = { isInTitle = true } }
}

private final class SectionTitleView: UIView {
    var found: (@MainActor () -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // The list knows its titles only when the layout that brings them is over.
        Task { [weak self] in self?.look() }
    }

    private func look() {
        var view = superview
        while let current = view, !(current is UICollectionView) { view = current.superview }
        guard let list = view as? UICollectionView else { return }
        let kinds = [UICollectionView.elementKindSectionHeader, UICollectionView.elementKindSectionFooter]
        let titles = kinds.flatMap { list.visibleSupplementaryViews(ofKind: $0) }
        if titles.contains(where: { isDescendant(of: $0) }) { found?() }
    }
}
