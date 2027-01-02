import SwiftUI

/// Keeps a sheet with changes open when somebody pulls it down, and asks. SwiftUI can only keep it open:
/// `dismissalConfirmationDialog` of iOS 27 is about "an attempt to dismiss the window for this view", and a sheet goes
/// without it. The delegate of UIKit is Apple's own way to ask then, see "Disabling the pull-down gesture for a sheet".
struct SheetPull: UIViewRepresentable {
    let hasChanges: @MainActor () -> Bool
    let title: String
    let discard: @MainActor () -> Void
    /// Opens the question at the cancel button, which only the first page has, and not while somebody searches there.
    let ask: @MainActor () -> Void

    func makeUIView(context: Context) -> ListenerView { ListenerView() }

    func updateUIView(_ view: ListenerView, context: Context) {
        view.listener.hasChanges = hasChanges
        view.listener.action = { [weak view, title, discard, ask] in
            guard let view, view.window == nil || view.listener.isCovered else { return ask() }
            view.askInFront(title, discard: discard)
        }
        view.listen()
    }

    static func dismantleUIView(_ view: ListenerView, coordinator: ()) { view.listener.stop() }

    final class ListenerView: UIView {
        let listener = Listener()

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Only made in code") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            listen()
        }

        /// A later page takes this one out of the window. The sheet is still the same, so it goes on listening.
        func listen() {
            guard window != nil else { return }
            var top = controllerAround
            while let parent = top?.parent { top = parent }
            // Without a sheet around it there is nothing to pull down.
            guard let top, top.presentingViewController != nil else { return }
            if let sheet = top.presentationController { listener.listen(to: sheet) }
        }

        /// The same question, from the title bar of the page that people see, in front of everything in the sheet. "Use
        /// this method to inform the user why the presentation can’t be dismissed, for example, by presenting an
        /// instance of UIAlertController":
        /// https://developer.apple.com/documentation/uikit/uiadaptivepresentationcontrollerdelegate/presentationcontrollerdidattempttodismiss(_:)
        func askInFront(_ title: String, discard: @escaping @MainActor () -> Void) {
            // The question may be there already.
            guard let top = listener.sheet?.presentedViewController.front, !(top is UIAlertController) else { return }
            let question = UIAlertController(title: title, message: nil, preferredStyle: .actionSheet)
            question.addAction(UIAlertAction(title: word("捨棄所作更動", in: "Sheet"), style: .destructive) { _ in discard() })
            question.addAction(UIAlertAction(title: word("取消", in: "Sheet"), style: .cancel))
            let bar: UIView = controllerAround?.navigationController?.navigationBar ?? top.view
            // Without a rectangle it stays at the bar when somebody turns or folds the phone: "The controller observes changes
            // to this frame and updates the popover accordingly",
            // https://developer.apple.com/documentation/uikit/uipopoverpresentationcontroller/sourcerect
            question.popoverPresentationController?.sourceView = bar
            top.present(question, animated: true)
        }
    }

    /// Stands in front of the delegate that SwiftUI has set, and passes everything on to it.
    final class Listener: NSObject, UIAdaptivePresentationControllerDelegate {
        var hasChanges: @MainActor () -> Bool = { false }
        var action: @MainActor () -> Void = {}
        private(set) weak var sheet: UIPresentationController?
        nonisolated(unsafe) private weak var original: (any UIAdaptivePresentationControllerDelegate)?

        /// Whether iOS shows something in front of the pages of the sheet, as it does while somebody searches.
        var isCovered: Bool { sheet.map { $0.presentedViewController.front !== $0.presentedViewController } ?? false }

        func listen(to sheet: UIPresentationController) {
            // Never in front of another listener: two of them could end up asking each other for ever.
            guard !(sheet.delegate is Listener) else { return }
            original = sheet.delegate
            self.sheet = sheet
            sheet.delegate = self
        }

        func stop() {
            if sheet?.delegate === self { sheet?.delegate = original }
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

private extension UIViewController {
    /// What lies in front of this and of every page in it. Only that can show something more: a page that somebody
    /// searches on has presented its `UISearchController`.
    var front: UIViewController {
        let over = pages.lazy.compactMap(\.presentedViewController).first { !$0.isBeingDismissed }
        return over?.front ?? self
    }

    var pages: [UIViewController] { [self] + children.flatMap(\.pages) }
}
