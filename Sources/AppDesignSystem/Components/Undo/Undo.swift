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
    @State private var isCovered = false
    @Environment(\.undoManager) private var undoManager

    func body(content: Content) -> some View {
        content
            .background {
                ShakeListener(hasUndo: !undos.isEmpty && !isCovered) { isCovered = $0 }.accessibilityHidden(true)
            }
            .onAppear {
                page.isShown = true
                offer()
            }
            .onDisappear {
                page.isShown = false
                offer()
            }
            .onChange(of: undos.last?.id) { offer() }
            .onChange(of: isCovered) { offer() }
            .onChange(of: undoManager) { before, _ in
                before?.removeAllActions(withTarget: page)
                offer()
            }
    }

    private func offer() {
        undoManager?.removeAllActions(withTarget: page)
        guard page.isShown, !isCovered, let undo = undos.last else { return }
        undoManager?.registerUndo(withTarget: page) { _ in $undos.takeBackLast() }
        undoManager?.setActionName(undo.name)
    }
}

/// iOS starts at the first responder when it looks for what a shake or three fingers take back, and asks nothing where
/// there is none: on every page where nobody writes. Apple has the page itself become it. This view does, as long as
/// there is something to take back, and never takes it from a field. It also tells when a sheet covers the page: what is
/// taken back then would change where nobody sees it.
struct ShakeListener: UIViewRepresentable {
    let hasUndo: Bool
    let coveredChanged: @MainActor (Bool) -> Void

    func makeUIView(context: Context) -> Responder { Responder() }

    func updateUIView(_ view: Responder, context: Context) {
        view.hasUndo = hasUndo
        view.coveredChanged = coveredChanged
    }

    final class Responder: UIView {
        private static let hasLeft = Notification.Name("AppDesignSystem.ShakeListener.hasLeft")

        var hasUndo = false { didSet { if hasUndo != oldValue { listen() } } }

        var coveredChanged: (@MainActor (Bool) -> Void)?
        private var wasCovered = false

        override var canBecomeFirstResponder: Bool { hasUndo }

        override init(frame: CGRect) {
            super.init(frame: frame)
            let endings = [UITextField.textDidEndEditingNotification, UITextView.textDidEndEditingNotification]
            for name in endings + [Self.hasLeft] {
                NotificationCenter.default.addObserver(self, selector: #selector(listen), name: name, object: nil)
            }
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Only made in code") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil { leave() } else { listen() }
        }

        /// iOS pales the page below everything that has to be answered first, and tells every view.
        override func tintColorDidChange() {
            super.tintColorDidChange()
            Task {
                let isCovered = tintAdjustmentMode == .dimmed && hasSheetAbove
                guard isCovered != wasCovered else { return }
                wasCovered = isCovered
                coveredChanged?(isCovered)
            }
        }

        /// Not the question of iOS after a shake, which is about this page, nor its search, which is presented as well.
        private var hasSheetAbove: Bool {
            let page = sequence(first: self as UIResponder, next: \.next).first { $0 is UIViewController }
            var above = (page as? UIViewController)?.presentedViewController
            while let one = above {
                if !(one is UIAlertController), !(one is UISearchController) { return true }
                above = one.presentedViewController
            }
            return false
        }

        /// A moment later: a field that stops writing is still the first responder when it says so.
        @objc private func listen() {
            Task {
                if hasUndo {
                    if window?.hasFirstResponder == false { becomeFirstResponder() }
                } else if isFirstResponder {
                    resignFirstResponder()
                    leave()
                }
            }
        }

        /// The page beside this one or below this sheet may have something to take back too.
        private func leave() { NotificationCenter.default.post(name: Self.hasLeft, object: nil) }
    }
}

private extension UIView {
    var hasFirstResponder: Bool { isFirstResponder || subviews.contains(where: \.hasFirstResponder) }
}

private extension Binding<[Undo]> {
    @MainActor
    func takeBackLast() {
        wrappedValue.popLast()?.action()
    }
}
