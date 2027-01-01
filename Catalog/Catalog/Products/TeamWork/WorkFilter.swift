import AppDesignSystem
import SwiftUI

/// Which items the list shows: the words in the search field and the conditions of the sheet.
struct WorkFilter: Equatable {
    var text = ""
    var statuses: Set<WorkItem.Status> = []
    var assignees: [Person] = []
    var reporters: [Person] = []
    var parents: Set<WorkItem.ID> = []
    /// What people put together themselves.
    var query = FilterQuery()

    /// What people look for. The keyboard leaves a space behind a word that it completes.
    var words: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Whoever looks for one item, or for those that are over, wants to find them.
    var asksForClosed: Bool { !words.isEmpty || statuses.contains(where: \.isClosed) }

    /// How many conditions there are, without the search.
    var count: Int {
        [!statuses.isEmpty, !assignees.isEmpty, !reporters.isEmpty, !parents.isEmpty].count(where: \.self)
            + query.activeCount(in: Self.fields(for: [], today: .now))
    }

    func apply(to items: [WorkItem], today: Date) -> [WorkItem] {
        let fields = Self.fields(for: items, today: today)
        return items.filter { passes($0) && query.matches($0, fields, today: today) }
    }

    private func passes(_ item: WorkItem) -> Bool {
        if !statuses.isEmpty, !statuses.contains(item.status) { return false }
        if !assignees.isEmpty, Set(assignees).isDisjoint(with: item.assignees) { return false }
        if !reporters.isEmpty, !reporters.contains(item.reporter) { return false }
        if !parents.isEmpty, !(item.parent.map(parents.contains) ?? false) { return false }
        return words.isEmpty || [item.title, item.id].contains { $0.localizedStandardContains(words) }
    }

    /// The search stays.
    mutating func clearConditions() { self = WorkFilter(text: text) }

    /// What people can put together themselves: everything that has no row of its own in the sheet. The modules are
    /// those of the items.
    static func fields(for items: [WorkItem], today: Date) -> [FilterField<WorkItem>] {
        let people = WorkData.people.map(\.item)
        let me = [WorkData.me.item]
        return [
            .text("編號", id: "id") { $0.id },
            .text("標題", id: "title") { $0.title },
            .choice("類型", id: "kind", options: WorkItem.Kind.allCases.map {
                FilterOption($0.rawValue, id: $0.id)
            }) { [$0.kind.id] },
            .choice("優先順序", id: "priority", options: WorkItem.Priority.allCases.map {
                FilterOption($0.rawValue, id: $0.id)
            }) { [$0.priority.id] },
            .people("審查者", id: "reviewers", people: people, suggestions: me) { $0.reviewers.map(\.id) },
            .people("追蹤的人", id: "watchers", people: people, suggestions: me) { $0.watchers.map(\.id) },
            .date("期限", id: "due") { $0.due },
            .date("開始日期", id: "start") { $0.start },
            .date("建立時間", id: "reported") { $0.reported },
            .date("更新時間", id: "updated") { $0.updated },
            .yesNo("已逾期", id: "overdue") { $0.isOverdue(on: today) },
            .choice("模組", id: "module", options: modules(of: items).map {
                FilterOption($0.name, id: $0.id)
            }) { [$0.module?.id].compactMap(\.self) },
            .choice("標籤", id: "labels", options: WorkData.labels.map { FilterOption($0, id: $0) }) { $0.labels },
            .number("故事點數", id: "points", unit: "點") { $0.points.map(Double.init) },
            .text("影響版本", id: "version") { $0.version },
            .text("設計連結", id: "design") { $0.design?.absoluteString },
            .text("說明", id: "details") { String($0.details.characters) },
        ]
    }

    /// What the server finds. Before people type it suggests the items that have parts.
    static func parents(in items: [WorkItem], for text: String) -> [WorkItem] {
        guard text.isEmpty else {
            return items.filter { item in
                item.kind != .sub && [item.id, item.title].contains { $0.localizedStandardContains(text) }
            }
        }
        let used = Set(items.compactMap(\.parent))
        return items.filter { used.contains($0.id) }
    }

    private static func modules(of items: [WorkItem]) -> [Module] {
        items.first?.project.leaves ?? []
    }
}
