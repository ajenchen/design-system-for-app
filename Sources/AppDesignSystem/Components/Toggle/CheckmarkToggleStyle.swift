import SwiftUI

/// A row that shows a checkmark when it is on, the same row as in a `SelectionList`. Rules: Toggle.spec.md.
public struct CheckmarkToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        CheckmarkToggle(configuration: configuration)
    }
}

public extension ToggleStyle where Self == CheckmarkToggleStyle {
    /// For choosing any number of a few things, one row each, in a `Form` or `List`.
    static var checkmark: CheckmarkToggleStyle { CheckmarkToggleStyle() }
}

private struct CheckmarkToggle: View {
    let configuration: ToggleStyleConfiguration

    /// When the toggle is disabled, the button in the row hears it from iOS and pales as every other.
    var body: some View {
        SelectionRow(isChosen: configuration.isOn, isEnabled: true) {
            configuration.isOn.toggle()
        } content: {
            configuration.label
        }
    }
}
