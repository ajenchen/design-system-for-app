import SwiftUI

/// The button that opens all conditions of a list: the first one of a `filterBar`, or in the title bar when there is no
/// such row. It is on while one of the conditions on its page is. Rules: FilterEditor.spec.md.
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
                // As high as the words beside it: at the largest sizes iOS makes a symbol less high than a letter.
                ZStack {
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
