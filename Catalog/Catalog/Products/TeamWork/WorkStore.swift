import AppDesignSystem
import Foundation

/// All items, and how far they are loaded. The network is made up: the examples decide what it answers.
@MainActor
@Observable
final class WorkStore {
    enum Loading: Equatable {
        case loading, loaded, failed, offline
    }

    private(set) var items: [WorkItem]
    private(set) var loading: Loading
    private(set) var hasOlder: Bool
    /// What takes back what was just done, for the page where it was done: an item, or the list, which has no id.
    var undos: [WorkItem.ID?: [Undo]] = [:]
    /// Without it people only read.
    let canEdit: Bool
    private var olderFails: Int

    /// - Parameter olderFails: How often the next page fails before it arrives.
    init(
        _ items: [WorkItem] = WorkData.items, loading: Loading = .loaded, hasOlder: Bool = true, olderFails: Int = 0,
        canEdit: Bool = true
    ) {
        self.items = items
        self.loading = loading
        self.hasOlder = hasOlder
        self.olderFails = olderFails
        self.canEdit = canEdit
    }

    // MARK: Network

    func refresh() async {
        if items.isEmpty { loading = .loading }
        do {
            try await WorkNetwork.wait()
        } catch {
            return
        }
        if items.isEmpty { items = WorkData.items }
        loading = .loaded
    }

    func loadOlder() async throws {
        try await WorkNetwork.wait()
        if loading == .offline { throw URLError(.notConnectedToInternet) }
        if olderFails > 0 {
            olderFails -= 1
            throw URLError(.notConnectedToInternet)
        }
        items += WorkData.older
        hasOlder = false
    }

    /// Only the first project has more than fits on one page.
    func hasOlder(in project: Project) -> Bool { hasOlder && project == WorkData.projects[0] }

    // MARK: Changes

    func update(_ id: WorkItem.ID, _ change: (inout WorkItem) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        change(&items[index])
    }

    /// The number of the next item.
    func nextID(in project: Project) -> WorkItem.ID {
        let numbers = items.filter { $0.project == project }.compactMap { Int($0.id.split(separator: "-")[1]) }
        return "\(project.id)-\((numbers.max() ?? 0) + 1)"
    }

    subscript(undosOn page: WorkItem.ID?) -> [Undo] {
        get { undos[page, default: []] }
        set { undos[page] = newValue }
    }

    func item(_ id: WorkItem.ID) -> WorkItem? { items.first { $0.id == id } }

    /// Its parts, the one that was written first before the others.
    func children(of id: WorkItem.ID) -> [WorkItem] {
        items.filter { $0.parent == id }.sorted { $0.id.localizedStandardCompare($1.id) == .orderedAscending }
    }

    func add(_ item: WorkItem) { items.insert(item, at: 0) }
    func remove(_ id: WorkItem.ID) { items.removeAll { $0.id == id } }

    /// Changes one or several items and offers to take it back: 「還原狀態」 for one, 「還原3件」 for several. That
    /// leaves alone what others changed since then.
    /// - Parameter page: The item on whose page this is done, or `nil` on the list.
    func act(
        on field: String, of ids: Set<WorkItem.ID>, page: WorkItem.ID? = nil, _ change: (WorkItem.ID) -> Void
    ) {
        let before = items.filter { ids.contains($0.id) }
        let undosBefore = self[undosOn: page]
        ids.forEach(change)
        let after = items.filter { ids.contains($0.id) }
        // The same value again leaves nothing to take back.
        guard after != before else { return }
        let undo = Undo(ids.count == 1 ? field : "\(ids.count)件") { [weak self] in
            for (before, after) in zip(before, after) {
                self?.update(before.id) { $0.takeBack(from: before, to: after) }
            }
        }
        self[undosOn: page] = undosBefore + [undo]
    }

    /// Only after a confirmation: this cannot be taken back.
    func delete(_ ids: Set<WorkItem.ID>) {
        // What was done just before can be about an item that is gone now.
        undos = [:]
        items.removeAll { ids.contains($0.id) || $0.parent.map(ids.contains) ?? false }
    }
}

private extension WorkItem {
    /// Takes back one action that led from one state to the other, together with what it wrote into the history.
    mutating func takeBack(from before: WorkItem, to after: WorkItem) {
        func restore<Value: Equatable>(_ field: WritableKeyPath<WorkItem, Value>) {
            guard before[keyPath: field] != after[keyPath: field] else { return }
            if self[keyPath: field] == after[keyPath: field] { self[keyPath: field] = before[keyPath: field] }
        }
        restore(\.status)
        restore(\.priority)
        restore(\.assignees)
        restore(\.reviewers)
        restore(\.watchers)
        restore(\.module)
        restore(\.due)
        restore(\.start)
        restore(\.points)
        restore(\.parent)
        restore(\.labels)
        changes.removeAll { after.changes.contains($0) && !before.changes.contains($0) }
    }
}
