import SwiftUI

/// The whole content of a sheet in which people put several conditions together, as 過濾 in Numbers. The list behind
/// it changes at once, so there is nothing to confirm. Rules: FilterEditor.spec.md.
public struct FilterEditor<Item>: View {
    @Binding private var filter: FilterQuery
    private let fields: [FilterField<Item>]
    private let limit: Int?

    @Environment(\.dismiss) private var dismiss

    /// - Parameter limit: How many rules there can be in all, when a server takes no more.
    public init(_ filter: Binding<FilterQuery>, fields: [FilterField<Item>], limit: Int? = nil) {
        _filter = filter
        self.fields = fields
        self.limit = limit
    }

    public var body: some View {
        NavigationStack {
            FilterPage($filter, fields: fields, limit: limit)
                .navigationTitle(word("過濾", in: "FilterEditor"))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .close) { dismiss() }
                    }
                }
        }
    }
}
