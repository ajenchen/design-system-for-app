import SwiftUI

/// Keeps a sheet with changes open when somebody pulls it down, and asks. SwiftUI can only keep it open:
/// `dismissalConfirmationDialog` of iOS 27 is about "an attempt to dismiss the window for this view", and a sheet goes
/// without it. The delegate of UIKit is Apple's own way to ask then, see "Disabling the pull-down gesture for a sheet".
struct SheetPull: UIViewRepresentable {
    let hasChanges: @MainActor () -> Bool
    let title: String
    let discard: @MainActor () -> Void
    /// Opens the question at the cancel button, which only the first page has.
    let ask: @MainActor () -> Void

    func makeUIView(context: Context) -> ListenerView { ListenerView() }

    func updateUIView(_ view: ListenerView, context: Context) {
        view.listener.hasChanges = hasChanges
        view.listener.action = { [weak view, title, discard, ask] in
            guard let view, view.window == nil else { return ask() }
            view.askOnLaterPage(title, discard: discard)
        }
        view.listen()
    }

    static func dismantleUIView(_ view: ListenerView, coordinator: ()) { view.listener.stop() }

    final class ListenerView: UIView {
        let listener = Listener()

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            NotificationCenter.default.addObserver(self, selector: #selector(listen), name: Listener.hasLeft, object: nil)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Only made in code") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            listen()
        }

        /// A later page takes this one out of the window. The sheet is still the same, so it goes on listening. When the
        /// page is made again, the old one still listens while the new one comes, so this asks again when it has left.
        @objc func listen() {
            guard window != nil else { return }
            var top = controllerAround
            while let parent = top?.parent { top = parent }
            // Without a sheet around it there is nothing to pull down.
            guard let top, top.presentingViewController != nil else { return }
            if let sheet = top.presentationController { listener.listen(to: sheet) }
        }

        /// The same question, from the title bar of the page that people see. "Use this method to inform the user why the
        /// presentation can’t be dismissed, for example, by presenting an instance of UIAlertController":
        /// https://developer.apple.com/documentation/uikit/uiadaptivepresentationcontrollerdelegate/presentationcontrollerdidattempttodismiss(_:)
        func askOnLaterPage(_ title: String, discard: @escaping @MainActor () -> Void) {
            guard let top = listener.sheet?.presentedViewController else { return }
            let question = UIAlertController(title: title, message: nil, preferredStyle: .actionSheet)
            question.addAction(UIAlertAction(title: word("捨棄所作更動", in: "Sheet"), style: .destructive) { _ in discard() })
            question.addAction(UIAlertAction(title: word("取消", in: "Sheet"), style: .cancel))
            let bar: UIView = controllerAround?.navigationController?.navigationBar ?? top.view
            question.popoverPresentationController?.sourceView = bar
            question.popoverPresentationController?.sourceRect = bar.bounds
            top.present(question, animated: true)
        }
    }

    /// Stands in front of the delegate that SwiftUI has set, and passes everything on to it.
    final class Listener: NSObject, UIAdaptivePresentationControllerDelegate {
        static let hasLeft = Notification.Name("AppDesignSystem.SheetPull.hasLeft")

        var hasChanges: @MainActor () -> Bool = { false }
        var action: @MainActor () -> Void = {}
        private(set) weak var sheet: UIPresentationController?
        nonisolated(unsafe) private weak var original: (any UIAdaptivePresentationControllerDelegate)?

        func listen(to sheet: UIPresentationController) {
            // Never in front of another listener: two of them could end up asking each other for ever.
            guard !(sheet.delegate is Listener) else { return }
            original = sheet.delegate
            self.sheet = sheet
            sheet.delegate = self
        }

        func stop() {
            guard let sheet, sheet.delegate === self else { return }
            sheet.delegate = original
            NotificationCenter.default.post(name: Self.hasLeft, object: nil)
        }

        /// `interactiveDismissDisabled` is only sure to hold for the page that it stands on.
        func presentationControllerShouldDismiss(_ controller: UIPresentationController) -> Bool {
            !hasChanges() && original?.presentationControllerShouldDismiss?(controller) != false
        }

        func presentationControllerDidAttemptToDismiss(_ controller: UIPresentationController) {
            original?.presentationControllerDidAttemptToDismiss?(controller)
            if hasChanges() { action() }
        }

        nonisolated override func responds(to selector: Selector!) -> Bool {
            super.responds(to: selector) || original?.responds(to: selector) == true
        }

        nonisolated override func forwardingTarget(for selector: Selector!) -> Any? { original }
    }
}
