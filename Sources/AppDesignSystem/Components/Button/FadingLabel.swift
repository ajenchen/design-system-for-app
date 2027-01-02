import SwiftUI

public extension LabelStyle where Self == FadingLabelStyle {
    /// For a button or a menu in a list that has a symbol and can be disabled: iOS leaves the symbol blue then and turns
    /// the words black. Its own `.titleAndIcon` fades both, but keeps no column for the symbols, so the words of two rows
    /// no longer begin below each other (`iosfaults-menu-disabled`). Rules: Button.spec.md.
    static var fadesWhenDisabled: FadingLabelStyle { FadingLabelStyle() }
}

public struct FadingLabelStyle: LabelStyle {
    public func makeBody(configuration: Configuration) -> some View {
        FadingLabel(configuration: configuration)
    }
}

private struct FadingLabel: View {
    let configuration: LabelStyleConfiguration

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        if isEnabled {
            Label(configuration)
        } else {
            // As pale as the words of a disabled button without a symbol.
            Label {
                configuration.title.foregroundStyle(Color.primary.tertiary)
            } icon: {
                configuration.icon.foregroundStyle(Color.primary.tertiary)
            }
        }
    }
}
