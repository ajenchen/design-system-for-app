import SwiftUI
import UIKit

extension View {
    /// Draws the symbol of a row as iOS draws that of a `Label` in a list: large, in the middle of a column 24 wide, so
    /// that the text of all rows starts at the same place whatever the symbol. Measured in the simulator (iOS 27.1).
    func rowSymbol() -> some View { modifier(RowSymbol()) }

    /// Symbols of rows in here stand before a text of this style, and grow with it as in a `Label`.
    func rowSymbols(before style: UIFont.TextStyle, font: Font) -> some View {
        self.font(font).environment(\.textBesideSymbol, style)
    }
}

extension DynamicTypeSize {
    /// The larger the text, the smaller the drawing that iOS takes for the symbol of a row: 22, 28 and 42 wide at a text
    /// of 17, 28 and 53. `avatar-inline-symbol`, `selectionlist-circle-width`.
    var scaleOfRowSymbol: Image.Scale {
        self >= .accessibility3 ? .small : isAccessibilitySize ? .medium : .large
    }
}

extension EnvironmentValues {
    @Entry fileprivate var textBesideSymbol = UIFont.TextStyle.body
}

private struct RowSymbol: ViewModifier {
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 24
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.textBesideSymbol) private var style

    func body(content: Content) -> some View {
        // As high as the line of text beside it, because in iOS a symbol does not make its row higher. It is drawn
        // beyond. The head of a page has no other rows to line up with: there it is as wide as it is drawn.
        content.imageScale(style == .body ? dynamicTypeSize.scaleOfRowSymbol : .large)
            .frame(width: style == .body ? width : nil, height: style.font(at: dynamicTypeSize).lineHeight)
    }
}
