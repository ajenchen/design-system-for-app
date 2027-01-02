import SwiftUI

/// The button that opens the page with the conditions of a list: in the title bar all of them, as the first one of a
/// `filterBar` those that are not in the row. It is on while one of the conditions on its page is. Rules: FilterEditor.spec.md.
public struct FilterButton: View {
    private let isOn: Bool
    private let open: () -> Void

    @Environment(\.isInFilterBar) private var isInFilterBar

    public init(isOn: Bool, open: @escaping () -> Void) {
        self.isOn = isOn
        self.open = open
    }

    public var body: some View {
        // iOS draws it on or off, as the button of Mail. A tap opens the page, and what is on there decides.
        let button = Toggle(isOn: Binding { isOn } set: { _ in open() }) {
            let name = word("過濾條件", in: "FilterEditor"), symbol = "line.3.horizontal.decrease"
            if isInFilterBar {
                SquareOfLine {
                    Text(name.prefix(1)).hidden()
                    Text(Image(systemName: symbol)).accessibilityLabel(Text(name))
                }
            } else {
                Label(name, systemImage: symbol)
            }
        }
        // Round as in App Store Connect, picture 5: https://apps.apple.com/us/app/id1234793120
        if isInFilterBar { button.buttonBorderShape(.circle) } else { button }
    }
}

/// A square as high as a line of its first view, with the others in the middle. iOS makes a round button as large as the
/// shorter side of what is in it (`button-icons`). At the largest sizes the symbol is narrower than a line is high, and
/// the button was smaller than those with words.
private struct SquareOfLine: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = subviews[0].sizeThatFits(.unspecified).height
        return CGSize(width: height, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            view.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .unspecified)
        }
    }
}
