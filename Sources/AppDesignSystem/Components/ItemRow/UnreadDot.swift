import SwiftUI
import UIKit

/// The dot of what is not read, in the middle of the room that Messages keeps free before every row: `item-row-unread`.
struct UnreadDot: View {
    /// From the edge of the row to its content: `item-row-unread-room`.
    fileprivate static let room: CGFloat = 26
    private static let diameter: CGFloat = 11

    @Environment(\.displayScale) private var scale

    /// From the start of the content to the middle of that room. An alignment guide does not reach the row from here, a
    /// distance does. iOS turns it round for people who read from right to left: `testRightToLeft`. Where the middle is
    /// not a whole pixel, Messages begins one earlier: `item-row-unread-edge`.
    private var toMiddle: CGFloat {
        ((Self.room - Self.diameter) / 2 * scale).rounded(.down) / scale - Self.room
    }

    var body: some View {
        Circle()
            .fill(RowStyle(.accentColor))
            .frame(width: Self.diameter, height: Self.diameter)
            .offset(x: toMiddle)
            .accessibilityLabel(word("未讀", in: "ItemRow"))
            .accessibilitySortPriority(1)
    }
}

/// The room before a row of what people receive, with its dot, and before a button below such rows.
struct UnreadRoom: ViewModifier {
    /// `nil` for a row without that room.
    let isUnread: Bool?
    /// What iOS keeps free before the row itself, once it is laid out.
    @State private var read: CGFloat?
    @ListAround private var list

    func body(content: Content) -> some View {
        content
            .overlay(alignment: Alignment(horizontal: .leading, vertical: .rowTouch)) {
                if isUnread == true, list.isList { UnreadDot() }
            }
            .padding(.leading, isUnread != nil && list.isList ? max(0, UnreadDot.room - margin) : 0)
            .background {
                if isUnread != nil, list.isList {
                    MarginReader(margin: margin, changed: { read = $0 }).accessibilityHidden(true).allowsHitTesting(false)
                }
            }
    }

    /// Where it is this much, as on an iPhone that stands, the row does not move any more.
    private var margin: CGFloat {
        if let read { return read }
        return switch list {
        case .plain: 16
        // A column of a wide screen.
        case .sidebar, .sidebarPlain: 8
        default: 20
        }
    }
}

/// Behind a row with its room: reads how far from the edge of its cell it begins. That is not the same on every screen, and 0
/// beside the camera of an iPhone that lies on its side: `testRoomAndLineWhateverMarginIOSGives`.
private struct MarginReader: UIViewRepresentable {
    /// What the row was laid out with.
    let margin: CGFloat
    let changed: @MainActor (CGFloat) -> Void

    func makeUIView(context: Context) -> MarginView { MarginView() }

    func updateUIView(_ view: MarginView, context: Context) {
        if let before = view.margin, before != margin { view.hasMoved = true }
        view.margin = margin
        view.changed = changed
        view.setNeedsLayout()
    }
}

private final class MarginView: UIView {
    var margin: CGFloat?
    var hasMoved = false
    var changed: (@MainActor (CGFloat) -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let margin, let cell = around(UICollectionViewCell.self), bounds.width > 0 else { return }
        if hasMoved {
            hasMoved = false
            // The line of iOS below the words follows them only when the cell asks for its size again.
            Task { [weak cell] in cell?.invalidateIntrinsicContentSize() }
        }
        // The circles of editing stand before the row, and it keeps its room beside them.
        guard !cell.configurationState.isEditing else { return }
        let (box, width) = (convert(bounds, to: cell.contentView), cell.contentView.bounds.width)
        let start = effectiveUserInterfaceLayoutDirection == .rightToLeft ? width - box.maxX : box.minX
        guard abs(start - margin) > 0.1 else { return }
        // Not in the middle of a layout.
        Task { [weak self] in self?.changed?(start) }
    }
}
