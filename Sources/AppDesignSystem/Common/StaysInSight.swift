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

@MainActor
enum LineTrace {
    static let began = Date.now
    static var lines: [String] = []
    /// 0: once half a second after the last width, as until now. 1: once after half a second without another width and without
    /// a movement of the keyboard. 2: four times.
    static let way: Int = {
        let way = UserDefaults.standard.integer(forKey: "LineTrace.way")
        UserDefaults.standard.set((way + 1) % 3, forKey: "LineTrace.way")
        return way
    }()

    static func say(_ line: String) {
        lines.append(String(format: "%.2f ", Date.now.timeIntervalSince(began)) + line)
        window?.accessibilityIdentifier = "way \(way) | " + lines.suffix(40).joined(separator: " | ")
    }

    static var window: UIWindow? {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
    }
}

@MainActor
private final class Seen {
    var height: CGFloat = 0
    var moved = Date.distantPast
    let name = String(UUID().uuidString.prefix(3))
}

private struct HeightFollowsWidth: ViewModifier {
    @State private var width: CGFloat = 0
    @State private var counted: CGFloat = 0
    @State private var seen = Seen()

    func body(content: Content) -> some View {
        // More lines than anybody writes.
        content
            .lineLimit(1...(10_000 + Int(counted)))
            .onGeometryChange(for: CGSize.self) { $0.size } action: {
                if $0.width != width || $0.height != seen.height { LineTrace.say("\(seen.name) \(Int($0.width))x\(Int($0.height))") }
                width = $0.width
                seen.height = $0.height
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidChangeFrameNotification)) { _ in
                seen.moved = .now
                LineTrace.say("\(seen.name) keyboard did")
            }
            .task(id: width) {
                switch LineTrace.way {
                case 0:
                    try? await Task.sleep(for: .seconds(0.5))
                    if !Task.isCancelled { count(0) }
                case 1:
                    repeat { try? await Task.sleep(for: .seconds(0.5)) } while !Task.isCancelled && Date.now < seen.moved + 0.5
                    if !Task.isCancelled { count(0) }
                default:
                    for time in 1...4 {
                        try? await Task.sleep(for: .seconds(0.5))
                        guard !Task.isCancelled else { return }
                        count(time)
                    }
                }
            }
            // Or the row of a list keeps the height it had, and the field fills it.
            .fixedSize(horizontal: false, vertical: true)
    }

    private func count(_ more: Int) {
        LineTrace.say("\(seen.name) counts \(more) for \(Int(width)), is \(Int(seen.height))")
        counted = width + CGFloat(more)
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
    /// Only so that it ends. iOS moves the page as well while the keyboard comes or the phone turns, so once is not enough.
    private static let mostWays = 5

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
        /// How often it has scrolled for the same change. A page that goes back each time has the last word.
        private var ways = 0

        @objc private func showSoon() {
            ways = 0
            sight.look { [weak self] in self?.show() }
        }

        private func show() -> [CGRect]? {
            let (list, row) = listAround()
            // Another field in the row, or on a page without rows, may be the one that is written in, and touch this.
            guard let list, let text = written(in: row ?? list),
                  bounds.contains(convert(text.center, from: text.superview))
            else { return nil }
            guard !list.isTracking, !list.isDecelerating else { return nil }
            list.layoutIfNeeded()
            let seen = list.bounds.inset(by: list.adjustedContentInset)
            let field = convert(bounds, to: list)
            var place = field
            if let row { place.size.height = row.convert(row.bounds, to: list).maxY - field.minY }
            if place.height > seen.height { place = field }
            if place.height > seen.height, let end = text.selectedTextRange?.end {
                place = text.convert(text.caretRect(for: end), to: list).insetBy(dx: 0, dy: -CommentField.vertical)
                let tooHigh = max(0, place.height - seen.height)
                // A page with a field for comments keeps a distance above that, `.safeAreaPadding(.bottom)`. What stands
                // there is seen, so the field of a row begins below the title: on an iPhone held sideways it just fits.
                if row == nil { place = place.insetBy(dx: 0, dy: tooHigh / 2) } else { place.size.height -= tooHigh }
            }
            let isTurning = window?.rootViewController?.transitionCoordinator != nil
            let way = place.maxY > seen.maxY ? place.maxY - seen.maxY : min(0, place.minY - seen.minY)
            if abs(way) > 0.5, !isTurning, !list.isScrollAnimating {
                guard ways < StaysInSight.mostWays else { return nil }
                ways += 1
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
