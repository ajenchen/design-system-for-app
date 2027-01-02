import SwiftUI

public extension View {
    /// A button in the title bar that takes back what was done last, then what was done before that. A long press opens a
    /// menu that does it again, and so does a tap where nothing is left to take back. It comes with the first thing to take
    /// back and stays until the page is left, grey when it can do neither: a button that goes would bring another one under
    /// the finger. Shaking the iPhone, three fingers and ⌘Z take back the same, and do again what was taken back. Put it on
    /// the page inside its `NavigationStack`, and after `.searchable`: otherwise iOS takes the title bar away during a
    /// search, and the button with it.
    func undoButton(_ undos: Binding<Undos>) -> some View {
        modifier(UndoOfPage(undos: undos) { button in button })
    }

    /// - Parameter others: What the bars have besides, instead of a `.toolbar` of its own. Each one names its place: iOS
    ///   puts what names none before everything else. `.topBarTrailing` behind the title, where the button comes before
    ///   it, as in Notes; `.confirmationAction` for the ✓ of a sheet.
    func undoButton(
        _ undos: Binding<Undos>, @ToolbarContentBuilder before others: () -> some ToolbarContent
    ) -> some View {
        let rest = others()
        return modifier(UndoOfPage(undos: undos) { button in
            button
            rest
        })
    }
}

private struct UndoButton: ToolbarContent {
    let undos: Undos
    let next: Undos.Told?
    let nextAgain: Undos.Told?
    let stays: Bool

    var body: some ToolbarContent {
        if stays || next != nil || nextAgain != nil {
            ToolbarItem(placement: .topBarTrailing) {
                // Not `undoManager.undo()`: two pages side by side share the one of their window, and the button of one
                // would take back what was done on the other.
                if next != nil {
                    Menu { again } label: { label } primaryAction: { undos.takeBackLast() }
                } else {
                    Menu { again } label: { label }.disabled(nextAgain == nil)
                }
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
        }
    }

    private var label: some View { Label(name, systemImage: "arrow.uturn.backward") }

    private var again: some View {
        Button(nameOfAgain, systemImage: "arrow.uturn.forward") { undos.doAgain() }.disabled(nextAgain == nil)
    }

    /// What a tap is about. Where nothing is left to take back that is what can be done again, as iOS asks after a shake.
    private var name: String {
        if let next { return word("還原\(next.name)", in: "Undo") }
        return nextAgain == nil ? word("還原", in: "Undo") : nameOfAgain
    }

    /// In the words of iOS.
    private var nameOfAgain: String { UndoManager().redoMenuTitle(forUndoActionName: nextAgain?.name ?? "") }
}

/// The button, and iOS: it knows at any time what the button would take back and what can be done again, and nothing else
/// of this page. A text field keeps an undo manager of its own, so what is being written comes first.
private struct UndoOfPage<Bar: ToolbarContent>: ViewModifier {
    @MainActor
    private final class Page {
        var isShown = false
        var undos: Undos? {
            didSet {
                guard undos !== oldValue else { return }
                undos?.pages += 1
                oldValue?.pages -= 1
            }
        }

        /// When the page is closed, and not when another one covers it. A moment later: it may come back at once in another
        /// place, as where an iPhone Duo is folded. SwiftUI makes one each time it makes the page, and keeps only the first.
        deinit {
            guard let undos else { return }
            Task { @MainActor in undos.pages -= 1 }
        }
    }

    @Binding var undos: Undos
    /// Another one each time the page is drawn, and it is drawn again when something that it shows is gone.
    private let drawing = UUID()
    let bar: (UndoButton) -> Bar
    @State private var next: Undos.Told?
    @State private var nextAgain: Undos.Told?
    /// Something could be taken back, or done again, since somebody came to this page.
    @State private var hadStep = false
    @State private var page = Page()
    @Environment(\.undoManager) private var undoManager

    init(undos: Binding<Undos>, @ToolbarContentBuilder bar: @escaping (UndoButton) -> Bar) {
        _undos = undos
        self.bar = bar
    }

    func body(content: Content) -> some View {
        content
            .toolbar { bar(UndoButton(undos: undos, next: next, nextAgain: nextAgain, stays: hadStep)) }
            .searchPresentationToolbarBehavior(.avoidHidingContent)
            .background { ShakeListener(hasUndo: next != nil || nextAgain != nil).accessibilityHidden(true) }
            .onAppear {
                page.isShown = true
                ask()
                offer()
            }
            .onChange(of: undos.steps) { ask() }
            .onChange(of: drawing) { ask() }
            .onDisappear {
                page.isShown = false
                hadStep = false
                offer()
            }
            .onChange(of: [next?.id, nextAgain?.id]) { offer() }
            .onChange(of: undoManager) { before, _ in
                before?.removeAllActions(withTarget: page)
                offer()
            }
    }

    /// Whether the things of a step are still there. Only in an action: while a page is drawn, `$items` in a step has the
    /// list as it was before the step, so that a removal would look as if nothing was gone. `testBindingWhileAPageIsDrawn`
    /// shows that iOS does this.
    private func ask() {
        (next, nextAgain) = (undos.next.map(Undos.Told.init), undos.nextAgain.map(Undos.Told.init))
    }

    private func offer() {
        if let undoManager, undoManager.isUndoing || undoManager.isRedoing || undoManager.groupingLevel > 0 {
            UndoWay.tell("offer INSIDE, undoing \(undoManager.isUndoing), redoing \(undoManager.isRedoing), level \(undoManager.groupingLevel)")
            UndoWay.tellWhere(Thread.callStackSymbols)
            if UndoWay.way == .afterwards, undoManager.isUndoing || undoManager.isRedoing {
                Task { offer() }
                return
            }
        }
        UndoWay.tell("offer: take back \(next?.name ?? "-"), again \(nextAgain?.name ?? "-")")
        page.undos = undos
        undoManager?.removeAllActions(withTarget: page)
        guard page.isShown else { return }
        if next != nil || nextAgain != nil { hadStep = true }
        if let next { undoManager?.offerUndo(next.name, of: page) { undos.takeBackLast() } }
        if let nextAgain { undoManager?.offerRedo(nextAgain.name, of: page) { undos.doAgain() } }
    }
}

/// Temporary, for `UndoTrial`.
@MainActor
enum UndoWay {
    enum Way: String, CaseIterable { case asItIs, afterwards, actionLater, groupOfIOS, answers }

    static var way = Way.asItIs
    static var tells = false

    static func tell(_ what: String) { if tells { print("UNDOTRIAL \(way.rawValue) \(what)") } }

    static func tellWhere(_ stack: [String]) {
        for line in stack.prefix(45) { tell("  at " + line.prefix(220)) }
    }

    static func run(_ action: @escaping @MainActor () -> Void) {
        tell("its action runs")
        if way == .actionLater { Task { action() } } else { action() }
        tell("its action has run")
    }
}

private extension UndoManager {
    func offerUndo(_ name: String, of page: AnyObject, action: @escaping @MainActor () -> Void) {
        register(name) {
            registerUndo(withTarget: page) { page in
                UndoWay.run(action)
                if UndoWay.way == .answers { self.registerUndo(withTarget: page) { _ in } }
            }
        }
    }

    /// iOS does something again only after it has taken it back itself, and here the button may have done that. What is
    /// registered while something is taken back is what can be done again, so this takes back something that does only that:
    /// https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/UndoArchitecture/Articles/UndoManager.html
    func offerRedo(_ name: String, of page: AnyObject, action: @escaping @MainActor () -> Void) {
        // Inside a group that somebody else has begun and not ended, `undo()` would end the app.
        guard groupingLevel < 2 else { return }
        register(name) {
            registerUndo(withTarget: page) { page in
                self.registerUndo(withTarget: page) { page in
                    UndoWay.run(action)
                    if UndoWay.way == .answers { self.registerUndo(withTarget: page) { _ in } }
                }
            }
        }
        undo()
    }

    /// In a group of its own: iOS takes back at once whatever was registered at the same moment, on two pages side by side too.
    private func register(_ name: String, _ registration: () -> Void) {
        if groupingLevel == 1 { endUndoGrouping() }
        if UndoWay.way == .groupOfIOS {
            registration()
            setActionName(name)
            if groupingLevel == 1 { endUndoGrouping() }
            return
        }
        let before = groupsByEvent
        groupsByEvent = false
        beginUndoGrouping()
        registration()
        setActionName(name)
        endUndoGrouping()
        groupsByEvent = before
    }
}

/// iOS starts at the first responder when it looks for what a shake or three fingers take back, and asks nothing where
/// there is none: on every page where nobody writes. Apple has the page itself become it. This view does, as long as
/// there is something to take back, and never takes it from a field.
struct ShakeListener: UIViewRepresentable {
    let hasUndo: Bool

    func makeUIView(context: Context) -> Responder { Responder() }

    func updateUIView(_ view: Responder, context: Context) { view.hasUndo = hasUndo }

    final class Responder: UIView {
        private static let hasLeft = Notification.Name("AppDesignSystem.ShakeListener.hasLeft")

        var hasUndo = false { didSet { if hasUndo != oldValue { listen() } } }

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
