import SpecRecorder
import SwiftUI

public extension View {
    /// Keeps the filters that people use every day above a list, in a row that scrolls sideways, as App Store Connect
    /// does above the reviews of an app. Write a native toggle for what is on or off, a `FilterMenu` for a choice, and
    /// before them a `FilterButton` when there are more conditions. Rules: FilterBar.spec.md.
    func filterBar<Filters: View>(@ViewBuilder filters: () -> Filters) -> some View {
        let filters = filters()
        return barAboveList { FilterBar(filters: filters) }
    }
}

private struct FilterBar<Filters: View>: View {
    let filters: Filters

    var body: some View {
        ScrollView(.horizontal) {
            HStack { filters }
                .toggleStyle(FilterToggleStyle())
                .menuStyle(.button)
                .environment(\.isInFilterBar, true)
                .specContent()
        }
        .pageMargins(for: .scrollContent)
        .spec(
            "FilterBar",
            tokens: [
                .font(.body), .spacing("BarMetrics.toEdge", BarMetrics.toEdge),
                .spacing("BarMetrics.toCard", BarMetrics.toCard),
            ],
            usage: ".filterBar { FilterButton(…) Toggle(…) FilterMenu(…) }"
        )
    }
}

extension EnvironmentValues {
    @Entry var isInFilterBar = false
}

/// A button that is filled while it is on and grey while it is off. The button that iOS makes of a toggle in the style of
/// `FilterGround` has no ground while it is off, except in the first column of an open iPhone Duo. For VoiceOver it is the
/// toggle of iOS.
struct FilterToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            FilterWords(isOn: configuration.isOn) { configuration.label }
        }
        .modifier(FilterGround(isOn: configuration.isOn))
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label }.toggleStyle(.button) }
    }
}

/// The two grounds of a filter are two colours of one style. With the other style of iOS, `.bordered`, a menu would be
/// another one as soon as something is chosen, and close before the second choice. That is also as white as the first
/// column of an open iPhone Duo: `filterbar-off-ground`, `ioslayout-grey-buttons-column`.
private struct FilterGround: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        // “An overlay fill color for medium-size shapes.”
        // https://developer.apple.com/documentation/uikit/uicolor/secondarysystemfill
        content.buttonStyle(.borderedProminent).tint(isOn ? nil : Color(.secondarySystemFill))
    }
}

/// Black on the grey ground, where iOS has the accent colour: only what is on has that here, as in App Store Connect and
/// among the tags of Reminders. What is filled, or cannot be tapped, keeps the colour that iOS gives it.
private struct FilterWords<Content: View>: View {
    let isOn: Bool
    @ViewBuilder let content: Content

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        // Not `.foregroundStyle(.foreground)` for the others: that is black on the filled ground too.
        if !isOn, isEnabled { content.foregroundStyle(Color.primary) } else { content }
    }
}

/// A filter with several values, for a `filterBar`. It says its name until something is chosen, and then the choice.
public struct FilterMenu<Choices: View>: View {
    private let title: String
    private let value: String?
    private let choices: Choices

    /// - Parameters:
    ///   - value: What is chosen, short: 「圖書室」, 「3個地點」. `nil` when the filter is off.
    ///   - choices: A `Picker` for one value with 「任何」 at the top, or toggles for several.
    public init(_ title: LocalizedStringResource, value: String?, @ViewBuilder choices: () -> Choices) {
        self.init(String(localized: title), value: value, choices: choices)
    }

    @_disfavoredOverload
    public init(_ title: String, value: String?, @ViewBuilder choices: () -> Choices) {
        self.title = title
        self.value = value
        self.choices = choices()
    }

    public var body: some View {
        Menu {
            choices
        } label: {
            FilterWords(isOn: value != nil) {
                // The arrow is smaller than the words, as in App Store Connect.
                Text("\(value ?? title) \(Text(Image(systemName: "chevron.down")).font(.footnote))")
                    .writingDirection(strategy: .layoutBased)
                    .accessibilityLabel(Text(value ?? title))
            }
        }
        .modifier(FilterGround(isOn: value != nil))
        .accessibilityLabel(title)
        .accessibilityValue(value ?? "")
        .accessibilityAddTraits(value == nil ? [] : .isSelected)
    }
}
