import SwiftUI

extension View {
    /// VoiceOver says once how many things a search has found, as soon as they are others. That nothing was found says
    /// `contentState`.
    func saysHowManyFound(_ found: [some Hashable], isSearching: Bool) -> some View {
        onChange(of: found) {
            guard isSearching, !found.isEmpty else { return }
            AccessibilityNotification.Announcement("找到\(found.count)件").post()
        }
    }
}
