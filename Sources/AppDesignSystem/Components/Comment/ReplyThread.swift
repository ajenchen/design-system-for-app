import SwiftUI

extension EnvironmentValues {
    /// Whether these are the comments that stand in front of the page.
    @Entry var isReplyThread = false
}

extension View {
    /// Shows a comment and its replies while somebody answers, and blurs the page behind them, as in Messages. A tap
    /// beside them or the × in the bar at the top goes back. Write it on the list, before
    /// `.safeAreaBar(edge: .bottom)`, so that the `CommentComposer` stays in front. Rules: Comment.spec.md.
    /// - Parameters:
    ///   - item: The comment that is being answered.
    ///   - thread: The rows: the comment and its replies.
    public func replyThread<Item, Thread: View>(
        item: Binding<Item?>, @ViewBuilder thread: @escaping (Item) -> Thread
    ) -> some View {
        modifier(ReplyThread(item: item, thread: thread))
    }
}

private struct ReplyThread<Item, Thread: View>: ViewModifier {
    @Binding var item: Item?
    @ViewBuilder let thread: (Item) -> Thread

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(item != nil)
            .overlay {
                if let item {
                    List {
                        // A tap on a comment does not go back, only one beside it.
                        thread(item)
                            .environment(\.isReplyThread, true)
                            .onTapGesture {}
                    }
                    .columnMargins()
                    .modifier(EndsAtNewest())
                    // A blurred page behind the thread: https://support.apple.com/zh-tw/guide/iphone/iph82fb73ba3/ios
                    .scrollContentBackground(.hidden)
                    // "Use standard materials and effects" for "the content beneath Liquid Glass", here the field.
                    // Down to behind the keyboard: beside its round corners the page would be sharp again.
                    .background { Rectangle().fill(.regularMaterial).ignoresSafeArea() }
                    .onTapGesture(perform: leave)
                    .accessibilityAction(.escape, leave)
                }
            }
            .animation(.default, value: item != nil)
            .toolbar {
                if item != nil {
                    ToolbarItem(placement: .topBarTrailing) { Button(role: .close, action: leave) }
                }
            }
    }

    private func leave() { item = nil }
}

/// The newest reply stands above the field, also when the keyboard comes and when the field grows, as in Messages:
/// `conversation-sent`. A thread that has room as a whole begins at the top.
private struct EndsAtNewest: ViewModifier {
    @State private var room: CGFloat = 0

    func body(content: Content) -> some View {
        ScrollViewReader { list in
            content
                .onScrollGeometryChange(for: CGFloat.self) {
                    $0.containerSize.height - $0.contentInsets.top - $0.contentInsets.bottom
                } action: { room = $1 }
                .backgroundPreferenceValue(NewestReplyKey.self) { newest in
                    Color.clear
                        // The list has to know its rows first.
                        .onChange(of: newest, initial: true) { Task { newest?.show(list) } }
                        .onChange(of: room) { before, now in
                            if now < before { Task { withAnimation { newest?.show(list) } } }
                        }
                }
        }
    }
}
