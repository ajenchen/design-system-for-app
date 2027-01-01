import os
import SwiftUI
import UIKit

/// More answers than any page needs while it finds its place. Most need one or two.
private let mostAnswers = 20

/// Asks UIKit for something about the place of a view that SwiftUI has no name for, and tells every change. Put it in
/// the background of that view, or in front of it when that view has to be laid out before.
struct SystemReader<Value: Equatable>: UIViewRepresentable {
    /// It asks again when this changes, for something that depends on more than the place of the view.
    var after: CGFloat = 0
    /// It asks again when what is in this list gets another size. SwiftUI tells that too, but at times one frame later,
    /// when people have already seen it.
    var list: (@MainActor (UIView) -> UIScrollView?)?
    /// `nil` when it is not known yet.
    let read: @MainActor (UIView) -> Value?
    let changed: @MainActor (Value) -> Void

    func makeUIView(context: Context) -> ReaderView { ReaderView() }

    func updateUIView(_ view: ReaderView, context: Context) {
        view.read = read
        view.report = changed
        view.after = after
        view.findList = list
    }

    final class ReaderView: UIView {
        var read: (@MainActor (UIView) -> Value?)?
        var report: (@MainActor (Value) -> Void)?
        var after: CGFloat = 0 {
            didSet { if after != oldValue { setNeedsLayout() } }
        }
        var findList: (@MainActor (UIView) -> UIScrollView?)?
        private weak var list: UIScrollView?
        private var size: NSKeyValueObservation?
        private var last: Value?
        /// The answers at one size of the view and of the text without a rest between them.
        private var answers = 0
        private var answeredAt = CGSize.zero
        private var rest: Task<Void, Never>?

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            // Whoever is asked about counts from the edges of the view.
            layoutMargins = .zero
            insetsLayoutMarginsFromSafeArea = false
            registerForTraitChanges(
                [UITraitHorizontalSizeClass.self, UITraitPreferredContentSizeCategory.self]
            ) { (view: ReaderView, _: UITraitCollection) in
                // Whatever changes now does not come from what was told here.
                view.answers = 0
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
            guard window != nil else { return }
            watchList()
            guard let value = read?(self), value != last else { return }
            if Value.self == ListRows.self {
                let category = traitCollection.preferredContentSizeCategory.rawValue
                let trace = "Feedback loop trace \(answers) \(Int(bounds.width))x\(Int(bounds.height)) \(category) \(traceOfCells(self))"
                Logger().fault("\(trace, privacy: .public)")
            }
            guard !isEndless() else {
                // `record.sh` looks for these words: of an app that ends here, a simulator keeps no other reason.
                let message = "Feedback loop detected: \(last.map { "\($0)" } ?? "nothing"), then \(value)"
                Logger().fault("\(message, privacy: .public)")
                assertionFailure(message)
                return
            }
            last = value
            report?(value)
        }

        /// What is told here can move the view that is asked about, and so change the answer, and back again. The app
        /// would lay out its page until iOS ends it. So after some answers the next one waits until there was a rest.
        private func isEndless() -> Bool {
            if answeredAt != bounds.size { answers = 0 }
            answeredAt = bounds.size
            answers += 1
            rest?.cancel()
            rest = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled, let self else { return }
                let hasOneMore = answers > mostAnswers
                answers = 0
                if hasOneMore { setNeedsLayout() }
            }
            return answers > mostAnswers
        }

        private func watchList() {
            guard let found = findList?(self), found !== list else { return }
            list = found
            // The list is in the middle of its own layout. This view has its turn after it, before the next frame.
            size = found.observe(\.contentSize) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.setNeedsLayout() }
            }
        }
    }
}
