import SwiftUI
import UIKit

/// The dot of what is not read, in the middle of the room that Messages keeps free before every row: `item-row-unread`.
struct UnreadDot: View {
    /// From the edge of the row to its content: `item-row-unread-room`.
    private static let room: CGFloat = 26
    private static let diameter: CGFloat = 11

    /// What a row adds to the margin that iOS gives it. The margin itself is only known after the first layout, and iOS
    /// does not move the line below the row any more when the row moves then.
    static func inset(in list: UIListEnvironment) -> CGFloat {
        switch list {
        case .none, .unspecified: 0
        case .plain: room - 16
        // A column of a wide screen.
        case .sidebar, .sidebarPlain: room - 8
        default: room - 20
        }
    }

    @Environment(\.displayScale) private var scale
    @Environment(\.layoutDirection) private var direction

    /// From the start of the content to the middle of that room. An alignment guide does not reach the row from here, a
    /// distance does. iOS does not turn a distance round for people who read from right to left. Where the middle is not a
    /// whole pixel, Messages begins one earlier: `item-row-unread-edge`.
    private var toMiddle: CGFloat {
        ((Self.room - Self.diameter) / 2 * scale).rounded(.down) / scale - Self.room
    }

    var body: some View {
        Circle()
            .fill(RowStyle(.accentColor))
            .frame(width: Self.diameter, height: Self.diameter)
            .offset(x: direction == .rightToLeft ? -toMiddle : toMiddle)
            .accessibilityLabel(word("未讀", in: "ItemRow"))
            .accessibilitySortPriority(1)
    }
}
