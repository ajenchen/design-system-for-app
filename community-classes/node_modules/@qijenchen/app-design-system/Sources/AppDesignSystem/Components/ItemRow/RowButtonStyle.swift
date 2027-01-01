import SwiftUI

/// A button at the end of a row is the small gray one of TestFlight, 28 high, in the middle of its touch target.
struct RowButtonStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let small = Button(role: configuration.role) {} label: { configuration.label }
            .buttonStyle(.bordered)
            // 「更新」 is 28 high there: https://apps.apple.com/tw/app/id899247664
            .controlSize(.small)
        TouchTargetButton(configuration: configuration) {
            small
        } look: {
            // Only to look at: the button around it is the one that people touch and that VoiceOver finds.
            small.allowsHitTesting(false).accessibilityRepresentation { configuration.label }
        }
    }
}
