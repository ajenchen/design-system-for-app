import SwiftUI

/// One design decision of a view, by the name an engineer would type, together with the value it has on screen.
public struct SpecToken {
    enum Property: String {
        case background, foreground, cornerRadius, font, spacing, size
    }

    enum Value {
        case color(Color)
        case length(CGFloat)
        case font(Font.TextStyle, Font.Weight?)
    }

    let property: Property
    let name: String
    let value: Value

    public static func background(_ name: String, _ color: Color) -> SpecToken {
        SpecToken(property: .background, name: name, value: .color(color))
    }

    public static func foreground(_ name: String, _ color: Color) -> SpecToken {
        SpecToken(property: .foreground, name: name, value: .color(color))
    }

    public static func cornerRadius(_ name: String, _ radius: CGFloat) -> SpecToken {
        SpecToken(property: .cornerRadius, name: name, value: .length(radius))
    }

    public static func spacing(_ name: String, _ length: CGFloat) -> SpecToken {
        SpecToken(property: .spacing, name: name, value: .length(length))
    }

    public static func size(_ name: String, _ length: CGFloat) -> SpecToken {
        SpecToken(property: .size, name: name, value: .length(length))
    }

    public static func font(_ style: Font.TextStyle, weight: Font.Weight? = nil) -> SpecToken {
        SpecToken(property: .font, name: "Font." + style.specName, value: .font(style, weight))
    }
}

extension Font.TextStyle {
    var specName: String {
        switch self {
        case .largeTitle: "largeTitle"
        case .title: "title"
        case .title2: "title2"
        case .title3: "title3"
        case .headline: "headline"
        case .subheadline: "subheadline"
        case .callout: "callout"
        case .footnote: "footnote"
        case .caption: "caption"
        case .caption2: "caption2"
        default: "body"
        }
    }
}

#if DEBUG
/// The same decision with its value read from the environment, ready to compare and to write down.
struct ResolvedToken: Equatable, Encodable {
    var property: SpecToken.Property
    var name: String
    var color: [Double]?
    var length: Double?
    var fontSize: Double?
    var lineHeight: Double?
    var fontWeight: Int?
}

extension SpecToken.Property: Encodable {}

extension SpecToken {
    @MainActor
    func resolved(in environment: EnvironmentValues) -> ResolvedToken {
        var result = ResolvedToken(property: property, name: name)
        switch value {
        case .color(let color):
            let rgb = color.resolve(in: environment)
            result.color = [rgb.red, rgb.green, rgb.blue, rgb.opacity].map(Double.init)
        case .length(let length):
            result.length = Double(length)
        case .font(let style, let weight):
            let category = UIContentSizeCategory(environment.dynamicTypeSize)
            let font = UIFont.preferredFont(
                forTextStyle: style.uiTextStyle,
                compatibleWith: UITraitCollection(preferredContentSizeCategory: category)
            )
            result.fontSize = Double(font.pointSize)
            result.lineHeight = Double(font.lineHeight + font.leading)
            result.fontWeight = weight?.specValue ?? (style == .headline ? 600 : 400)
        }
        return result
    }
}

extension Font.TextStyle {
    var uiTextStyle: UIFont.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}

extension Font.Weight {
    var specValue: Int {
        switch self {
        case .ultraLight: 100
        case .thin: 200
        case .light: 300
        case .medium: 500
        case .semibold: 600
        case .bold: 700
        case .heavy: 800
        case .black: 900
        default: 400
        }
    }
}
#endif
