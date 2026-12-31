import SwiftUI
import UIKit

extension View {
    /// Draws the symbol of a row as iOS draws that of a `Label` in a list: large, in the middle of a column 24 wide, so
    /// that the text of all rows starts at the same place whatever the symbol. Measured in the simulator (iOS 27.1). The
    /// largest text sizes are not for this: iOS draws those rows itself.
    func rowSymbol() -> some View { modifier(RowSymbol()) }

    /// Symbols of rows in here stand before a text of this style, and grow with it as in a `Label`.
    func rowSymbols(before style: UIFont.TextStyle, font: Font) -> some View {
        self.font(font).environment(\.textBesideSymbol, style)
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
        let (font, body) = (style.font(at: dynamicTypeSize), UIFont.TextStyle.body.font(at: dynamicTypeSize))
        // As high as the line of text beside it, because in iOS a symbol does not make its row higher. It is drawn
        // beyond.
        content.imageScale(.large)
            .frame(width: width * font.pointSize / body.pointSize, height: font.lineHeight)
    }
}
