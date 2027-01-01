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

/// The button that iOS makes of a toggle, filled while it is on and grey while it is off.
struct FilterToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(isOn: configuration.$isOn) { FilterWords(isOn: configuration.isOn) { configuration.label } }
            .toggleStyle(.button)
            .buttonStyle(FilterButtonStyle(isOn: configuration.isOn))
    }
}

/// The two grounds of a filter are two styles of iOS. Only the button changes between them: with two menus, one that is
/// open would close with the first of several choices.
private struct FilterButtonStyle: PrimitiveButtonStyle {
    let isOn: Bool

    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        if isOn {
            Button(configuration).buttonStyle(.borderedProminent)
        } else {
            // In the first column of an open iPhone Duo a light one without a tint is as white as the column, and a dark one
            // with a tint can hardly be seen: `filterbar-off-ground`, `ioslayout-grey-buttons-column`.
            Button(configuration).buttonStyle(.bordered).tint(scheme == .dark ? nil : Color.secondary)
        }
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
        .buttonStyle(FilterButtonStyle(isOn: value != nil))
        .accessibilityLabel(title)
        .accessibilityValue(value ?? "")
        .accessibilityAddTraits(value == nil ? [] : .isSelected)
    }
}
