import SwiftUI

/// Something that was just done and can be taken back. Rules: Undo.spec.md.
///
///     @State private var undos: [Undo] = []
///
///     List { … }
///         .searchable(text: $text)
///         .undoButton($undos)
///
///     undos.append(Undo("移除") { restore() })
public struct Undo {
    let id = UUID()
    let name: String
    let action: @MainActor () -> Void

    /// - Parameters:
    ///   - name: What was done, without 還原: 移除, 狀態, 3件. The button writes 還原 before it, and so does iOS when it
    ///     asks after a shake.
    ///   - action: Puts everything back as it was.
    public init(_ name: LocalizedStringResource, action: @escaping @MainActor () -> Void) {
        self.init(String(localized: name), action: action)
    }

    @_disfavoredOverload
    public init(_ name: String, action: @escaping @MainActor () -> Void) {
        self.name = name
        self.action = action
    }
}

public extension View {
    /// A button in the title bar that takes back what was done last, then what was done before that. It is there as
    /// long as there is something to take back, and as long as it is there, shaking the iPhone, three fingers and ⌘Z
    /// take back the same. Put it on the page inside its `NavigationStack`, and after `.searchable`: otherwise iOS
    /// takes the title bar away during a search, and the button with it.
    func undoButton(_ undos: Binding<[Undo]>) -> some View {
        toolbar { UndoButton(undos: undos) }
            .searchPresentationToolbarBehavior(.avoidHidingContent)
            .modifier(UndoOfIOS(undos: undos))
    }

    /// - Parameter others: What the title bar has besides, instead of a `.toolbar` of its own, each one with
    ///   `placement: .topBarTrailing`: iOS puts what names no place before everything else. The button comes before
    ///   them, as in Notes, so nothing moves under a finger when it appears.
    func undoButton(
        _ undos: Binding<[Undo]>, @ToolbarContentBuilder before others: () -> some ToolbarContent
    ) -> some View {
        toolbar {
            UndoButton(undos: undos)
            others()
        }
        .searchPresentationToolbarBehavior(.avoidHidingContent)
        .modifier(UndoOfIOS(undos: undos))
    }
}

private struct UndoButton: ToolbarContent {
    @Binding var undos: [Undo]

    var body: some ToolbarContent {
        if let undo = undos.last {
            ToolbarItem(placement: .topBarTrailing) {
                // Not `undoManager.undo()`: two pages side by side share the one of their window, and the button of one
                // would take back what was done on the other.
                Button(word("還原\(undo.name)", in: "Undo"), systemImage: "arrow.uturn.backward") {
                    $undos.takeBackLast()
                }
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
        }
    }
}

/// iOS knows at any time what the button would take back, and nothing else of this page. A text field keeps an undo
/// manager of its own, so what is being written comes first.
private struct UndoOfIOS: ViewModifier {
    private final class Page {
        var isShown = false
    }

    @Binding var undos: [Undo]
    @State private var page = Page()
    @Environment(\.undoManager) private var undoManager

    func body(content: Content) -> some View {
        content
            .onAppear {
                page.isShown = true
                offer()
            }
            .onDisappear {
                page.isShown = false
                offer()
            }
            .onChange(of: undos.last?.id) { offer() }
            .onChange(of: undoManager) { before, _ in
                before?.removeAllActions(withTarget: page)
                offer()
            }
    }

    private func offer() {
        undoManager?.removeAllActions(withTarget: page)
        guard page.isShown, let undo = undos.last else { return }
        undoManager?.registerUndo(withTarget: page) { _ in $undos.takeBackLast() }
        undoManager?.setActionName(undo.name)
    }
}

private extension Binding<[Undo]> {
    @MainActor
    func takeBackLast() {
        wrappedValue.popLast()?.action()
    }
}
