import AppDesignSystem
import SwiftUI

/// What people write right on the page of an item.
enum WorkText {
    case title, details, steps, remark
}

/// A long text, written where it stands and kept with every letter, as in Reminders and Notes. Who may not change it
/// reads it in the same place.
struct WorkWords: View {
    let title: String
    let place: WorkText
    @Binding var text: AttributedString
    /// Shown while there is no text, instead of the title.
    var prompt: String?
    let focus: FocusState<WorkText?>.Binding

    @Environment(WorkStore.self) private var store

    /// Whoever cannot write does not see that there is nothing.
    static func areShown(_ text: AttributedString, in store: WorkStore) -> Bool {
        store.canEdit || !text.characters.isEmpty
    }

    var body: some View {
        if store.canEdit {
            RichTextEditor(title, text: $text, prompt: prompt)
                .focused(focus, equals: place)
        } else {
            RichText(text)
        }
    }
}

/// Is only there while somebody writes, and puts the keyboard away. Everything is kept already.
struct WorkWritingEnd: ToolbarContent {
    let focus: FocusState<WorkText?>.Binding

    var body: some ToolbarContent {
        if focus.wrappedValue != nil {
            if #available(iOS 27, *) {
                // A folded iPhone Duo with its keyboard has room for three buttons, and with a bar above that one for two.
                button.visibilityPriority(.high)
            } else {
                button
            }
        }
    }

    private var button: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button("完成", systemImage: "checkmark", role: .confirm) { focus.wrappedValue = nil }
        }
    }
}
