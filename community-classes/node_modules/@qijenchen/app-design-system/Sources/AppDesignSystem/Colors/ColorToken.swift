import SpecRecorder
import SwiftUI

/// A colour in the Display P3 space.
struct P3: Equatable, Sendable {
    let red, green, blue, opacity: Double

    init(_ red: Double, _ green: Double, _ blue: Double, _ opacity: Double) {
        self.red = red
        self.green = green
        self.blue = blue
        self.opacity = opacity
    }
}

/// A colour that comes from the web design system. Use the system colours of iOS for backgrounds, text and separators.
public struct ColorToken: Equatable, Sendable {
    public let name: String
    /// The variable of the web design system that this colour was resolved from.
    public let source: String
    let light: P3
    let dark: P3
    /// While the person has Increase Contrast turned on. `nil` when the usual colour is strong enough.
    let lightIncreased: P3?
    let darkIncreased: P3?

    init(
        name: String, source: String, light: P3, dark: P3, lightIncreased: P3? = nil, darkIncreased: P3? = nil
    ) {
        self.name = name
        self.source = source
        self.light = light
        self.dark = dark
        self.lightIncreased = lightIncreased
        self.darkIncreased = darkIncreased
    }

    /// Follows light mode, dark mode and Increase Contrast by itself.
    public var color: Color {
        Color(uiColor: UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let increased = traits.accessibilityContrast == .high ? (isDark ? darkIncreased : lightIncreased) : nil
            let value = increased ?? (isDark ? dark : light)
            return UIColor(
                displayP3Red: value.red, green: value.green, blue: value.blue, alpha: value.opacity
            )
        })
    }
}

/// A colour with the name an engineer would type, so that what is drawn and what is reported cannot differ.
struct NamedColor {
    let name: String
    let color: Color

    init(_ name: String, _ color: Color) {
        self.name = name
        self.color = color
    }

    init(_ token: ColorToken) {
        self.init("ColorToken." + token.name, token.color)
    }

    /// The colours of iOS for text.
    static let label = NamedColor("Color(.label)", Color(.label))
    static let secondaryLabel = NamedColor("Color(.secondaryLabel)", Color(.secondaryLabel))
    static let secondary = NamedColor(".secondary", .secondary)
}

extension SpecToken {
    static func background(_ named: NamedColor) -> SpecToken { .background(named.name, named.color) }
    static func foreground(_ named: NamedColor) -> SpecToken { .foreground(named.name, named.color) }
}
