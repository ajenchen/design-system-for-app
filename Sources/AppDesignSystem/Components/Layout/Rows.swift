import SwiftUI

/// How the rows of a list or of a section stand. Rules: 「一列的排法」 in Layout.spec.md.
public enum RowPlacement: Sendable {
    /// As iOS draws them: everything in the middle of the row.
    case centered
    /// The text begins at the top and only grows downwards. What is read beside it stands on the first line of the
    /// name, what is touched at the middle of the picture.
    case fromTop
}

public extension View {
    /// Says how all rows of a list stand, or of a section, or of a component that has a list in it. Without it they are
    /// `.centered`. Choose `.fromTop` when one of them can have more text than fits beside its picture, or a time or a
    /// tag beside its name and more text below. A row cannot choose for itself.
    ///
    /// Write it before `.sheet`: what a sheet shows has rows of its own.
    func rows(_ placement: RowPlacement) -> some View {
        environment(\.rowPlacement, placement)
            .labelStyle(RowLabelStyle(placement: placement))
            .toggleStyle(RowToggleStyle(placement: placement))
            .labeledContentStyle(RowValueStyle(placement: placement))
    }
}

// The rows of iOS itself, when they begin at the top. At the largest text sizes iOS already does so.

private struct RowLabelStyle: LabelStyle {
    let placement: RowPlacement
    @Environment(\.isInRow) private var isInRow
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Without an `if` around it, in which the arrow of a link would not hear where it stands.
    func makeBody(configuration: Configuration) -> some View {
        let isFromTop = placement == .fromTop
        RowOrTitle(
            row: RowLabel(configuration: configuration, placement: .asInList), title: Label(configuration),
            isOurs: isFromTop && !dynamicTypeSize.isAccessibilitySize, arrow: isFromTop && !isInRow ? .asInList : nil
        )
    }
}

/// A row that has no others to line up with, such as a section that failed to load: as iOS draws it, and from the top
/// when its text is long.
struct LoneRowLabelStyle: LabelStyle {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func makeBody(configuration: Configuration) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            Label(configuration)
        } else {
            RowLabel(configuration: configuration, placement: .alone)
        }
    }
}

private struct RowLabel: View {
    let configuration: LabelStyleConfiguration
    let placement: RowStackPlacement

    var body: some View {
        RowStack(placement) {
            configuration.icon.rowSymbol().foregroundStyle(.tint).rowPart(.picture)
            RowTexts(content: configuration.title)
        }
    }
}

private struct RowToggleStyle: ToggleStyle {
    let placement: RowPlacement

    func makeBody(configuration: Configuration) -> some View {
        if placement == .fromTop {
            RowOrTitle(row: row(of: configuration), title: Toggle(configuration))
        } else {
            Toggle(configuration)
        }
    }

    private func row(of configuration: Configuration) -> some View {
        RowStack {
            RowTexts(content: configuration.label)
            Toggle(configuration).labelsHidden().rowPart(.toggle)
        }
        .accessibilityElement(children: .combine)
        // The switch says the name as well, and iOS reads it once: `layout-layers-around`.
        .accessibilityLabel { _ in configuration.label }
    }
}

private struct RowValueStyle: LabeledContentStyle {
    let placement: RowPlacement
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func makeBody(configuration: Configuration) -> some View {
        if placement == .fromTop, !dynamicTypeSize.isAccessibilitySize {
            RowOrTitle(row: row(of: configuration), title: LabeledContent(configuration))
        } else {
            LabeledContent(configuration).linkArrow(isAtTop: placement == .fromTop)
        }
    }

    private func row(of configuration: Configuration) -> some View {
        RowStack {
            RowTexts(content: configuration.label)
            configuration.content.foregroundStyle(RowStyle.value).rowPart(.value)
        }
        .accessibilityElement(children: .combine)
        // A menu says its value twice, and iOS reads it once: `layout-rows-short`.
        .accessibilityLabel { _ in
            configuration.label
            configuration.content
        }
    }
}

private extension View {
    /// For what iOS lays out itself, at the largest text sizes.
    func linkArrow(isAtTop: Bool) -> some View {
        // It belongs to the first line: `testWhatIsReadStandsOnTheFirstLine`.
        alignmentGuide(VerticalAlignment.center) { isAtTop ? $0[.rowName] : $0[VerticalAlignment.center] }
    }
}

/// The first of several texts is the name, the others look like the subtitles of iOS.
struct RowTexts<Content: View>: View {
    let content: Content
    @Environment(\.rowIsAvailable) private var rowIsAvailable

    var body: some View {
        Group(subviews: content) { texts in
            // The label of a switch can be a `Label` or an `ItemRow`, which is a row itself.
            texts.first.rowPart(.content)
            ForEach(texts.dropFirst()) {
                $0.font(.subheadline).foregroundStyle(rowIsAvailable ? .secondary : .tertiary).rowPart(.note)
            }
        }
    }
}
