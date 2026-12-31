import SwiftUI

public extension View {
    /// Adds the cancel button of a sheet in which people fill something in. When there are changes, the button asks
    /// before it throws them away, and so does pulling the sheet down. Put it on the first screen inside the
    /// `NavigationStack` of the sheet. Rules: Sheet.spec.md.
    ///
    /// - Parameter question: For something new, with its name: 「確定要捨棄新的預約嗎？」. Without it, the question is
    ///   about changes.
    func sheetCancelButton(hasChanges: Bool = false, question: LocalizedStringResource? = nil) -> some View {
        modifier(SheetCancelButton(hasChanges: hasChanges, question: question))
    }
}

private struct SheetCancelButton: ViewModifier {
    let hasChanges: Bool
    let question: LocalizedStringResource?

    @State private var asks = false
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        content
            .interactiveDismissDisabled(hasChanges)
            .background { SheetPull { asks = hasChanges } }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) {
                        if hasChanges { asks = true } else { dismiss() }
                    }
                    .confirmationDialog(
                        question.map { Text($0) } ?? Text(word("確定要捨棄更動嗎？", in: "Sheet")),
                        isPresented: $asks, titleVisibility: .visible
                    ) {
                        Button(word("捨棄所作更動", in: "Sheet"), role: .destructive) { dismiss() }
                    }
                }
            }
    }
}
