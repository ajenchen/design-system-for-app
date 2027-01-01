import SpecRecorder
import SwiftUI

/// The picture, initial or symbol that helps people recognise someone or something. Rules: Avatar.spec.md.
public struct Avatar: View {
    public enum Content {
        /// A picture. Without one a person has the initials of the name, and a thing the symbol of a photo.
        case image(Image?, name: String)
        /// A picture from the network. Until it is there, and when it cannot be loaded, the same as without a picture.
        case url(URL?, name: String)
        /// The initials of the name, as iOS shortens it. A company has a building.
        case name(String)
        /// What kind of thing it is. `hue` is the colour of its category.
        case symbol(String, hue: Hue? = nil)
    }

    /// A person is round. A thing (a project, a place, a piece of equipment) is a rounded square.
    public enum Shape: Sendable {
        case person, thing
    }

    public enum Size: Sendable {
        /// As wide as iOS makes the column of a symbol in a list. A symbol says only what kind of thing the row is.
        case inline
        /// Beside a recorded change, as in the activity of Pages.
        case activity
        /// Whose account it is, in the title bar, as in TestFlight. A bar does not become higher with the text.
        case bar
        /// A row of a person, and of a thing with two lines.
        case row
        /// The head of a detail screen, as the icon on the page of an app in the App Store.
        case header

        var diameter: CGFloat {
            switch self {
            case .inline: 24
            case .activity: 36
            case .bar: 44
            case .row: 45
            case .header: 118
            }
        }

        /// As far as iOS lets the symbol of a row grow at the largest text size (example `avatar-sizes-ios`).
        var largestDiameter: CGFloat { diameter * 1.9 }

        /// The corner of a thing, as a part of the diameter: a company in Contacts, and an icon in the App Store.
        var corner: CGFloat { self == .header ? 32 / 118 : 9 / 45 }
    }

    private let content: Content
    private let shape: Shape
    private let size: Size
    private let label: String?
    private var isKept = false

    @State private var cell = RowCell()
    @ScaledMetric private var scaledDiameter: CGFloat
    @Environment(\.redactionReasons) private var redactionReasons
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.isInRow) private var isInRow

    /// - Parameter label: What VoiceOver says, for an avatar that stands alone.
    public init(
        _ content: Content,
        shape: Shape = .person,
        size: Size = .row,
        label: LocalizedStringResource
    ) {
        self.init(content, shape: shape, size: size, label: String(localized: label))
    }

    /// - Parameter label: What VoiceOver says. Leave it out when the name is written next to the avatar.
    @_disfavoredOverload
    public init(
        _ content: Content,
        shape: Shape = .person,
        size: Size = .row,
        label: String? = nil
    ) {
        self.content = content
        self.shape = shape
        self.size = size
        self.label = label
        _scaledDiameter = ScaledMetric(wrappedValue: size.diameter, relativeTo: .body)
    }

    /// What a row writes where it has no room for the picture, and what VoiceOver says for it.
    var words: (written: String, spoken: String) {
        let name = if case .symbol = content { label ?? "" } else { spokenName }
        return (name, label ?? name)
    }

    public var body: some View {
        // At the largest text sizes Messages and Contacts leave it out of their rows, and the text has the whole width.
        if size == .inline, shape == .thing, case .symbol(let name, _) = content {
            kind(name)
        } else if isKept || isPhoto
            || !([.row, .activity].contains(size) && isInRow && dynamicTypeSize.isAccessibilitySize) {
            circleOrSquare
        }
    }

    /// For the people to choose from: iOS keeps their pictures at the largest text sizes, as large as at all others,
    /// `peoplepicker-ios-chosen`.
    func kept() -> Self {
        var avatar = self
        avatar.isKept = true
        return avatar
    }

    /// The symbol of a `Label` in a list, in the colour of its category: `avatar-inline-symbol`.
    private func kind(_ name: String) -> some View {
        Image(systemName: name)
            .symbolVariant(.fill)
            .foregroundStyle(RowStyle(look.foreground.color))
            .rowSymbol()
            .onGround(of: $cell)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label ?? "")
            .accessibilityHidden(label == nil)
            .spec("Avatar", label: spokenName, tokens: [.foreground(look.foreground)], usage: usage)
    }

    /// A photo of a thing says something of its own. One from the network keeps its place while it is not there yet.
    private var isPhoto: Bool {
        switch content {
        case .image(_?, _), .url(_?, _): shape == .thing
        default: false
        }
    }

    @ViewBuilder private var circleOrSquare: some View {
        let isPlaceholder = redactionReasons.contains(.placeholder)
        let look = isPlaceholder ? .plain : look
        // The head stands above the words at the largest text sizes, and is large enough.
        let diameter = switch size {
        case .header, .bar: size.diameter
        default: isKept ? size.diameter : min(scaledDiameter, size.largestDiameter)
        }
        let radius = shape == .person ? diameter / 2 : diameter * size.corner
        // The content is an overlay, so that a list does not take the initial for the text its separator starts at.
        Rectangle()
            .fill(look.background)
            .frame(width: diameter, height: diameter)
            .overlay {
                if !isPlaceholder { picture(diameter) }
            }
            .foregroundStyle(look.isPlain ? RowStyle(look.foreground.color) : RowStyle(always: look.foreground.color))
            .background(TintUnderlay(isTinted: !look.isPlain))
            .onGround(of: $cell)
            .clipShape(.rect(cornerRadius: radius, style: shape == .person ? .circular : .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label ?? "")
            .accessibilityHidden(label == nil)
            .spec(
                "Avatar",
                label: spokenName,
                tokens: [
                    .background(look.named),
                    .foreground(look.foreground),
                    .size("Avatar.Size.\(size)", diameter),
                    .cornerRadius(shape == .person ? "Avatar.Shape.person" : "Avatar.Shape.thing", radius),
                ],
                usage: usage
            )
    }

    private var look: Look {
        switch content {
        case .name: .contact
        case .url, .image(nil, _): shape == .thing ? .plain : .contact
        case .symbol(_, let hue?): .category(hue)
        case .symbol, .image: .plain
        }
    }

    /// What is behind the letters or the symbol, and their colour.
    private enum Look {
        case plain, contact, category(Hue)

        /// What Contacts and Messages draw behind everybody, from the top to the bottom. iOS has no name for it.
        private static let contactColors = [
            color(light: (169, 194, 226), dark: (87, 83, 104)),
            color(light: (116, 127, 185), dark: (48, 38, 73)),
        ]

        private static func color(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) -> Color {
            Color(uiColor: UIColor { traits in
                let (red, green, blue) = traits.userInterfaceStyle == .dark ? dark : light
                return UIColor(red: red / 255, green: green / 255, blue: blue / 255, alpha: 1)
            })
        }

        var background: AnyShapeStyle {
            switch self {
            case .plain: AnyShapeStyle(Color(.tertiarySystemFill))
            case .contact:
                AnyShapeStyle(LinearGradient(colors: Self.contactColors, startPoint: .top, endPoint: .bottom))
            case .category(let hue): AnyShapeStyle(hue.subtleBackground.color)
            }
        }

        var foreground: NamedColor {
            switch self {
            case .plain: .label
            case .contact: NamedColor("Color.white", .white)
            case .category(let hue): NamedColor(hue.subtleForeground)
            }
        }

        var named: NamedColor {
            switch self {
            case .plain: NamedColor("Color(.tertiarySystemFill)", Color(.tertiarySystemFill))
            case .contact: NamedColor("Avatar.Look.contact", Self.contactColors[0])
            case .category(let hue): NamedColor(hue.subtleBackground)
            }
        }

        var isPlain: Bool {
            if case .plain = self { true } else { false }
        }
    }

    @ViewBuilder private func picture(_ diameter: CGFloat) -> some View {
        switch content {
        case .image(let image?, _):
            face(image)
        case .url(let url, let name):
            ImageLoadedAgain(url: url) { phase, _ in
                if let image = phase.image {
                    face(image)
                } else {
                    stand(for: name, diameter)
                }
            }
        case .name where shape == .thing:
            company(diameter)
        case .image(nil, let name), .name(let name):
            stand(for: name, diameter)
        case .symbol(let name, _):
            symbol(name, diameter)
        }
    }

    /// A photo with inverted colours shows nobody, so it stays as it is: `Photo`.
    private func face(_ image: Image) -> some View {
        image.resizable().scaledToFill().accessibilityIgnoresInvertColors()
    }

    /// Without a picture: a person has initials, or an outline when they would be too long, as in Contacts. A thing
    /// says that a photo belongs there, as a place in Maps: `unreachable-maps-place-3-below-1`.
    @ViewBuilder private func stand(for name: String, _ diameter: CGFloat) -> some View {
        if shape == .thing {
            symbol("photo", diameter)
        } else if let initials = Self.initials(name) {
            letters(initials, diameter)
        } else {
            Image(systemName: "person.crop.circle.fill")
                .resizable()
                .foregroundStyle(.foreground, .clear)
        }
    }

    /// A company without a picture, as in Contacts. The building there is not public: `building.2.fill`, as high as
    /// that one.
    private func company(_ diameter: CGFloat) -> some View {
        Image(systemName: "building.2.fill")
            .resizable()
            .scaledToFit()
            .frame(width: diameter * 0.71, height: diameter * 0.71)
            // As low in its square, 10.7 from the upper edge and 5.7 from the lower one: `avatar-company-low`.
            .offset(y: diameter * 2.5 / 45)
    }

    /// The longer side is as long as the building of a company in Contacts.
    private func symbol(_ name: String, _ diameter: CGFloat) -> some View {
        Image(systemName: name)
            .resizable()
            .scaledToFit()
            // Filled, as the building of a company in Contacts: `people-contacts`.
            .symbolVariant(.fill)
            .frame(width: diameter * 0.615, height: diameter * 0.615)
    }

    /// As in Contacts: 24 in a circle of 45 for one letter and 21 for two, smaller when they are wider than 35. Its
    /// corners are a little rounder; iOS gives apps only letters without that or much rounder ones.
    private func letters(_ letters: String, _ diameter: CGFloat) -> some View {
        Text(letters)
            .font(.system(size: diameter * (letters.count == 1 ? 24 : 21) / 45, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: diameter * 35 / 45)
    }

    /// iOS knows how to shorten a name in each script: 「陳小明」 to the family name, Amy Chen to two letters, and 「小禾」
    /// stays whole.
    private static func initials(_ name: String) -> String? {
        // In a Chinese app the formatter puts the family name first in Latin letters too. Contacts does not.
        let isHan = name.unicodeScalars.contains { $0.properties.isIdeographic }
        let style = PersonNameComponents.FormatStyle(
            style: .abbreviated, locale: isHan ? .current : Locale(identifier: "en")
        )
        guard let short = try? PersonNameComponents(name).formatted(style), 1...2 ~= short.count else { return nil }
        return short
    }

    private var spokenName: String {
        switch content {
        case .image(_, let name), .url(_, let name), .name(let name): name
        case .symbol(let name, _): name
        }
    }

    private var usage: String {
        var arguments: [String]
        switch content {
        case .image(_, let name): arguments = [".image(…, name: \"\(name)\")"]
        case .url(_, let name): arguments = [".url(…, name: \"\(name)\")"]
        case .name(let name): arguments = [".name(\"\(name)\")"]
        case .symbol(let name, let hue):
            arguments = [".symbol(\"\(name)\"\(hue.map { ", hue: .\($0.rawValue)" } ?? ""))"]
        }
        if shape == .thing { arguments.append("shape: .thing") }
        if size != .row { arguments.append("size: .\(size)") }
        return "Avatar(\(arguments.joined(separator: ", ")))"
    }
}
