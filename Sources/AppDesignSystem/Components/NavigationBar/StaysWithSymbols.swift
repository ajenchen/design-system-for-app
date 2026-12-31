import SwiftUI

public extension ToolbarContent {
    /// For a button of the title bar that becomes a ring while something is sent. On an iPhone Duo with its buttons at the
    /// side the ring would stand on top, so the item would jump there and back. Rules: NavigationBar.spec.md.
    ///
    ///     ToolbarItem(placement: .confirmationAction) {
    ///         if isSending {
    ///             ProgressView().accessibilityLabel("傳送中⋯")
    ///         } else {
    ///             Button("傳送", systemImage: "checkmark", role: .confirm) { … }
    ///         }
    ///     }
    ///     .staysWithSymbols()
    @ToolbarContentBuilder func staysWithSymbols() -> some ToolbarContent {
        if #available(iOS 27.1, *) {
            self.axisBehavior(.verticalPreferred)
        } else {
            self
        }
    }
}
