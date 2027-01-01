import SwiftUI
import UIKit

/// How far the field for a comment floats from what is around it at the bottom of a screen, beside the safe area: as in
/// Messages, as far from the lower edge as from the sides, and on a phone closer to the keyboard while somebody writes.
/// Rules and measures: Layout.spec.md.
struct FloatingPlace: Equatable {
    private(set) var distances = Self.onAllSides(28)

    private static let aboveKeyboard: CGFloat = 16
    /// Half as high as the lowest bar of iOS, 44. Less is only a rounded number.
    private static let leastDifference: CGFloat = 22

    init() {}

    /// - Parameter taken: What the view may not use below. SwiftUI only says how much it is, and not by whom.
    init(taken: CGFloat, on screen: FloatingScreen) {
        if screen.isLarge { distances = Self.onAllSides(22) }
        // Only the keyboard takes more room than the home indicator: a page with such a field hides the tab bar.
        if taken > screen.homeIndicator + Self.leastDifference {
            guard !screen.isLarge else { return }
            // On a phone the field gets as wide as the cards for somebody who types: `conversation-lines-1`.
            distances = screen.margins
            distances.bottom = Self.aboveKeyboard
        } else if taken > screen.homeIndicator / 2 {
            distances.bottom -= screen.homeIndicator
        }
    }

    private static func onAllSides(_ edge: CGFloat) -> EdgeInsets {
        EdgeInsets(top: 0, leading: edge, bottom: edge, trailing: edge)
    }
}

/// What SwiftUI does not say about the screen that something floats on.
struct FloatingScreen: Equatable {
    let homeIndicator: CGFloat
    /// Of the cards of a page. On a folded iPhone Duo they begin at the column with the clock, and there is none.
    let margins: EdgeInsets
    /// An iPad, however narrow its window is, and an open iPhone Duo. A column of them can say that it is small.
    let isLarge: Bool

    @MainActor init?(around view: UIView) {
        guard let window = view.window, let page = view.controllerAround else { return nil }
        let margins = page.systemMinimumLayoutMargins
        homeIndicator = window.safeAreaInsets.bottom
        self.margins = EdgeInsets(top: 0, leading: margins.leading, bottom: 0, trailing: margins.trailing)
        let traits = window.traitCollection
        // `conversation-rest` on iPad and on an open iPhone Duo. In a narrow window an iPad stays one: Layout.spec.md.
        isLarge = traits.userInterfaceIdiom == .pad
            || traits.horizontalSizeClass == .regular && traits.verticalSizeClass == .regular
    }
}

extension View {
    /// Write it on what fills the place in which something floats. The keyboard is the same from its first point on, so
    /// that its way in and out changes nothing.
    func onFloatingPlaceChange(_ action: @escaping @MainActor (FloatingPlace) -> Void) -> some View {
        modifier(FloatingPlaceReader(action: action))
    }
}

private struct FloatingPlaceReader: ViewModifier {
    let action: @MainActor (FloatingPlace) -> Void

    @State private var place: FloatingPlace?
    @State private var screen: FloatingScreen?

    func body(content: Content) -> some View {
        content
            // Never keep how much is taken: this view moves with the distance that follows from it. With a menu in it,
            // the number was a little different each time, and iOS laid out the page without an end.
            .onGeometryChange(for: FloatingPlace?.self) { [screen] proxy in
                screen.map { FloatingPlace(taken: proxy.safeAreaInsets.bottom, on: $0) }
            } action: { place = $0 }
            .background {
                SystemReader(read: FloatingScreen.init(around:), changed: { screen = $0 })
                    .accessibilityHidden(true)
            }
            .onChange(of: place) { old, place in
                guard let place else { return }
                // The first one is not a move.
                var transaction = Transaction()
                transaction.disablesAnimations = old == nil
                withTransaction(transaction) { action(place) }
            }
    }
}
