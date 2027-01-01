import SwiftUI

public extension LabelStyle where Self == BesideUnreadLabelStyle {
    /// For a button in a group whose rows say `isUnread`, such as 「新增子任務」 below them: its symbol and its words begin
    /// where theirs do. Rules: ItemRow.spec.md.
    static var besideUnread: BesideUnreadLabelStyle { BesideUnreadLabelStyle() }
}

public struct BesideUnreadLabelStyle: LabelStyle {
    public func makeBody(configuration: Configuration) -> some View {
        // A list takes a label apart before it makes the row, and then nobody knows yet in which list it stands. What is
        // in a `ZStack` is asked in the row, as in `RowOrTitle`.
        ZStack { BesideUnreadLabel(configuration: configuration) }
    }
}

private struct BesideUnreadLabel: View {
    let configuration: LabelStyleConfiguration

    @Environment(\.listEnvironment) private var list

    var body: some View {
        Label(configuration).padding(.leading, UnreadDot.inset(in: list))
    }
}
