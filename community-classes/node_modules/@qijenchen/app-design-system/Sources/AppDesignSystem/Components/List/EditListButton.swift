import SwiftUI

/// The `EditButton` of iOS in the title bar: 編輯, then ✓. On an iPhone Duo with its buttons at the side, 編輯 would stay
/// on top and ✓ go to the side, so both stay on top. Rules: List.spec.md.
///
///     .toolbar { EditListButton() }
public struct EditListButton: ToolbarContent {
    public init() {}

    public var body: some ToolbarContent {
        if #available(iOS 27.1, *) {
            ToolbarItem(placement: .topBarTrailing) { EditButton() }
                .axisBehavior(.horizontalOnly)
        } else {
            ToolbarItem(placement: .topBarTrailing) { EditButton() }
        }
    }
}
