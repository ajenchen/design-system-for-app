import SpecRecorder
import SwiftUI

/// Trial, not for the work branch.
@MainActor
public enum ItemHeaderTrial {
    /// The bar keeps its title while the name is seen.
    public static var hasNoPlace = false
}

/// The head of a page about one thing, as on the page of an app in the App Store: its picture, and beside it the name,
/// one short line and the button for what people come to do. Put it first in a `List` or `Form`, not inside a
/// `Section`: it is one.
///
/// On a page where people can change the name, give it the `text`: they write right where the name stands.
/// Rules: ItemHeader.spec.md.
public struct ItemHeader<Picture: View, Actions: View>: View {
    private let title: String
    private let text: Binding<String>?
    private let subtitle: String?
    private let picture: Picture
    private let actions: Actions
    private var focus: @MainActor (NameField) -> AnyView = { AnyView($0) }

    @State private var isNameVisible = true
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// - Parameters:
    ///   - subtitle: Something short, such as who it is from. A description is a section of its own below.
    ///   - picture: An `Avatar`. One of this very thing is `.header`, one that only says which kind it is `.inline`.
    ///   - actions: One button with `.buttonStyle(.borderedProminent)`. After it is done it says what comes next. One
    ///     that cancels is `.bordered`. The other actions of the page are in the toolbar.
    public init(
        _ title: LocalizedStringResource,
        subtitle: LocalizedStringResource? = nil,
        @ViewBuilder picture: () -> Picture = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.init(
            String(localized: title), subtitle: subtitle.map { String(localized: $0) }, picture: picture,
            actions: actions
        )
    }

    @_disfavoredOverload
    public init(
        _ title: String,
        subtitle: String? = nil,
        @ViewBuilder picture: () -> Picture = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.init(title: title, text: nil, subtitle: subtitle, picture: picture(), actions: actions())
    }

    /// - Parameters:
    ///   - title: What the name is called, such as 「標題」. It stands there while the name is empty.
    ///   - text: The name.
    public init(
        _ title: LocalizedStringResource,
        text: Binding<String>,
        subtitle: LocalizedStringResource? = nil,
        @ViewBuilder picture: () -> Picture = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.init(
            String(localized: title), text: text, subtitle: subtitle.map { String(localized: $0) }, picture: picture,
            actions: actions
        )
    }

    @_disfavoredOverload
    public init(
        _ title: String,
        text: Binding<String>,
        subtitle: String? = nil,
        @ViewBuilder picture: () -> Picture = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.init(title: title, text: text, subtitle: subtitle, picture: picture(), actions: actions())
    }

    private init(title: String, text: Binding<String>?, subtitle: String?, picture: Picture, actions: Actions) {
        self.title = title
        self.text = text
        self.subtitle = subtitle
        self.picture = picture
        self.actions = actions
    }

    /// Whether people are writing the name, as on a `TextField`. It is said to the name itself, because a list does not
    /// see what the header says to it once something follows: it would get a card.
    public func focused(_ condition: FocusState<Bool>.Binding) -> Self {
        with { AnyView($0.focused(condition)) }
    }

    /// The same for a page with more than one field.
    public func focused<Value: Hashable>(_ binding: FocusState<Value>.Binding, equals value: Value) -> Self {
        with { AnyView($0.focused(binding, equals: value)) }
    }

    private func with(_ focus: @escaping @MainActor (NameField) -> AnyView) -> Self {
        var copy = self
        copy.focus = focus
        return copy
    }

    public var body: some View {
        // It begins where the cards below begin: https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios
        // And it belongs to no card, so the next one is as far away as from another card: `cards-apart`.
        // The list sees what is said to it only when nothing follows.
        if text == nil {
            // The title of a section, because a row is cut at the round corners of its card, even without one.
            Section {} header: { content.listRowInsets([.horizontal, .bottom], 0) }
        } else {
            // In such a title iOS puts the keyboard away in the third line, and what people write after that is lost:
            // `iosfaults-writing-in-title`. So this is a row, and as wide as the list, where no corner cuts it. Half of
            // the distance to the card belongs to it, and it is never so low that iOS would make it higher.
            Section {
                // Without a card and a line: https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios
                // And it stands where the title of a section stands: `testNameIsWrittenInPlace`.
                content
                    .pageMargins()
                    .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: BarMetrics.toCard / 2, trailing: 0))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            .listSectionMargins(.all, 0)
        }
    }

    private var content: some View {
        arrangement {
            picture.rowSymbols(before: .title2, font: Self.nameFont)
            VStack(alignment: .leading, spacing: 0) {
                texts
                if Actions.self != EmptyView.self {
                    // Down to the lower edge of the picture.
                    Spacer()
                    actions
                }
            }
        }
        // The words get the height of the picture, and a long name makes both of them higher.
        .fixedSize(horizontal: false, vertical: true)
        .spec("ItemHeader", label: name, tokens: [.spacing("ItemHeader.gap", RowMetrics.pictureToText)], usage: usage)
        // The bar shows the name only once this one has scrolled away. The back button and VoiceOver keep it. Until then
        // its place is empty, as in Settings, General. Without a title an open iPhone Duo would take the whole bar away.
        .toolbar {
            if isNameVisible, !ItemHeaderTrial.hasNoPlace {
                ToolbarItem(placement: .principal) { Color.clear }
            }
        }
    }

    private static var nameFont: Font { .title2.weight(.semibold) }

    /// At the largest text sizes there is no room for words beside the picture.
    private var arrangement: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading))
            // Name and picture begin at one height, the page of an app: `testStandsAsInTheAppStore`.
            : AnyLayout(HStackLayout(alignment: .top, spacing: RowMetrics.pictureToText))
    }

    private var usage: String {
        let binding = text == nil ? [] : ["text: $name"]
        let arguments = ["\"\(title)\""] + binding + (subtitle.map { ["subtitle: \"\($0)\""] } ?? [])
        return "ItemHeader(\(arguments.joined(separator: ", ")))" + (Picture.self == EmptyView.self ? "" : " { … }")
            + (Actions.self == EmptyView.self ? "" : " actions: { … }")
    }

    private var name: String { text?.wrappedValue ?? title }

    private var texts: some View {
        VStack(alignment: .leading, spacing: RowMetrics.titleToNote) {
            Group {
                if let text {
                    focus(NameField(title, text: text))
                } else {
                    Text(title).accessibilityAddTraits(.isHeader)
                }
            }
            .font(Self.nameFont)
            // Not as grey as the title of a section.
            .foregroundStyle(Color.primary)
            .onScrollVisibilityChange(threshold: 0.1) { isNameVisible = $0 }
            .spec(
                "Text", label: name,
                tokens: [.font(.title2, weight: .semibold), .foreground(".primary", .primary)]
            )
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Color.secondary)
                    // The field above it says too late how high it is, and this line would be cut.
                    .fixedSize(horizontal: false, vertical: true)
                    .spec(
                        "Text", label: subtitle,
                        tokens: [.font(.subheadline), .foreground(".secondary", .secondary)]
                    )
            }
        }
    }
}
