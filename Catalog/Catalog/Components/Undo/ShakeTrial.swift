import SwiftUI

/// Temporary, until it is part of `undoButton`: see whether iOS asks after a shake where nobody writes.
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
