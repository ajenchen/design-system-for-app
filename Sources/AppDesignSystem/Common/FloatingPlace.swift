import SwiftUI
import UIKit

/// Where the field for a comment floats at the bottom of a screen: as in Messages, as far from the lower edge as from
/// the sides, and closer to the keyboard while somebody writes. Rules and measures: Layout.spec.md.
struct FloatingPlace: Equatable {
    /// How much of the lower edge the home indicator takes.
    var homeIndicator: CGFloat = 0
    /// Only the keyboard takes more room than the home indicator: a page with such a field hides the tab bar.
    var isAboveKeyboard = false

    /// Half as high as the lowest bar of iOS, 44. Less is only a rounded number.
    private static let leastDifference: CGFloat = 22

    init() {}

    /// - Parameters:
    ///   - taken: What the view may not use below. SwiftUI only says how much it is, and not by whom.
    ///   - window: Of the window alone, which is the home indicator.
    init(taken: CGFloat, window: CGFloat) {
        isAboveKeyboard = taken > window + Self.leastDifference
        homeIndicator = taken > window / 2 ? window : 0
    }

    /// The distance to add below, starting from the safe area. It is negative where the home indicator already takes
    /// more than iOS leaves below its own bars. On iPad iOS goes no deeper than the safe area, 20.
    func below(edge: CGFloat) -> CGFloat {
        homeIndicator > 0 ? min(edge, homeIndicator) - homeIndicator : edge
    }
}

extension EnvironmentValues {
    /// How far something that floats stays from the sides, and from the lower edge of the screen without a keyboard: 28.
    /// Where iOS puts the clock and its bars into a column at the side, as on iPhone Duo, it keeps 24 itself.
    var floatingEdge: CGFloat { hasBarsAtSide ? 24 : 28 }
    /// iPhone Duo. A list starts directly below its title there, on the others 35 further down.
    var hasBarsAtSide: Bool { self[BarsAtSide.self] }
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
    @State private var window: CGFloat?

    func body(content: Content) -> some View {
        content
            // Never keep how much is taken: this view moves with the distance that follows from it. With a menu in it,
            // the number was a little different each time, and iOS laid out the page without an end.
            .onGeometryChange(for: FloatingPlace?.self) { [window] proxy in
                window.map { FloatingPlace(taken: proxy.safeAreaInsets.bottom, window: $0) }
            } action: { place = $0 }
            .background {
                SystemReader(read: { $0.window?.safeAreaInsets.bottom }, changed: { window = $0 })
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

private struct BarsAtSide: UITraitBridgedEnvironmentKey {
    static let defaultValue = false

    static func read(from traits: UITraitCollection) -> Bool {
        guard #available(iOS 27.1, *) else { return false }
        return traits.verticalBarEdge != .unspecified
    }

    static func write(to traits: inout any UIMutableTraits, value: Bool) {}
}
