import SwiftUI

/// The field of Messages, for a new comment and for one that is being changed: the text, the round buttons beside it,
/// and the glass around it. Rules: Comment.spec.md.
struct CommentField: View {
    /// With one line of the usual size the glass is 40 high, and its corner half of that.
    static let radius: CGFloat = 20
    /// Between the glass and a round button.
    static let gap: CGFloat = 12
    /// Above and below the text.
    static let vertical: CGFloat = 9.5
    /// What iOS gives a text field with one line of these letters.
    static let lineHeight: CGFloat = 21

    let prompt: String
    @Binding var text: String
    let isFocused: FocusState<Bool>.Binding

    var body: some View {
        TextField(prompt, text: $text, axis: .vertical)
            // The lines of Messages are 20 apart, those of `.body` 22: `composer-three-lines`.
            .font(.body.leading(.tight))
            .accessibilityLabel(prompt)
            .focused(isFocused)
            .padding(.leading)
            .padding(.vertical, Self.vertical)
    }
}

extension View {
    /// Everything that is in the field, on its glass.
    func onFieldGlass() -> some View {
        // Photos that are scrolled do not reach over the corners of the glass.
        clipShape(.rect(cornerRadius: CommentField.radius, style: .continuous))
            .paleBesideEdited()
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: CommentField.radius, style: .continuous))
    }

    /// Paler than the comment that is being changed. In Apple's picture of Messages, between 46 and 63 % are left.
    func pale(_ isPale: Bool) -> some View {
        // As pale as `.secondary` is on `.primary`.
        opacity(isPale ? 0.5 : 1)
    }

    /// Whatever is disabled while one comment is being changed is what is not being changed.
    func paleBesideEdited() -> some View { modifier(PaleBesideEdited()) }
}

private struct PaleBesideEdited: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View { content.pale(!isEnabled) }
}

/// The round button beside the field of Messages, with every size of text the same.
struct RoundGlass: ButtonStyle {
    let diameter: CGFloat
    var symbolSize: CGFloat = 19
    var isProminent = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .font(.system(size: symbolSize))
            .foregroundStyle(symbol)
            // The plus of Messages, while a message is being changed, is as pale as everything else.
            .pale(!isProminent && !isEnabled)
            .frame(width: diameter, height: diameter)
            // “A button needs a hit region of at least 44x44 pt” (Buttons), and Messages draws it smaller.
            .contentShape(.interaction, Circle().inset(by: min(0, (diameter - .touchTarget) / 2)))
            // The ✓ to send an edited message: https://support.apple.com/zh-tw/guide/iphone/iphe67195653/ios
            .glassEffect(.regular.tint(isTinted ? .accentColor : nil).interactive(), in: .circle)
            .accessibilityShowsLargeContentViewer()
    }

    private var isTinted: Bool { isProminent && isEnabled }

    private var symbol: AnyShapeStyle {
        guard isProminent else { return AnyShapeStyle(Color(.label)) }
        // As pale as a round button of iOS that is disabled, 「更多」 in `files-select`.
        return isEnabled ? AnyShapeStyle(Color.white) : AnyShapeStyle(Color.primary.tertiary)
    }
}

/// The comment that is being changed: its words in the field, × before it and ✓ behind it.
struct EditedComment: View {
    @Binding var words: String
    /// Somebody has just chosen to change it.
    @Binding var begins: Bool
    let send: @MainActor () -> Void
    let cancel: @MainActor () -> Void

    /// In Apple's picture of Messages, where the round button beside the other field is 40.
    private let diameter: CGFloat = 38
    private let symbolSize: CGFloat = 20

    @FocusState private var isFocused: Bool
    @ScaledMetric(relativeTo: .body) private var picture = Avatar.Size.row.diameter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Beside several lines the buttons stand in the middle.
        HStack(spacing: CommentField.gap) {
            Button(role: .cancel, action: cancel) { Image(systemName: "xmark") }
                // As in https://support.apple.com/zh-tw/guide/iphone/iphe67195653/ios
                .buttonStyle(RoundGlass(diameter: diameter, symbolSize: symbolSize))
                .accessibilityLabel(word("取消編輯", in: "Comment"))
                .threadStop()
            CommentField(prompt: word("留言", in: "Comment"), text: written, isFocused: $isFocused)
                .padding(.trailing)
                .onFieldGlass()
                .staysInSight()
            Button(role: .confirm, action: send) { Image(systemName: "checkmark") }
                // As in https://support.apple.com/zh-tw/guide/iphone/iphe67195653/ios
                .buttonStyle(RoundGlass(diameter: diameter, symbolSize: symbolSize, isProminent: true))
                .accessibilityLabel(word("傳送編輯項目", in: "Comment"))
                .disabled(words.allSatisfy(\.isWhitespace))
        }
        .padding(.leading, -beforeWords)
        // A list runs this again when the row is scrolled back. Whoever had closed the keyboard got it once more.
        .task(id: begins) {
            guard begins else { return }
            isFocused = true
            begins = false
        }
    }

    /// When × or ✓ has taken the words away, iOS writes that into them once more, and the change would begin again.
    private var written: Binding<String> {
        Binding { words } set: { if $0 != words { words = $0 } }
    }

    /// The × stands where the avatar was, on the middle of the avatars around it, as those of different sizes do in
    /// Messages: https://support.apple.com/zh-tw/guide/iphone/iph6c75e9c87/ios. At the large sizes there was none.
    private var beforeWords: CGFloat {
        dynamicTypeSize.isAccessibilitySize
            ? 0 : (min(picture, Avatar.Size.row.largestDiameter) + diameter) / 2 + RowMetrics.pictureToText
    }
}

extension VerticalAlignment {
    /// The middle of the last line that somebody wrote. The buttons beside it stand there.
    private enum LastLine: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }

    static let lastLine = VerticalAlignment(LastLine.self)
}
