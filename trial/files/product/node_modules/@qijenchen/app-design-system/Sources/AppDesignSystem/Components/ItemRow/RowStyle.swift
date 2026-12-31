import SwiftUI

/// A colour of ours for a text or symbol in a row of a `List`. Where iOS says that the row is filled with the accent
/// colour, it is the white of iOS instead, as Apple asks for in `backgroundProminence`. Words without a colour of their
/// own are `.primary` or `.secondary` and need this not: iOS makes them white by itself.
struct RowStyle: ShapeStyle {
    private let color: Color
    private let openStyle: HierarchicalShapeStyle?
    private let unavailableColor: Color?

    init(_ color: Color, whenOpen openStyle: HierarchicalShapeStyle = .primary, whenUnavailable: Color? = nil) {
        self.color = color
        self.openStyle = openStyle
        unavailableColor = whenUnavailable
    }

    /// For what stands on a colour of its own and keeps it.
    init(always color: Color) {
        self.color = color
        openStyle = nil
        unavailableColor = nil
    }

    /// The grey of what is read beside a name: a `LabeledContent` gives it to its value, Messages to the time. The note
    /// below a name has the other grey of iOS, `.secondary`.
    static let value = RowStyle(
        Color(.secondaryLabel), whenOpen: .secondary, whenUnavailable: Color(.tertiaryLabel)
    )

    func resolve(in environment: EnvironmentValues) -> some ShapeStyle {
        if let unavailableColor, !environment.rowIsAvailable { return AnyShapeStyle(unavailableColor) }
        guard let openStyle, environment.backgroundProminence == .increased else { return AnyShapeStyle(color) }
        return AnyShapeStyle(openStyle)
    }
}

extension EnvironmentValues {
    /// Whether the row can be chosen, in a list with the circles of iOS. A `Button` that is disabled pales by itself.
    /// The note and the value have to ask: the `.secondary` of a view does not follow the style around it.
    @Entry var rowIsAvailable = true
}

/// Below a tint of the DS. In dark mode the tints let through what is below them, and on a row that iOS fills with the
/// accent colour that would be this colour: a blue symbol on blue in `layout-rows-sidebar`, on iPad. There it is the
/// colour of the other rows, elsewhere nothing.
struct TintUnderlay: ShapeStyle {
    let isTinted: Bool

    func resolve(in environment: EnvironmentValues) -> Color {
        isTinted && environment.backgroundProminence == .increased ? Color(.secondarySystemGroupedBackground) : .clear
    }
}

/// `.foregroundStyle(ColorToken.errorText)` for a text or symbol in a row: on an open row it is the white of iOS. A text
/// inside another text does not see that ground: there the row asks for `backgroundProminence` and gives the text no
/// colour of its own.
extension ColorToken: ShapeStyle {
    public func resolve(in environment: EnvironmentValues) -> some ShapeStyle {
        RowStyle(color).resolve(in: environment)
    }
}
