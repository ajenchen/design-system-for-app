import AppDesignSystem
import SwiftUI

/// The order of the items, their groups, and whether the list has those that are over.
struct WorkOptions: Equatable {
    enum Order: String, CaseIterable, Identifiable {
        case updated = "更新時間"
        case reported = "建立時間"
        case due = "期限"
        case priority = "優先順序"
        case title = "標題"

        var id: Self { self }
        /// The usual direction: what is new or important comes first, and what is due soon.
        var startsAscending: Bool {
            switch self {
            case .updated, .reported, .priority: false
            case .due, .title: true
            }
        }
    }

    enum Grouping: String, CaseIterable, Identifiable {
        case status = "狀態"
        case kind = "類型"
        case priority = "優先順序"
        case assignee = "負責人"
        case module = "模組"
        case none = "不分組"

        var id: Self { self }
    }

    struct Group: Identifiable {
        /// Empty when the list is not in groups.
        let id: String
        let items: [WorkItem]
    }

    private(set) var order = Order.updated
    private var isReversed = false
    var grouping = Grouping.none
    /// As in Reminders: what is done leaves the list until somebody asks for it.
    var showsClosed = false

    var isAscending: Bool { order.startsAscending != isReversed }

    /// Whether the list has an item, and the number beside its project counts it. Sub-items are in the item they belong to,
    /// unless somebody looks for something. The item that is open stays while it is, also when somebody has just
    /// finished it.
    func shows(
        _ item: WorkItem, open: WorkItem.ID?, withSubItems: Bool = false, withClosed: Bool = false
    ) -> Bool {
        (withSubItems || item.kind != .sub) && (withClosed || showsClosed || !item.status.isClosed || item.id == open)
    }

    /// Choosing the same order again turns it round, as in Files.
    mutating func choose(_ order: Order) {
        isReversed = order == self.order && !isReversed
        self.order = order
    }

    func groups(_ items: [WorkItem]) -> [Group] {
        let sorted = items.sorted { isReversed ? isBefore($1, $0) : isBefore($0, $1) }
        let names: [String]
        let name: (WorkItem) -> String
        switch grouping {
        case .status: (names, name) = (WorkItem.Status.allCases.map(\.rawValue), \.status.rawValue)
        case .kind: (names, name) = (WorkItem.Kind.allCases.map(\.rawValue), \.kind.rawValue)
        case .priority: (names, name) = (WorkItem.Priority.allCases.map(\.rawValue), \.priority.rawValue)
        case .assignee:
            let nobody = "沒有負責人"
            (names, name) = (WorkData.people.map(\.name) + [nobody], { $0.assignees.first?.name ?? nobody })
        case .module:
            let nothing = "沒有模組"
            (names, name) = (WorkData.modules.map(\.name) + [nothing], { $0.module?.name ?? nothing })
        case .none: return sorted.isEmpty ? [] : [Group(id: "", items: sorted)]
        }
        let groups = Dictionary(grouping: sorted, by: name)
        return names.compactMap { name in groups[name].map { Group(id: name, items: $0) } }
    }

    /// What has no due date comes last in both directions.
    private var noDate: Date { isReversed ? .distantPast : .distantFuture }

    private func isBefore(_ first: WorkItem, _ second: WorkItem) -> Bool {
        switch order {
        case .updated: first.updated > second.updated
        case .reported: first.reported > second.reported
        case .due: (first.due ?? noDate, second.reported) < (second.due ?? noDate, first.reported)
        case .priority: (first.rank, second.reported) < (second.rank, first.reported)
        case .title: first.title.localizedStandardCompare(second.title) == .orderedAscending
        }
    }
}

private extension WorkItem {
    /// 0 for the most important ones.
    var rank: Int { Priority.allCases.firstIndex(of: priority) ?? 0 }
}
