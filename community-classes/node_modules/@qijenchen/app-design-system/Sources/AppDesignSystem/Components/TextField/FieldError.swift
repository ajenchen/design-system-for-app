import SpecRecorder
import SwiftUI

public extension View {
    /// Says under a row of a form what is wrong with it and how to put it right. `nil` means that nothing is wrong.
    /// Works on every row: a text field, a date, a picker. Rules: TextField.spec.md.
    func fieldError(_ message: LocalizedStringResource?) -> some View {
        fieldError(message.map { String(localized: $0) })
    }

    @_disfavoredOverload
    func fieldError(_ message: String?) -> some View {
        modifier(FieldError(message: message))
    }
}

extension EnvironmentValues {
    /// Whether the app already says what is wrong with this row. Then the row keeps its own message to itself.
    @Entry var hasFieldError = false
}

private struct FieldError: ViewModifier {
    let message: String?

    func body(content: Content) -> some View {
        // The stack is always there, so that the field stays the same view and keeps its focus when the message comes.
        VStack(alignment: .leading) {
            content
                .environment(\.hasFieldError, message != nil)
                .accessibilityHint(message ?? "", isEnabled: message != nil)
            if let message {
                line(message)
            }
        }
        .animation(.default, value: message)
        .onChange(of: message) { _, message in
            guard let message else { return }
            // After what VoiceOver is saying, which is the name of the field the person has just moved to.
            var announcement = AttributedString(message)
            announcement.accessibilitySpeechAnnouncementPriority = .low
            AccessibilityNotification.Announcement(announcement).post()
        }
    }

    private func line(_ message: String) -> some View {
        let color = NamedColor(.errorText)
        // As a `Label` in the text below a group, `error-symbol`. In a row a `Label` would take the place of an icon.
        return HStack(alignment: .firstTextBaseline) {
            Image(systemName: "exclamationmark.circle")
                .accessibilityHidden(true)
            Text(message)
        }
        .font(.footnote)
        .foregroundStyle(color.color)
        .accessibilityElement(children: .combine)
        .spec(
            "FieldError",
            label: message,
            tokens: [.font(.footnote), .foreground(color)],
            usage: ".fieldError(\"\(message)\")"
        )
    }
}
