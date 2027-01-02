import SpecRecorder
import SwiftUI
import UIKit

/// A row people scan: something to recognise it by, a title with an optional subtitle, and one fact at the end. Put it
/// in a `List`, and in a `NavigationLink` when it opens a page. Margins, separators, the arrow and the pressed look
/// stay with iOS, and `.rows(…)` on the list says how all its rows stand. Rules: ItemRow.spec.md.
public struct ItemRow<Leading: View, Details: View, Trailing: View>: View {
    private let title: String
    private let subtitle: String?
    private let value: String?
    private let tag: Tag?
    private let people: [Avatar]?
    private let isUnread: Bool?
    private let priority: ItemPriority?
    private let leading: Leading
    private let details: Details
    private let trailing: Trailing
    /// Whether this kind of row can have something beside its name and text below it.
    private let isFromTop: Bool
    private var isWrapped = false
    @Environment(\.rowIsAvailable) private var rowIsAvailable
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// All rows of a list are written once, so what is written says what this kind of row can have: with a `value`, a
    /// `tag` or `people` beside the title and text below it, they stand from the top. For a row that has none of them
    /// give `nil`, and `[]` for people.
    ///
    /// Something at the start only: `ItemRow("…") { Avatar(…) }`.
    /// At the end only: `ItemRow("…", trailing: { Button(…) })`.
    /// - Parameters:
    ///   - value: Something short that people compare from row to row, such as a time, at the end of the row.
    ///   - tag: Its state or its priority, at the same place.
    ///   - people: Whose it is, at the same place: an `Avatar` in its `.inline` size for each, with what VoiceOver says
    ///     as its `label`. The largest text leaves no room for them: there the row writes their names as its last line.
    ///   - isUnread: For what people receive and have to read. `true` puts a dot in the margin before the row. Give
    ///     `false` to what they have read: all rows of this kind look as in Mail and Messages. Only in a `List` whose
    ///     style is `.plain`, `.insetGrouped` or `.sidebar`: outside of a list there is no margin, and so no dot.
    ///   - priority: One to three exclamation marks before the title, as in Reminders.
    ///   - details: More lines below the subtitle, such as a message. Then the subtitle is its subject.
    ///   - trailing: A control for the whole row. A `Button` gets the look that it has in TestFlight by itself.
    public init(
        _ title: LocalizedStringResource,
        subtitle: LocalizedStringResource? = ItemRowUnused.resource,
        value: String? = ItemRowUnused.text,
        tag: Tag? = .unused,
        people: [Avatar]? = nil,
        isUnread: Bool? = nil,
        priority: ItemPriority? = nil,
        @ViewBuilder leading: () -> Leading = { EmptyView() },
        @ViewBuilder details: () -> Details = { EmptyView() },
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.init(
            String(localized: title), subtitle: subtitle.map { String(localized: $0) }, value: value, tag: tag,
            people: people, isUnread: isUnread, priority: priority, leading: leading, details: details,
            trailing: trailing
        )
    }

    @_disfavoredOverload
    public init(
        _ title: String,
        subtitle: String? = ItemRowUnused.text,
        value: String? = ItemRowUnused.text,
        tag: Tag? = .unused,
        people: [Avatar]? = nil,
        isUnread: Bool? = nil,
        priority: ItemPriority? = nil,
        @ViewBuilder leading: () -> Leading = { EmptyView() },
        @ViewBuilder details: () -> Details = { EmptyView() },
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        let hasNote = subtitle != ItemRowUnused.text || Details.self != EmptyView.self
        let hasSupplement = value != ItemRowUnused.text || tag?.isUnused != true || people != nil
        isFromTop = hasNote && hasSupplement
        self.title = title
        self.subtitle = subtitle == ItemRowUnused.text ? nil : subtitle
        self.value = value == ItemRowUnused.text ? nil : value
        self.tag = tag?.isUnused == true ? nil : tag
        self.people = people?.isEmpty == true ? nil : people
        self.isUnread = isUnread
        self.priority = priority
        self.leading = leading()
        self.details = details()
        self.trailing = trailing()
    }

    public var body: some View {
        RowStack(isFromTop ? .fromTop : isWrapped ? .alone : .asInList, isUnread: isUnread) {
            // Each view by itself: views that share one part would stand in the middle of it.
            ForEach(subviews: leading.environment(\.photoIsInRow, true)) { $0.rowPart(.picture) }
            titleText.rowPart(.name)
            valueText.lineLimit(1).rowPart(.supplement)
            tag.rowPart(.tag)
            faces
            subtitleText.rowPart(.note)
            ForEach(subviews: details.font(.subheadline).foregroundStyle(rowIsAvailable ? .secondary : .tertiary)) {
                $0.rowPart(.note)
            }
            namesOfPeople.rowPart(.note)
            // As in the list of TestFlight: https://apps.apple.com/tw/app/id899247664
            ForEach(subviews: trailing.buttonStyle(RowButtonStyle())) { $0.rowPart(.control) }
        }
        .accessibilityElement(children: .combine)
        .spec("ItemRow", label: title, tokens: [.spacing("ItemRow.gap", RowMetrics.pictureToText)], usage: usage)
        .linkArrow(as: DragTrial.without.contains("arrow") ? nil : isFromTop ? .fromTop : .asInList)
    }

    /// What people receive has its name in semibold, read or not: Mail, Messages, Phone.
    private var weight: Font.Weight? { isUnread == nil ? nil : .semibold }

    private var titleText: some View {
        MarkedTitle(title: title, priority: priority)
            .fontWeight(weight)
            .spec("Text", label: title, tokens: [.font(.body, weight: weight), .foreground(".primary", .primary)])
    }

    @ViewBuilder private var valueText: some View {
        if let value {
            Text(value)
                .font(.subheadline)
                .foregroundStyle(RowStyle.value)
                .spec(
                    "Text", label: value,
                    tokens: [.font(.subheadline), .foreground("Color(.secondaryLabel)", Color(.secondaryLabel))]
                )
        }
    }

    @ViewBuilder private var faces: some View {
        if let people, !dynamicTypeSize.isAccessibilitySize {
            let font = UIFont.TextStyle.body.font(at: dynamicTypeSize)
            OverlappingAvatars(people)
                // Without letters it has no line to stand on, so its middle is the one of the name's first line:
                // `testFaceStandsOnTheFirstLine`.
                .alignmentGuide(.firstTextBaseline) { $0.height / 2 + font.ascender - font.lineHeight / 2 }
                .rowPart(.supplement)
        }
    }

    /// Instead of the faces, below everything else: at the largest text sizes Messages puts what stands beside a name
    /// below it, `people-messages-largest`.
    @ViewBuilder private var namesOfPeople: some View {
        if let people, dynamicTypeSize.isAccessibilitySize {
            Text(people.written)
                .font(.subheadline)
                .foregroundStyle(rowIsAvailable ? .secondary : .tertiary)
                .accessibilityLabel(people.spoken)
                .spec(
                    "Text", label: people.written,
                    tokens: [.font(.subheadline), .foreground(".secondary", .secondary)]
                )
        }
    }

    /// Above the text of a message stands its subject, as black as the name in Mail.
    private var isSubject: Bool { isUnread != nil && Details.self != EmptyView.self }

    @ViewBuilder private var subtitleText: some View {
        if let subtitle {
            let style: HierarchicalShapeStyle = isSubject ? .primary : .secondary
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(rowIsAvailable ? style : .tertiary)
                .spec(
                    "Text", label: subtitle,
                    tokens: [
                        .font(.subheadline),
                        isSubject ? .foreground(".primary", .primary) : .foreground(".secondary", .secondary),
                    ]
                )
        }
    }

    private var usage: String {
        var arguments = ["\"\(title)\""]
        if let subtitle { arguments.append("subtitle: \"\(subtitle)\"") }
        if let value { arguments.append("value: \"\(value)\"") }
        if tag != nil { arguments.append("tag: Tag(…)") }
        if let people { arguments.append("people: [\(people.map { _ in "Avatar(…)" }.joined(separator: ", "))]") }
        if let isUnread { arguments.append("isUnread: \(isUnread)") }
        if let priority { arguments.append("priority: .\(["low", "medium", "high"][priority.marks - 1])") }
        // Only the first closure may go without its name, and only when it stands at the start.
        let named = [("details", Details.self != EmptyView.self), ("trailing", Trailing.self != EmptyView.self)]
            .filter { $0.1 }
            .map { "\($0.0): { … }" }
        guard Leading.self != EmptyView.self else { return "ItemRow(\((arguments + named).joined(separator: ", ")))" }
        return (["ItemRow(\(arguments.joined(separator: ", "))) { … }"] + named).joined(separator: " ")
    }
}

extension ItemRow {
    /// For a row whose words can be read nowhere else. They go on in the next line, in a centred list too, and a row
    /// with more of them than fit beside its picture begins at the top. One with few words stands as without this.
    func wrapped() -> Self {
        var row = self
        row.isWrapped = true
        return row
    }
}

/// The marks are a part of the text, in the colour of the app, as Reminders gives them the colour of their list. On that
/// colour they are as white as the name. A `RowStyle` inside a text does not see on what the text stands.
private struct MarkedTitle: View {
    let title: String
    let priority: ItemPriority?
    @Environment(\.backgroundProminence) private var prominence

    var body: Text {
        guard let priority else { return Text(title) }
        let marks = Text(verbatim: String(repeating: "!", count: priority.marks))
            .accessibilityLabel(priority.label)
        return Text("\(prominence == .increased ? marks : marks.foregroundStyle(Color.accentColor)) \(title)")
    }
}

/// How much the thing in a row matters, with the three levels of Reminders. VoiceOver says `label` for the marks.
public struct ItemPriority: Sendable {
    let marks: Int
    let label: String

    public static var low: Self { low(label: word("重要性低", in: "ItemRow")) }
    public static var medium: Self { medium(label: word("重要性中", in: "ItemRow")) }
    public static var high: Self { high(label: word("重要性高", in: "ItemRow")) }

    /// For levels that have other names in your app, such as 「優先順序最高」.
    public static func low(label: String) -> Self { Self(marks: 1, label: label) }
    public static func medium(label: String) -> Self { Self(marks: 2, label: label) }
    public static func high(label: String) -> Self { Self(marks: 3, label: label) }
}

/// What stands for "nobody wrote it down" in a call of `ItemRow`: a character that no text has.
@usableFromInline
enum ItemRowUnused {
    @usableFromInline static let text = "\u{E000}"
    @usableFromInline static let resource = LocalizedStringResource(String.LocalizationValue(text))
}
