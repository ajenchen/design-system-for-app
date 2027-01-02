import SwiftUI
import UIKit

/// Behind a comment: what was just sent stays above the composer, as in Messages, and so does the newest reply.
///
/// A comment gets lower when it has arrived, because 「傳送中」 is gone. An iPhone Duo then puts the title of the page back
/// above the list, and that pushes the comment under the composer. To scroll there once more is too early, so this looks
/// where the comment really is until nothing moves. Whoever has scrolled away from it stays there.
struct SentInSight: UIViewRepresentable {
    let isSending: Bool
    @Environment(\.isNewestReply) private var isNewest
    @Environment(\.followReplies) private var follow

    func makeUIView(context: Context) -> SentView { SentView(isSending: isSending) }

    func updateUIView(_ view: SentView, context: Context) {
        view.isSending = isSending
        view.follow = follow
        view.isNewest = isNewest
    }

    final class SentView: UIView {
        var isSending: Bool {
            didSet {
                // Whoever sends it again wants to see it.
                guard isSending != oldValue, isSending || isSeen else { return }
                ways = 0
                sight.look { [weak self] in self?.show() }
            }
        }

        var follow: (@MainActor () -> Void)?
        /// The row of the reply that came after it may not be there yet, so this one says that it was seen until then.
        var isNewest = false {
            didSet { if oldValue, !isNewest, isSeen { Task { follow?() } } }
        }

        private let sight = UntilStill()
        /// How often the list went there for the same change. iOS has the last word.
        private var ways = 0

        init(isSending: Bool) {
            self.isSending = isSending
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Only made in code") }

        /// How far the end of the comment lies below what is seen of the list, or `nil` while somebody scrolls.
        private var below: CGFloat? {
            let (list, row) = listAround()
            guard let list, let row, !list.isTracking, !list.isDecelerating else { return nil }
            return row.convert(row.bounds, to: list).maxY - list.bounds.inset(by: list.adjustedContentInset).maxY
        }

        /// Also when the list is on its way there.
        private var isSeen: Bool {
            guard let below else { return false }
            return below <= 1 || listAround().list?.isScrollAnimating == true
        }

        private func show() -> [CGRect]? {
            let (list, row) = listAround()
            guard let list, let row, ways < 5 else { return nil }
            list.layoutIfNeeded()
            guard let below else { return nil }
            if below > 0.5, !list.isScrollAnimating {
                ways += 1
                let offset = CGPoint(x: list.contentOffset.x, y: list.contentOffset.y + below)
                list.setContentOffset(offset, animated: true)
            }
            return list.isScrollAnimating ? [] : [row.convert(row.bounds, to: nil), list.bounds]
        }
    }
}
