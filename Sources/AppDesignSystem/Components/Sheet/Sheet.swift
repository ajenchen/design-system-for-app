import SwiftUI

public extension View {
    /// Adds the cancel button of a sheet in which people fill something in. When there are changes, the button asks
    /// before it throws them away, and so does pulling the sheet down, on this page and on every page it leads to. Put
    /// it on the first screen inside the `NavigationStack` of the sheet. Rules: Sheet.spec.md.
    ///
    /// - Parameter question: For something new, with its name: 「確定要捨棄這次借用嗎？」. Without it, the question is
    ///   about changes.
    func sheetCancelButton(
        hasChanges: @autoclosure @escaping @MainActor () -> Bool = false, question: LocalizedStringResource? = nil
    ) -> some View {
        modifier(SheetCancelButton(hasChanges: hasChanges(), hasChangesNow: hasChanges, question: question))
    }
}

private struct SheetCancelButton: ViewModifier {
    let hasChanges: Bool
    /// iOS need not draw this page again for what somebody changes on a later one.
    let hasChangesNow: @MainActor () -> Bool
    let question: LocalizedStringResource?

    @State private var asks = false
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            .interactiveDismissDisabled(hasChanges)
            .background {
                SheetPull(hasChanges: hasChangesNow, title: title, discard: { dismiss() }, ask: { asks = true })
                    .accessibilityHidden(true)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) {
                        if hasChangesNow() { asks = true } else { dismiss() }
                    }
                    .confirmationDialog(Text(title), isPresented: $asks, titleVisibility: .visible) {
                        Button(word("捨棄所作更動", in: "Sheet"), role: .destructive) { dismiss() }
                    }
                }
            }
    }

    private var title: String {
        question.map { String(localized: $0) } ?? word("確定要捨棄更動嗎？", in: "Sheet")
    }
}
