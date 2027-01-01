import SpecRecorder
import SwiftUI

/// What one person said about something, as a row in a `List`. Rules: Comment.spec.md.
public struct Comment<Actions: View, Attachments: View>: View {
    private let text: AttributedString
    private let author: PersonItem
    private let date: Date
    private let status: CommentStatus
    private let actions: Actions
    private let attachments: Attachments

    /// Between two bubbles of one message, of which one may be a photo: `comment-photo-gap`.
    private let betweenBubbles: CGFloat = 4

    @Environment(\.today) private var today
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showsEarlier = false

    /// - Parameters:
    ///   - text: The name of a person in it is bold, as in Messages: `inlinePresentationIntent = .stronglyEmphasized`.
    ///   - actions: The buttons of the menu at the end, which also opens with a long press.
    ///   - attachments: Photos above the text, as in Messages, in an `AttachmentGrid`.
    public init(
        _ text: AttributedString,
        by author: PersonItem,
        at date: Date,
        status: CommentStatus = .posted,
        @ViewBuilder actions: () -> Actions = { EmptyView() },
        @ViewBuilder attachments: () -> Attachments = { EmptyView() }
    ) {
        self.text = text
        self.author = author
        self.date = date
        self.status = status
        self.actions = actions()
        self.attachments = attachments()
    }

    public init(
        _ text: String,
        by author: PersonItem,
        at date: Date,
        status: CommentStatus = .posted,
        @ViewBuilder actions: () -> Actions = { EmptyView() },
        @ViewBuilder attachments: () -> Attachments = { EmptyView() }
    ) {
        self.init(
            AttributedString(text), by: author, at: date, status: status, actions: actions, attachments: attachments
        )
    }

    public var body: some View {
        AuthoredRow(picture: author.avatar, name: author.name, details: time, isEdited: isEdited) {
            button
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                Group(subviews: attachments.environment(\.photoPlace, .comment)) { attachments in
                    VStack(alignment: .leading) { attachments }.pale(isEdited)
                    words.padding(.top, attachments.isEmpty ? 0 : betweenBubbles)
                }
                state
            }
        }
        .background { SentInSight(isSending: isSending).accessibilityHidden(true) }
        .paleBesideEdited()
        .contextMenu { if hasMenu { actions } }
        .accessibilityElement(children: .contain)
        .announcesFailure(hasFailed ? notDelivered : nil)
        .spec(
            "Comment",
            label: author.name,
            usage: "Comment(comment.text, by: comment.author, at: comment.date)"
        )
    }

    @ViewBuilder
    private var words: some View {
        if case .editing(let words, _, let send, let cancel) = status {
            EditedComment(words: words, send: send, cancel: cancel)
        } else if !text.characters.isEmpty {
            VStack(alignment: .leading, spacing: betweenBubbles) {
                if showsEarlier {
                    ForEach(Array(earlier.enumerated()), id: \.offset) { Text($0.element).pale(true) }
                }
                Text(text)
                    .spec(
                        "Text",
                        label: String(text.characters),
                        tokens: [.font(.body), .foreground("Color(.label)", Color(.label))]
                    )
            }
        }
    }

    private var earlier: [AttributedString] {
        switch status {
        case .edited(let earlier), .editing(_, let earlier, _, _): earlier
        default: []
        }
    }

    private var notDelivered: String { word("尚未送達", in: "Comment") }

    private var isEdited: Bool {
        if case .editing = status { true } else { false }
    }

    private var isSending: Bool {
        if case .sending = status { true } else { false }
    }

    private var hasFailed: Bool {
        if case .failed = status { true } else { false }
    }

    private var time: String {
        date.dayText(.numeric, withTime: true, today: today)
    }

    /// Below the comment, where Messages says “Delivered”, “Edited” and “Not Delivered”: `conversation-sent`.
    @ViewBuilder
    private var state: some View {
        switch status {
        case .sending: CommentState(word("傳送中", in: "Comment"))
        case .edited where earlier.isEmpty: CommentState(word("已編輯", in: "Comment"))
        case .edited: showOrHideEarlier
        case .editing where !earlier.isEmpty:
            edits.foregroundStyle(.tint).padding(.top, CommentState.gap).pale(true)
        // The mark beside it says the same to VoiceOver.
        case .failed: CommentState(notDelivered, hasFailed: true).accessibilityHidden(true)
        default: EmptyView()
        }
    }

    /// Blue, below the comment, as in Messages: https://support.apple.com/zh-tw/105083
    private var showOrHideEarlier: some View {
        Button { withAnimation { showsEarlier.toggle() } } label: { edits }
            .touchTarget()
            .padding(.top, CommentState.gap)
    }

    private var edits: some View {
        Text(showsEarlier && !isEdited ? word("隱藏編輯", in: "Comment") : word("已編輯", in: "Comment"))
            .font(.caption2.weight(.semibold))
    }

    private var hasMenu: Bool {
        if Actions.self == EmptyView.self { return false }
        return switch status {
        case .sending, .editing: false
        default: true
        }
    }

    /// Beside the name there is never more than one.
    @ViewBuilder
    private var button: some View {
        switch status {
        case .failed(let retry):
            FailureMark(
                label: notDelivered,
                reason: word("這則留言尚未送達。", in: "Comment"),
                retry: retry,
                others: actions
            )
        case .editing:
            // The time stays where it was. At the large sizes nothing stands beside it.
            if !dynamicTypeSize.isAccessibilitySize { ellipsis.hidden() }
        default:
            if hasMenu { menu }
        }
    }

    /// The menu is larger than its symbol and lies over the hidden one, which only keeps the room. `touchTarget()` does
    /// the same for a button.
    private var menu: some View {
        ellipsis
            .hidden()
            .overlay {
                Menu {
                    actions
                } label: {
                    ellipsis
                        // Grey, as the same button beside a comment of Pages:
                        // https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios
                        .foregroundStyle(RowStyle.value)
                        .inTouchTarget()
                }
                .accessibilityLabel(word("\(author.name)的留言選項", in: "Comment"))
            }
    }

    /// As a text it is as high as a line of words, so at the largest sizes it does not touch the line above it.
    private var ellipsis: some View {
        Text(Image(systemName: "ellipsis"))
    }
}

private struct CommentState: View {
    private let words: String
    private let hasFailed: Bool
    /// To the comment, as in Messages: `comment-state-gap`.
    static let gap: CGFloat = 6

    init(_ words: String, hasFailed: Bool = false) {
        self.words = words
        self.hasFailed = hasFailed
    }

    var body: some View {
        Text(words)
            .font(.caption2)
            .foregroundStyle(hasFailed ? RowStyle(ColorToken.errorText.color) : .value)
            .spec("Text", label: words, tokens: [.font(.caption2), colour])
            .padding(.top, Self.gap)
    }

    private var colour: SpecToken {
        hasFailed
            ? .foreground(NamedColor(.errorText))
            : .foreground("Color(.secondaryLabel)", Color(.secondaryLabel))
    }
}

/// How far a comment is on its way from the text field to everybody else, and what became of it.
public enum CommentStatus {
    case posted
    /// With the earlier versions, the oldest first, 「已編輯」 is a button that shows them, as in Messages.
    case edited(earlier: [AttributedString] = [])
    /// Its words stand in a field, × before it and ✓ behind it. Meanwhile write
    /// `.disabled(true)` on the other comments and on the `CommentComposer`.
    /// The earlier versions of one that was changed before stay out of the way, and 「已編輯」 stays below it.
    case editing(
        Binding<String>, earlier: [AttributedString] = [], send: @MainActor () -> Void,
        cancel: @MainActor () -> Void
    )
    /// Already in the list while it is on its way.
    case sending
    /// Leave out `retry` when sending it again cannot help.
    case failed(retry: (@MainActor () async -> Void)? = nil)
}
