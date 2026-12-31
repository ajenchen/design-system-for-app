import SwiftUI
import UIKit

public extension View {
    /// The line that somebody writes stays above the keyboard while the field grows, as in the note of Contacts. A
    /// `List`, a `Form` and a `ScrollView` do not follow a field by themselves. Write it on a `TextField` with
    /// `axis: .vertical`. Rules: TextEditor.spec.md.
    func staysInSight() -> some View {
        heightFollowsWidth().background { StaysInSight().accessibilityHidden(true) }
    }
}

extension View {
    /// A `TextField` with `axis: .vertical` that got wider keeps the lines it needed before, as after an iPhone Duo was
    /// opened and folded. iOS counts them again when their limit changes, so another width is another limit.
    func heightFollowsWidth() -> some View { modifier(HeightFollowsWidth()) }
}

private struct HeightFollowsWidth: ViewModifier {
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        // More lines than anybody writes.
        content
            .lineLimit(1...(10_000 + Int(width)))
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

/// What scrolls does not follow a field in it that grows while somebody writes, nor when somebody turns the phone.
/// Behind the field, this shows all of it and what is below it in the row of a list. Without room for that it shows the
/// line that is being written.
struct StaysInSight: UIViewRepresentable {
    func makeUIView(context: Context) -> SightView { SightView() }

    func updateUIView(_ view: SightView, context: Context) {}

    final class SightView: UIView {
        private var size: CGSize = .zero

        override init(frame: CGRect) {
            super.init(frame: frame)
            for name in [UIResponder.keyboardDidChangeFrameNotification, UITextView.textDidChangeNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(showSoon), name: name, object: nil)
            }
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Only made in code") }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard abs(bounds.height - size.height) > 0.5 || abs(bounds.width - size.width) > 0.5 else { return }
            size = bounds.size
            showSoon()
        }

        /// Not in the middle of a layout, nor while the phone turns: until it has, the list does not know how much of
        /// it the keyboard covers.
        @objc private func showSoon() {
            let turn = window?.rootViewController?.transitionCoordinator
            let isAfterTurn = turn?.animate(alongsideTransition: nil) { [weak self] _ in self?.show() } ?? false
            // A turn that is just ending takes nothing more.
            if !isAfterTurn { Task { [weak self] in self?.show() } }
        }

        private func show() {
            var view = superview, row: UIView?
            while let current = view, !(current is UIScrollView) {
                if current is UICollectionViewCell { row = current }
                view = current.superview
            }
            // Another field on the page may be the one that is written in.
            guard let list = view as? UIScrollView, let text = written(in: row ?? list) else { return }
            list.layoutIfNeeded()
            let room = list.bounds.inset(by: list.adjustedContentInset).height
            let field = convert(bounds, to: list)
            var place = field
            if let row { place.size.height = row.convert(row.bounds, to: list).maxY - field.minY }
            if place.height > room { place = field }
            if place.height > room, let end = text.selectedTextRange?.end {
                place = text.convert(text.caretRect(for: end), to: list).insetBy(dx: 0, dy: -CommentField.vertical)
                place = place.insetBy(dx: 0, dy: max(0, place.height - room) / 2)
            }
            // A field that scrolls inside does so at once, as a `UITextView` does.
            list.scrollRectToVisible(place, animated: row != nil)
        }

        private func written(in view: UIView) -> UITextView? {
            if let text = view as? UITextView, text.isFirstResponder { return text }
            return view.subviews.lazy.compactMap { self.written(in: $0) }.first
        }
    }
}
