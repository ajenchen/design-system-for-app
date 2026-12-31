import SwiftUI
import UIKit

/// Asks UIKit for something about the place of a view that SwiftUI has no name for, and tells every change. Put it in
/// the background of that view, or in front of it when that view has to be laid out before.
struct SystemReader<Value: Equatable>: UIViewRepresentable {
    /// It asks again when this changes, for something that depends on more than the place of the view.
    var after: CGFloat = 0
    /// `nil` when it is not known yet.
    let read: @MainActor (UIView) -> Value?
    let changed: @MainActor (Value) -> Void

    func makeUIView(context: Context) -> ReaderView { ReaderView() }

    func updateUIView(_ view: ReaderView, context: Context) {
        view.read = read
        view.report = changed
        view.after = after
    }

    final class ReaderView: UIView {
        var read: (@MainActor (UIView) -> Value?)?
        var report: (@MainActor (Value) -> Void)?
        var after: CGFloat = 0 {
            didSet { if after != oldValue { setNeedsLayout() } }
        }
        private var last: Value?

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            // Whoever is asked about counts from the edges of the view.
            layoutMargins = .zero
            insetsLayoutMarginsFromSafeArea = false
            registerForTraitChanges(
                [UITraitHorizontalSizeClass.self, UITraitPreferredContentSizeCategory.self]
            ) { (view: ReaderView, _: UITraitCollection) in
                view.setNeedsLayout()
            }
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Only made in code") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            setNeedsLayout()
        }

        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            setNeedsLayout()
        }

        /// Here the screens around it have their size, and SwiftUI is not in the middle of an update.
        override func layoutSubviews() {
            super.layoutSubviews()
            guard window != nil, let value = read?(self), value != last else { return }
            last = value
            report?(value)
        }
    }
}
