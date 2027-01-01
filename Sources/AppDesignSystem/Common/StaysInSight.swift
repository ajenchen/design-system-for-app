import SwiftUI
import UIKit

public extension View {
    /// The line that somebody writes stays above the keyboard while the field grows, as in the note of Contacts. A
    /// `List`, a `Form` and a `ScrollView` do not follow a field by themselves. Write it on a `TextField` with
    /// `axis: .vertical`. Rules: TextEditor.spec.md.
    func staysInSight() -> some View {
        heightFollowsWidth().background { if FoldTrial.way != "bare" { StaysInSight().accessibilityHidden(true) } }
    }
}

extension View {
    /// A `TextField` with `axis: .vertical` that got wider keeps the lines it needed before, as after an iPhone Duo was
    /// opened and folded. iOS counts them again when their limit changes, so another width is another limit.
    func heightFollowsWidth() -> some View { modifier(HeightFollowsWidth()) }
}

/// Temporary: which way a field counts its lines anew, and what happened meanwhile.
@MainActor
public enum FoldTrial {
    public static var way = "later"
    public static var lines: [String] = []

    public static func say(_ line: String) {
        lines.append("\(Int(ProcessInfo.processInfo.systemUptime * 1000) % 1_000_000) \(line)")
    }
}

private struct HeightFollowsWidth: ViewModifier {
    @State private var width: CGFloat = 0
    @State private var counted: CGFloat = 0

    func body(content: Content) -> some View {
        // More lines than anybody writes.
        content
            .lineLimit(1...(10_000 + Int(limit)))
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: {
                width = $0
                FoldTrial.say("width \($0)")
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { FoldTrial.say("height \($0)") }
            .task(id: width) {
                // Counted while the page still goes to the other display, a field that somebody writes in keeps its lines.
                try? await Task.sleep(for: .seconds(0.5))
                if !Task.isCancelled {
                    counted = width
                    FoldTrial.say("still at \(width)")
                }
            }
            .transaction { if FoldTrial.way == "still" { $0.animation = nil } }
            // Or the row of a list keeps the height it had, and the field fills it.
            .fixedSize(horizontal: false, vertical: true)
    }
}

private extension HeightFollowsWidth {
    var limit: CGFloat {
        switch FoldTrial.way {
        case "alone": 0
        case "later": counted
        default: width
        }
    }
}

/// iOS says that the phone has turned or the keyboard has come, and the list knows a little later how much of it is
/// covered, and how high its rows are. So this looks again until nothing has moved for half a second.
@MainActor
final class UntilStill {
    private var looking: Task<Void, Never>?

    /// - Parameter show: Scrolls. Returns what has to be seen and what is seen, neither while they move, and `nil` when
    ///   nobody writes here, or somebody scrolls and so goes somewhere else.
    func look(_ show: @escaping @MainActor () -> [CGRect]?) {
        looking?.cancel()
        looking = Task {
            var before: [CGRect] = [], still = 0
            while still < 5, !Task.isCancelled {
                guard let now = show() else { return }
                still = now == before && !now.isEmpty ? still + 1 : 0
                before = now
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }
}

extension UIView {
    /// What scrolls around this, and the row of a list that this is in.
    func listAround() -> (list: UIScrollView?, row: UIView?) {
        var view = superview, row: UIView?
        while let current = view, !(current is UIScrollView) {
            if current is UICollectionViewCell { row = current }
            view = current.superview
        }
        return (view as? UIScrollView, row)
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

        private let sight = UntilStill()

        @objc private func showSoon() { sight.look { [weak self] in self?.show() } }

        private func show() -> [CGRect]? {
            let (list, row) = listAround()
            // Another field on the page may be the one that is written in.
            guard let list, let text = written(in: row ?? list) else { return nil }
            guard !list.isTracking, !list.isDecelerating else { return nil }
            let words = "text \(text.bounds.size) words \(text.contentSize) container \(text.textContainer.size)"
            FoldTrial.say("\(words), room \(bounds.size), row \(row?.bounds.size ?? .zero)")
            if FoldTrial.way != "quiet" { list.layoutIfNeeded() }
            let seen = list.bounds.inset(by: list.adjustedContentInset)
            let field = convert(bounds, to: list)
            var place = field
            if let row { place.size.height = row.convert(row.bounds, to: list).maxY - field.minY }
            if place.height > seen.height { place = field }
            if place.height > seen.height, let end = text.selectedTextRange?.end {
                place = text.convert(text.caretRect(for: end), to: list).insetBy(dx: 0, dy: -CommentField.vertical)
                place = place.insetBy(dx: 0, dy: max(0, place.height - seen.height) / 2)
            }
            let isTurning = window?.rootViewController?.transitionCoordinator != nil
            let way = place.maxY > seen.maxY ? place.maxY - seen.maxY : min(0, place.minY - seen.minY)
            if abs(way) > 0.5, !isTurning, !list.isScrollAnimating {
                // A field that scrolls inside does so at once, as a `UITextView` does.
                let offset = CGPoint(x: list.contentOffset.x, y: list.contentOffset.y + way)
                list.setContentOffset(offset, animated: row != nil)
            }
            return isTurning || list.isScrollAnimating ? [] : [place, seen]
        }

        private func written(in view: UIView) -> UITextView? {
            if let text = view as? UITextView, text.isFirstResponder { return text }
            return view.subviews.lazy.compactMap { self.written(in: $0) }.first
        }
    }
}
