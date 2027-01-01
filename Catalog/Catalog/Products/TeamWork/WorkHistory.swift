import AppDesignSystem
import SwiftUI

/// Who changed what, one section for each day. A row says the old and the new value.
struct WorkHistory: View {
    let item: WorkItem

    @Environment(WorkStore.self) private var store

    var body: some View {
        List {
            ChangeHistory(item.changes, date: \.date) { change in
                if change.before == nil, change.after == nil {
                    ChangeRow("建立了這件工作", by: change.author.item, at: change.date)
                } else {
                    ChangeRow([field(change)], by: change.author.item, at: change.date)
                }
            }
        }
    }

    /// The values are words, as in their field.
    private func field(_ change: WorkItem.Change) -> FieldChange {
        switch WorkFact(rawValue: change.field) {
        // Photos have no row of their own. They come and go like people.
        case .assignees, .reviewers, .watchers, .labels, nil:
            let (before, after) = (names(change.before), names(change.after))
            return FieldChange(
                change.field, added: after.filter { !before.contains($0) },
                removed: before.filter { !after.contains($0) }
            )
        case .parent:
            return FieldChange(change.field, from: title(change.before), to: title(change.after))
        default:
            return FieldChange(change.field, from: change.before, to: change.after)
        }
    }

    private func title(_ id: WorkItem.ID?) -> String? { id.map { store.item($0)?.title ?? $0 } }

    private func names(_ text: String?) -> [String] { text?.components(separatedBy: "、") ?? [] }
}
