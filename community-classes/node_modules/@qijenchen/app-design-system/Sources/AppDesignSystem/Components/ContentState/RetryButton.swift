import SwiftUI

/// 再試一次, wherever something of the library failed. It shows and says that it is working until `retry` is done.
///
/// Without a network nobody has to press it, see `onNetworkReturn`. After any other failure the phone cannot know when
/// to try, and it waits for a person.
struct RetryButton: View {
    /// What is wrong. The button is gone when trying again helped.
    let failure: String
    var isOffline = false
    let retry: @MainActor () async -> Void
    /// What was wrong when the button was pressed, as long as it is working.
    @State private var tried: String?

    var body: some View {
        Button {
            start()
        } label: {
            WorkingButtonLabel(
                title: tried == nil ? word("再試一次") : working, systemImage: nil, isWorking: tried != nil
            )
        }
        .onNetworkReturn(isOffline: isOffline) { start() }
        .onChange(of: tried) { before, now in
            // Something else that is wrong now is announced by the one that shows it.
            guard now != nil || before == failure else { return }
            AccessibilityNotification.Announcement(now == nil ? failure : working).post()
        }
    }

    private var working: String { word("重試中⋯") }

    private func start() {
        guard tried == nil else { return }
        tried = failure
        Task {
            await retry()
            tried = nil
        }
    }
}
