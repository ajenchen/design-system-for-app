import SwiftUI

/// 「更多」 in the title bar: what a page can do besides, without a button of its own. When space is short, iOS puts
/// other buttons of the bar into the same menu. Rules: NavigationBar.spec.md.
///
///     .toolbar {
///         MoreMenu {
///             Section {
///                 Button("複製", systemImage: "plus.square.on.square") { … }
///                 Button("搬移⋯", systemImage: "folder") { … }
///             }
///             Section {
///                 Button("刪除", systemImage: "trash", role: .destructive) { … }
///             }
///         }
///     }
///
/// It has no `disabled`: write that at the actions. A question before something is deleted belongs to the page.
public struct MoreMenu<Actions: View>: ToolbarContent {
    private let actions: Actions

    public init(@ViewBuilder actions: () -> Actions) {
        self.actions = actions()
    }

    public var body: some ToolbarContent {
        if #available(iOS 27, *) {
            ToolbarOverflowMenu { actions }
        } else {
            ToolbarItem(placement: .topBarTrailing) {
                Menu(word("更多", in: "NavigationBar"), systemImage: "ellipsis") { actions }
            }
        }
    }
}
