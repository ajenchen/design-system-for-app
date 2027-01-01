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
    /// A button in the title bar that takes back what was done last, then what was done before that. It comes with the
    /// first thing to take back and stays until the page is left, grey when nothing is left: a button that goes would
    /// bring another one under the finger. Shaking the iPhone, three fingers and ⌘Z take back the same. Put it on the
    /// page inside its `NavigationStack`, and after `.searchable`: otherwise iOS takes the title bar away during a
    /// search, and the button with it.
    func undoButton(_ undos: Binding<[Undo]>) -> some View {
        modifier(UndoOfPage(undos: undos) { button in button })
    }

    /// - Parameter others: What the title bar has besides, instead of a `.toolbar` of its own, each one with
    ///   `placement: .topBarTrailing`: iOS puts what names no place before everything else. The button comes before
    ///   them, as in Notes.
    func undoButton(
        _ undos: Binding<[Undo]>, @ToolbarContentBuilder before others: () -> some ToolbarContent
    ) -> some View {
        let rest = others()
        return modifier(UndoOfPage(undos: undos) { button in
            button
            rest
        })
    }
}

/// Only for a trial: what happens in the app, and when.
public enum Trace {
    /// The second way: the page has an undo manager of its own, instead of the one of its window.
    @MainActor public static var usesOwn = false

    public static func note(_ words: String) {
        guard let path = ProcessInfo.processInfo.environment["SPEC_RECORDER_OUTPUT"] else { return }
        let file = URL(fileURLWithPath: path + ".trace")
        let line = Data("\(String(format: "%.3f", Date().timeIntervalSince1970)) app: \(words)\n".utf8)
        guard let handle = try? FileHandle(forWritingTo: file) else {
            try? line.write(to: file)
            return
        }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: line)
        try? handle.close()
    }

    /// Everything that is on the screen, also what iOS itself has put there.
    @MainActor
    public static func windows() -> String {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).map { window in
            var names: [String] = [], one = window.rootViewController
            while let next = one {
                names.append("\(type(of: next))")
                one = next.presentedViewController
            }
            let first = window.firstResponder.map { "\(type(of: $0))" } ?? "none"
            return "\(type(of: window))\(window.isKeyWindow ? " KEY" : "")\(window.isHidden ? " hidden" : "") level \(window.windowLevel.rawValue) [\(names.joined(separator: " > "))] first \(first)"
        }.joined(separator: " | ")
    }

    @MainActor
    public static func name(_ manager: UndoManager?) -> String {
        guard let manager else { return "no manager" }
        let id = UInt(bitPattern: ObjectIdentifier(manager).hashValue) % 10000
        return "manager \(id) can undo \(manager.canUndo) '\(manager.undoActionName)' level \(manager.groupingLevel)"
    }
}

private struct UndoButton: ToolbarContent {
    @Binding var undos: [Undo]
    let stays: Bool

    var body: some ToolbarContent {
        if stays || !undos.isEmpty {
            ToolbarItem(placement: .topBarTrailing) {
                // Not `undoManager.undo()`: two pages side by side share the one of their window, and the button of one
                // would take back what was done on the other.
                Button(name, systemImage: "arrow.uturn.backward") { $undos.takeBackLast() }
                    .disabled(undos.isEmpty)
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
        }
    }

    private var name: String {
        undos.last.map { word("還原\($0.name)", in: "Undo") } ?? word("還原", in: "Undo")
    }
}

/// The button, and iOS: it knows at any time what the button would take back, and nothing else of this page. A text field
/// keeps an undo manager of its own, so what is being written comes first.
private struct UndoOfPage<Bar: ToolbarContent>: ViewModifier {
    @MainActor
    private final class Page {
        var isShown = false
        let own = UndoManager()
    }

    @Binding var undos: [Undo]
    @ToolbarContentBuilder let bar: (UndoButton) -> Bar
    /// Something could be taken back since somebody came to this page.
    @State private var hadUndo = false
    @State private var page = Page()
    @State private var isCovered = false
    @Environment(\.undoManager) private var ofWindow
    private var undoManager: UndoManager? { Trace.usesOwn ? page.own : ofWindow }

    func body(content: Content) -> some View {
        content
            .toolbar { bar(UndoButton(undos: $undos, stays: hadUndo)) }
            .searchPresentationToolbarBehavior(.avoidHidingContent)
            .background {
                ShakeListener(hasUndo: !undos.isEmpty && !isCovered, own: Trace.usesOwn ? page.own : nil) { isCovered = $0 }.accessibilityHidden(true)
            }
            .onAppear {
                Trace.note("onAppear")
                page.isShown = true
                offer()
            }
            .onDisappear {
                Trace.note("onDisappear")
                page.isShown = false
                hadUndo = false
                offer()
            }
            .onChange(of: undos.last?.id) { offer() }
            .onChange(of: isCovered) {
                Trace.note("covered \(isCovered)")
                offer()
            }
            .onChange(of: undoManager) { before, now in
                Trace.note("another manager: \(Trace.name(before)) -> \(Trace.name(now))")
                before?.removeAllActions(withTarget: page)
                offer()
            }
    }

    private func offer() {
        defer { Trace.note("offered: shown \(page.isShown), \(undos.count) undos, covered \(isCovered), \(Trace.name(undoManager))") }
        undoManager?.removeAllActions(withTarget: page)
        guard page.isShown, let undo = undos.last else { return }
        hadUndo = true
        guard !isCovered else { return }
        undoManager?.registerUndo(withTarget: page) { _ in
            Trace.note("taken back by iOS")
            $undos.takeBackLast()
        }
        undoManager?.setActionName(undo.name)
    }
}

/// iOS starts at the first responder when it looks for what a shake or three fingers take back, and asks nothing where
/// there is none: on every page where nobody writes. Apple has the page itself become it. This view does, as long as
/// there is something to take back, and never takes it from a field. It also tells when a sheet covers the page: what is
/// taken back then would change where nobody sees it.
struct ShakeListener: UIViewRepresentable {
    let hasUndo: Bool
    var own: UndoManager?
    let coveredChanged: @MainActor (Bool) -> Void

    func makeUIView(context: Context) -> Responder { Responder() }

    func updateUIView(_ view: Responder, context: Context) {
        view.own = own
        view.hasUndo = hasUndo
        view.coveredChanged = coveredChanged
    }

    final class Responder: UIView {
        var own: UndoManager?
        override var undoManager: UndoManager? { own ?? super.undoManager }

        private static let hasLeft = Notification.Name("AppDesignSystem.ShakeListener.hasLeft")

        var hasUndo = false { didSet { if hasUndo != oldValue { listen() } } }

        var coveredChanged: (@MainActor (Bool) -> Void)?
        private var wasCovered = false

        override var canBecomeFirstResponder: Bool { hasUndo }

        override init(frame: CGRect) {
            super.init(frame: frame)
            let endings = [UITextField.textDidEndEditingNotification, UITextView.textDidEndEditingNotification]
            let steps: [Notification.Name] = [.NSUndoManagerWillUndoChange, .NSUndoManagerDidUndoChange]
            for name in steps {
                NotificationCenter.default.addObserver(self, selector: #selector(note), name: name, object: nil)
            }
            for name in endings + [Self.hasLeft] {
                NotificationCenter.default.addObserver(self, selector: #selector(listen), name: name, object: nil)
            }
        }

        @objc private func note(_ step: Notification) {
            Trace.note("\(step.name.rawValue) \(Trace.name(step.object as? UndoManager))")
        }

        private var above: String {
            var names: [String] = [], one = controllerAround?.presentedViewController
            while let next = one {
                names.append("\(type(of: next)) alert \(next is UIAlertController) going \(next.isBeingDismissed) coming \(next.isBeingPresented)")
                one = next.presentedViewController
            }
            return names.isEmpty ? "nothing above" : names.joined(separator: " > ")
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
            Trace.note("tint: dimmed \(tintAdjustmentMode == .dimmed), \(above)")
            Task {
                defer {
                    Task {
                        for _ in 0..<4 {
                            try? await Task.sleep(for: .seconds(0.5))
                            Trace.note("windows: \(Trace.windows())")
                        }
                    }
                }
                Trace.note("a moment later: dimmed \(tintAdjustmentMode == .dimmed), \(above), first \(isFirstResponder), \(Trace.windows()), own \(Trace.name(undoManager))")
                let isCovered = tintAdjustmentMode == .dimmed && hasSheetAbove
                guard isCovered != wasCovered else { return }
                wasCovered = isCovered
                Trace.note("coveredChanged \(isCovered)")
                coveredChanged?(isCovered)
            }
        }

        /// Not the question of iOS after a shake, which is about this page, nor its search, which is presented as well.
        private var hasSheetAbove: Bool {
            var above = controllerAround?.presentedViewController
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
                    Trace.note("gives up being the first responder")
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
    var firstResponder: UIView? { isFirstResponder ? self : subviews.compactMap(\.firstResponder).first }
    var hasFirstResponder: Bool { isFirstResponder || subviews.contains(where: \.hasFirstResponder) }
}

private extension Binding<[Undo]> {
    @MainActor
    func takeBackLast() {
        wrappedValue.popLast()?.action()
    }
}
