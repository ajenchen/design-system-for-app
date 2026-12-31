import SwiftUI

/// The red mark on something that did not arrive. A tap says why and offers to try again, as on a message of iOS that
/// was not delivered.
struct FailureMark<Others: View>: View {
    /// What VoiceOver says.
    let label: String
    /// Above the button that tries again.
    let reason: String
    /// `nil` when that cannot help. Without anything else to do, the mark is no button then.
    let retry: (@MainActor () async -> Void)?
    /// What else can be done with it, below trying again, where the mark is the only button.
    let others: Others

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var asks = false
    @State private var isWorking = false

    init(label: String, reason: String, retry: (@MainActor () async -> Void)?, others: Others) {
        self.label = label
        self.reason = reason
        self.retry = retry
        self.others = others
    }

    private var hasOthers: Bool { Others.self != EmptyView.self }

    var body: some View {
        if isWorking {
            ProgressView().accessibilityLabel(word("重試中⋯"))
        } else if retry != nil || hasOthers {
            Button { asks = true } label: { mark }
                .touchTarget()
                .accessibilityLabel(label)
                .confirmationDialog(reason, isPresented: $asks, titleVisibility: .visible) {
                    if let retry {
                        Button(word("再試一次")) {
                            isWorking = true
                            Task {
                                await retry()
                                isWorking = false
                            }
                        }
                    }
                    others
                }
        } else {
            mark.accessibilityLabel(label)
        }
    }

    private var mark: some View {
        Image(systemName: "exclamationmark.circle")
            // About 21 wide, as in https://support.apple.com/zh-tw/118433
            .imageScale(.large)
            .foregroundStyle(ColorToken.errorText.color)
            // One line high, so it stands beside the name, where the menu was. In Messages it makes a message not higher
            // either: https://support.apple.com/zh-tw/118433
            .frame(height: UIFont.TextStyle.body.font(at: dynamicTypeSize).lineHeight)
    }
}

extension View {
    /// Tells people who use VoiceOver about something that fails while they are doing something else.
    /// - Parameter failure: `nil` as long as nothing has failed.
    func announcesFailure(_ failure: String?) -> some View {
        onChange(of: failure) { _, failure in
            if let failure { AccessibilityNotification.Announcement(failure).post() }
        }
    }
}
