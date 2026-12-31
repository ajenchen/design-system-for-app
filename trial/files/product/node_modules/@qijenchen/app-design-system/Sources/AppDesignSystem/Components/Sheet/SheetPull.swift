import SwiftUI

/// Tells when somebody pulls down a sheet that stays open. SwiftUI can only keep it open: `dismissalConfirmationDialog`
/// of iOS 27 is about "an attempt to dismiss the window for this view", and a sheet goes without it. The delegate of
/// UIKit is Apple's own way to ask then, see "Disabling the pull-down gesture for a sheet".
struct SheetPull: UIViewRepresentable {
    let action: () -> Void

    func makeUIView(context: Context) -> ListenerView { ListenerView() }

    func updateUIView(_ view: ListenerView, context: Context) {
        view.listener.action = action
        view.listen()
    }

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

        func listen() {
            guard window != nil else { return listener.stop() }
            var responder = next
            while let current = responder, !(current is UIViewController) { responder = current.next }
            var page = responder as? UIViewController
            while let parent = page?.parent { page = parent }
            // Without a sheet around it there is nothing to pull down.
            guard let page, page.presentingViewController != nil else { return }
            if let sheet = page.presentationController { listener.listen(to: sheet) }
        }
    }

    /// Stands in front of the delegate that SwiftUI has set, and passes everything on to it.
    final class Listener: NSObject, UIAdaptivePresentationControllerDelegate {
        var action: () -> Void = {}
        private weak var sheet: UIPresentationController?
        nonisolated(unsafe) private weak var original: (any UIAdaptivePresentationControllerDelegate)?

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

        func presentationControllerDidAttemptToDismiss(_ controller: UIPresentationController) {
            original?.presentationControllerDidAttemptToDismiss?(controller)
            action()
        }

        nonisolated override func responds(to selector: Selector!) -> Bool {
            super.responds(to: selector) || original?.responds(to: selector) == true
        }

        nonisolated override func forwardingTarget(for selector: Selector!) -> Any? { original }
    }
}
