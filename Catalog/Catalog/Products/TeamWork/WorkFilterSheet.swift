import AppDesignSystem
import SwiftUI

/// Which items the list shows. It changes at once behind the sheet, so there is nothing to cancel.
struct WorkFilterSheet: View {
    private enum Page: Hashable {
        case status, assignees, reporters, parents, others
    }

    @Binding var filter: WorkFilter
    /// All items of the project.
    let items: [WorkItem]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.today) private var today

    private var fields: [FilterField<WorkItem>] { WorkFilter.fields(for: items, today: today) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    link("狀態", to: .status, count: filter.statuses.count)
                    link("負責人", to: .assignees, count: filter.assignees.count)
                    link("提出的人", to: .reporters, count: filter.reporters.count)
                    link("上層工作", to: .parents, count: filter.parents.count)
                    link("更多過濾條件", to: .others, count: filter.query.activeCount(in: fields))
                }
                if filter.count > 0 {
                    Section {
                        Button("移除過濾條件") { withAnimation { filter.clearConditions() } }
                    }
                }
            }
            .navigationTitle("過濾條件")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .status: WorkStatusFilter(statuses: $filter.statuses)
                case .assignees: WorkPeopleList(title: "負責人", people: $filter.assignees)
                case .reporters: WorkPeopleList(title: "提出的人", people: $filter.reporters)
                case .parents: WorkParentFilter(items: items, parents: $filter.parents)
                case .others:
                    FilterPage($filter.query, fields: fields)
                        .navigationTitle("更多過濾條件")
                }
            }
        }
    }

    private func link(_ title: String, to page: Page, count: Int) -> some View {
        NavigationLink(value: page) {
            LabeledContent(title, value: count == 0 ? "任何" : "\(count)個")
        }
    }
}

/// Several states at once.
private struct WorkStatusFilter: View {
    @Binding var statuses: Set<WorkItem.Status>

    var body: some View {
        SelectionList(
            WorkItem.Status.allCases,
            selection: Binding {
                Set(statuses.map(\.id))
            } set: { ids in
                statuses = Set(WorkItem.Status.allCases.filter { ids.contains($0.id) })
            }
        ) { status in
            Label {
                Text(status.rawValue)
            } icon: {
                Image(systemName: status.symbol).foregroundStyle(status.color?.color ?? .secondary)
            }
        }
        .navigationTitle("狀態")
    }
}

/// The items that others belong to. A project can have thousands, so the server looks for them.
private struct WorkParentFilter: View {
    let items: [WorkItem]
    @Binding var parents: Set<WorkItem.ID>

    var body: some View {
        SelectionList(
            from: .search { text in
                try await WorkNetwork.wait()
                return find(text)
            },
            selection: $parents,
            prompt: "搜尋標題或編號",
            row: { WorkReference(item: $0) }
        )
        // Titles are as long as somebody wrote them, and here is the only place to read them while choosing.
        .rows(.fromTop)
        .navigationTitle("上層工作")
    }

    private func find(_ text: String) -> [SelectionSection<WorkItem>] {
        let found = WorkFilter.parents(in: items, for: text)
        guard text.isEmpty else { return [SelectionSection(found)] }
        let suggestions = SelectionSection("建議", found.filter { !parents.contains($0.id) })
        let chosen = items.filter { parents.contains($0.id) }
        return chosen.isEmpty ? [suggestions] : [SelectionSection("已選取", chosen), suggestions]
    }
}
