import SpecRecorder
import SwiftUI

/// A short, read-only label that sorts something or shows its state. Rules: Tag.spec.md.
public struct Tag: View {
    private let title: String
    private let systemImage: String?
    private let hue: Hue?
    private let label: String?

    // The measures of a token in a search field of iOS. They do not grow with the text there either.
    private let side: CGFloat = 4
    private let vertical: CGFloat = 2
    private let radius: CGFloat = 4

    @State private var cell = RowCell()
    @Environment(\.redactionReasons) private var redactionReasons

    /// - Parameters:
    ///   - hue: One of the 12 hues that sort things, or `nil` for the neutral look.
    ///   - label: What VoiceOver says when the title alone says too little: 「名額已滿」 for 「滿」.
    public init(
        _ title: LocalizedStringResource, systemImage: String? = nil, hue: Hue? = nil,
        label: LocalizedStringResource? = nil
    ) {
        self.init(
            String(localized: title), systemImage: systemImage, hue: hue, label: label.map { String(localized: $0) }
        )
    }

    @_disfavoredOverload
    public init(_ title: String, systemImage: String? = nil, hue: Hue? = nil, label: String? = nil) {
        self.title = title
        self.systemImage = systemImage
        self.hue = hue
        self.label = label
    }

    /// What `ItemRow` takes for a tag that nobody wrote down, which is not the same as `nil`.
    @usableFromInline static let unused = Tag(ItemRowUnused.text)

    var isUnused: Bool { title == ItemRowUnused.text }

    public var body: some View {
        let background = backgroundColor
        let foreground = foregroundColor
        let shape = RoundedRectangle(cornerRadius: radius)
        text
            .writingDirection(strategy: .layoutBased)
            // As large as the symbol in a token of iOS: tag-symbol-width.
            .imageScale(.small)
            .specContent()
            .padding(.horizontal, side)
            .padding(.vertical, vertical)
            .foregroundStyle(shownHue == nil ? RowStyle(foreground.color) : RowStyle(always: foreground.color))
            .background(background.color, in: shape)
            .background(TintUnderlay(isTinted: shownHue != nil), in: shape)
            .onGround(of: $cell)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label ?? title)
            .accessibilityAddTraits(.isStaticText)
            .spec(
                "Tag",
                label: title,
                tokens: [
                    .background(background),
                    .foreground(foreground),
                    .font(.body),
                    .cornerRadius("Tag.radius", radius),
                ],
                usage: usage
            )
    }

    /// A symbol in a text stands a space away from the words. In a token of iOS that room stays the same when the text
    /// grows, so the space keeps the usual size of the body: `tag-token-symbol`.
    private var text: Text {
        guard let systemImage else { return Text(title) }
        let space = Text(verbatim: " ").font(.system(size: 17))
        return Text("\(Image(systemName: systemImage))\(space)\(title)")
    }

    /// A row that is still loading does not know its state yet, so it is grey, as its picture is.
    private var shownHue: Hue? { redactionReasons.contains(.placeholder) ? nil : hue }

    private var backgroundColor: NamedColor {
        if let shownHue { return NamedColor(shownHue.subtleBackground) }
        return NamedColor("Color(.secondarySystemFill)", Color(.secondarySystemFill))
    }

    private var foregroundColor: NamedColor {
        if let shownHue { return NamedColor(shownHue.subtleForeground) }
        return .label
    }

    private var usage: String {
        var arguments = ["\"\(title)\""]
        if let systemImage { arguments.append("systemImage: \"\(systemImage)\"") }
        if let hue { arguments.append("hue: .\(hue)") }
        if let label { arguments.append("label: \"\(label)\"") }
        return "Tag(\(arguments.joined(separator: ", ")))"
    }
}
