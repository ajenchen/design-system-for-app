import SpecRecorder
import SwiftUI

/// Where people write a comment: a text field on glass at the bottom of the screen that grows with the text, as in
/// Messages of iOS. Put it in `.safeAreaBar(edge: .bottom)`; the keyboard then moves it. In an app with tabs the page
/// hides a tab bar that is at the bottom: TabBar.spec.md. Rules: Comment.spec.md.
public struct CommentComposer<Buttons: View, Attachments: View>: View {
    @Binding private var text: String
    private let prompt: String
    private let isReply: Bool
    private let send: () -> Void
    private let buttons: Buttons
    private let attachments: Attachments

    @Environment(\.floatingEdge) private var edge
    @FocusState private var isFocused: Bool
    @State private var place = FloatingPlace()
    @ScaledMetric(relativeTo: .body) private var lineHeight = CommentField.lineHeight

    /// The button to send is 38 wide and 28 high: its symbol, and what iOS adds around it, 10 at the sides and 5 above
    /// and below.
    private let sendWidth: CGFloat = 38
    private let sendSymbol: CGFloat = 18
    private let sendMargin: CGFloat = 6
    /// Between a photo and the glass, and the line below it: `conversation-photo`.
    private let aroundPhoto: CGFloat = 6.67

    /// - Parameters:
    ///   - prompt: 「留言」, and 「回覆」 for a reply, unless you say something better.
    ///   - isReply: While `replyThread(item:thread:)` shows a comment. The keyboard opens by itself.
    ///   - send: Runs when there is something to send. Empty the text yourself.
    ///   - buttons: Before the field: a `Button`, a `Menu` or an `AddPhotosMenu`.
    ///   - attachments: What is going to be sent along, above the text: `AttachmentThumbnail`s.
    public init(
        text: Binding<String>,
        prompt: LocalizedStringResource? = nil,
        isReply: Bool = false,
        send: @escaping () -> Void,
        @ViewBuilder buttons: () -> Buttons = { EmptyView() },
        @ViewBuilder attachments: () -> Attachments = { EmptyView() }
    ) {
        let usual = isReply ? word("回覆", in: "Comment") : word("留言", in: "Comment")
        self.init(
            text: text, prompt: prompt.map { String(localized: $0) } ?? usual, isReply: isReply, send: send,
            buttons: buttons, attachments: attachments
        )
    }

    @_disfavoredOverload
    public init(
        text: Binding<String>,
        prompt: String,
        isReply: Bool = false,
        send: @escaping () -> Void,
        @ViewBuilder buttons: () -> Buttons = { EmptyView() },
        @ViewBuilder attachments: () -> Attachments = { EmptyView() }
    ) {
        _text = text
        self.prompt = prompt
        self.isReply = isReply
        self.send = send
        self.buttons = buttons()
        self.attachments = attachments()
    }

    public var body: some View {
        Group(subviews: attachments.environment(\.photoPlace, .field)) { attachments in
            GlassEffectContainer {
                // The plus of Messages stays beside the last line: `conversation-lines-6`.
                HStack(alignment: .lastLine, spacing: CommentField.gap) {
                    buttons
                        .menuStyle(.button)
                        // As large as in Messages, which no style of iOS is: `composer-button-size`.
                        .buttonStyle(RoundGlass(diameter: CommentField.radius * 2))
                    AsHighAsItsContent {
                        // Photos and words scroll as one, as in Messages: `photo-messages-field-lines`.
                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                if !attachments.isEmpty {
                                    ScrollView(.horizontal) {
                                        HStack { attachments }.padding(aroundPhoto)
                                    }
                                    Divider().padding(.horizontal)
                                }
                                CommentField(prompt: prompt, text: $text, isFocused: $isFocused)
                                    .staysInSight()
                                    .padding(.trailing, sendWidth + sendMargin)
                            }
                        }
                        // What a bar of ours writes for the cards of the page (`CardMargins`) is not for the field.
                        .contentMargins(.all, 0, for: .scrollContent)
                        .scrollBounceBehavior(.basedOnSize)
                        // As a `TextEditor` does. Other content that is scrolled closes the keyboard at once.
                        .scrollDismissesKeyboard(.interactively)
                    }
                    // The middle of the last line, for what stands beside it: `composer-send-bottom`.
                    .alignmentGuide(.lastLine) { [middle = CommentField.vertical + lineHeight / 2] in
                        $0[.bottom] - middle
                    }
                    .overlay(alignment: Alignment(horizontal: .trailing, vertical: .lastLine)) {
                        sendButton(canSend: !attachments.isEmpty || !text.allSatisfy(\.isWhitespace))
                    }
                    .onFieldGlass()
                    .spec(
                        "CommentComposer",
                        label: prompt,
                        tokens: [.cornerRadius("CommentField.radius", CommentField.radius), .font(.body)],
                        usage: "CommentComposer(text: $draft) { send() }"
                    )
                }
            }
        }
        // Only the distances move. A text field that is measured while it is animated keeps a wrong height.
        .animation(.default) { $0.padding(.horizontal, sides).padding(.bottom, sides - place.homeIndicator) }
        // Behind the padding, so that what is measured always ends where the safe area begins.
        .onFloatingPlaceChange { place = $0 }
        .onChange(of: isReply) { if isReply { isFocused = true } }
    }

    /// To the sides, and to the keyboard or the lower edge of the screen. On a phone the field gets wider for somebody
    /// who types, on iPad it does not: `conversation-lines-1`.
    private var sides: CGFloat {
        place.isAboveKeyboard && UIDevice.current.userInterfaceIdiom == .phone ? 16 : edge
    }

    private func sendButton(canSend: Bool) -> some View {
        Button(action: send) {
            // `composer-send-symbol`
            Image(systemName: "arrow.up").font(.body.weight(.heavy)).frame(width: sendSymbol, height: sendSymbol)
        }
        // "A button needs a hit region of at least 44x44 pt" (Buttons), and Messages draws it 38 by 28.
        .buttonStyle(SendButtonStyle())
        // As large as the button of Messages with every size of text.
        .dynamicTypeSize(.large)
        .accessibilityLabel(isReply ? word("傳送回覆", in: "Comment") : word("傳送", in: "Comment"))
        .accessibilityShowsLargeContentViewer()
        .padding(.trailing, sendMargin)
        .opacity(canSend ? 1 : 0)
        .disabled(!canSend)
        .animation(.default, value: canSend)
    }
}

/// The prominent button of iOS in the middle of its touch target. Where a finger came down beside the capsule, the field
/// behind it took the touch, and nothing was sent.
private struct SendButtonStyle: PrimitiveButtonStyle {
    /// Above the field the bar ends, and no finger reaches the button there. So its target begins where the field does.
    private let lower = CGFloat.touchTarget / 2 - CommentField.radius

    func makeBody(configuration: Configuration) -> some View {
        let small = Button(role: configuration.role) {} label: { configuration.label }
            .buttonStyle(.borderedProminent)
            // 28 high, as in Messages: `composer-send-height`.
            .controlSize(.small)
        TouchTargetButton(configuration: configuration) {
            small
        } look: {
            // Only to look at, as in `RowButtonStyle`.
            small.allowsHitTesting(false).accessibilityRepresentation { configuration.label }
                // What people see stays where Messages has it: `composer-send-bottom`.
                .offset(y: -lower)
        }
        // "A button needs a hit region of at least 44x44 pt" (Buttons).
        .offset(y: lower)
    }
}

/// A scroll view takes all the height there is. In this one it ends with its content.
struct AsHighAsItsContent: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let all = subviews[0].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: all.width, height: min(all.height, proposal.height ?? .infinity))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
