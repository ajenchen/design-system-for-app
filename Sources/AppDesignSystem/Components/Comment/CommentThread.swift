import SwiftUI
import UIKit

/// A comment and its replies, one row each in a `List`. A line runs from picture to picture, as in a conversation of
/// Messages, but not in `replyThread(item:thread:)`, where nothing else is. Rules: Comment.spec.md.
public struct CommentThread<Comments: RandomAccessCollection, Row: View>: View where Comments.Element: Identifiable {
    private let comments: Comments
    private let row: (Comments.Element) -> Row
    @Environment(\.isReplyThread) private var isReplyThread

    /// - Parameters:
    ///   - comments: The first one, then all the replies, also the reply to a reply.
    ///   - row: A `Comment`.
    public init(_ comments: Comments, @ViewBuilder row: @escaping (Comments.Element) -> Row) {
        self.comments = comments
        self.row = row
    }

    public var body: some View {
        ForEach(comments) { comment in
            let line = ThreadLine(goesUp: comment.id != comments.first?.id, goesDown: comment.id != comments.last?.id)
            row(comment)
                .environment(\.threadLine, isReplyThread ? ThreadLine() : line)
                .environment(\.isNewestReply, comment.id == comments.last?.id)
                .preference(key: NewestReplyKey.self, value: newest)
        }
    }

    /// Every row says it, because a list makes only those that are seen.
    private var newest: NewestReply? {
        guard let first = comments.first, let last = comments.last else { return nil }
        return NewestReply(id: last.id, thread: first.id) { $0.scrollTo(last.id, anchor: .bottom) }
    }
}

/// The last comment of a thread, and how the list around it scrolls there.
struct NewestReply: Equatable {
    let id: AnyHashable
    /// The comment that it answers.
    let thread: AnyHashable
    let show: (ScrollViewProxy) -> Void

    static func == (one: NewestReply, other: NewestReply) -> Bool { (one.id, one.thread) == (other.id, other.thread) }
}

struct NewestReplyKey: PreferenceKey {
    static var defaultValue: NewestReply? { nil }

    static func reduce(value: inout NewestReply?, nextValue: () -> NewestReply?) { value = nextValue() ?? value }
}

/// Whether the line of a thread reaches the row above and the row below.
struct ThreadLine: Equatable {
    var goesUp = false
    var goesDown = false
}

extension EnvironmentValues {
    /// `CommentThread` says so.
    @Entry var threadLine = ThreadLine()

    /// Whether no reply has come after this one. `CommentThread` says so.
    @Entry var isNewestReply = false
}

extension View {
    /// The line runs through the middle of this, and stops before and after it.
    func threadPicture() -> some View {
        anchorPreference(key: ThreadPlaceKey.self, value: .bounds) { ThreadPlace(column: $0, stop: $0) }
    }

    /// The line runs through the middle of this. Where it stops says something else.
    func threadColumn() -> some View {
        anchorPreference(key: ThreadPlaceKey.self, value: .bounds) { ThreadPlace(column: $0) }
    }

    /// The line stops before and after this, wherever it runs.
    func threadStop() -> some View {
        anchorPreference(key: ThreadPlaceKey.self, value: .bounds) { ThreadPlace(stop: $0) }
    }

    /// Draws the part of the line that belongs to this row.
    func withThreadLine(isPale: Bool) -> some View { modifier(WithThreadLine(isPale: isPale)) }
}

private struct ThreadPlace {
    var column: Anchor<CGRect>?
    var stop: Anchor<CGRect>?
}

private struct ThreadPlaceKey: PreferenceKey {
    static var defaultValue: ThreadPlace { ThreadPlace() }

    static func reduce(value: inout ThreadPlace, nextValue: () -> ThreadPlace) {
        let next = nextValue()
        value.column = value.column ?? next.column
        value.stop = value.stop ?? next.stop
    }
}

private struct WithThreadLine: ViewModifier {
    let isPale: Bool
    @Environment(\.threadLine) private var line

    func body(content: Content) -> some View {
        content.backgroundPreferenceValue(ThreadPlaceKey.self) { place in
            if line != ThreadLine(), let column = place.column, let stop = place.stop {
                GeometryReader { row in
                    ThreadLineView(line: line, middle: row[column].midX, stop: row[stop])
                }
                .pale(isPale)
                .accessibilityHidden(true)
            }
        }
    }
}

/// SwiftUI does not say how much a list leaves free around the content of a row, and the line crosses that.
private struct ThreadLineView: UIViewRepresentable {
    let line: ThreadLine
    let middle: CGFloat
    let stop: CGRect

    func makeUIView(context: Context) -> LineView { LineView() }

    func updateUIView(_ view: LineView, context: Context) {
        view.line = line
        view.middle = middle
        view.stop = stop
        view.setNeedsLayout()
    }

    final class LineView: UIView {
        var line = ThreadLine()
        var middle: CGFloat = 0
        var stop = CGRect.zero

        /// Both measured in Apple's picture of a group: https://support.apple.com/zh-tw/guide/iphone/iph6c75e9c87/ios
        private let width: CGFloat = 4
        private let gap: CGFloat = 5
        private let above = UIView()
        private let below = UIView()

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            // Round where it ends, and straight where it goes on in the next row.
            above.layer.maskedCorners = [.layerMinXMaxYCorner, .layerMaxXMaxYCorner]
            below.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
            for part in [above, below] {
                // As grey as the bubble of somebody else.
                part.backgroundColor = .secondarySystemFill
                part.layer.cornerRadius = width / 2
                addSubview(part)
            }
        }

        required init?(coder: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            let row = around(UICollectionViewCell.self).map { convert($0.bounds, from: $0) } ?? bounds
            draw(above, from: row.minY, to: stop.minY - gap, if: line.goesUp)
            draw(below, from: stop.maxY + gap, to: row.maxY, if: line.goesDown)
        }

        private func draw(_ part: UIView, from top: CGFloat, to bottom: CGFloat, if isThere: Bool) {
            part.isHidden = !isThere || bottom <= top
            part.frame = CGRect(x: middle - width / 2, y: top, width: width, height: max(0, bottom - top))
        }
    }
}
