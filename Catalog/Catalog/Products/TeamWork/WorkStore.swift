import AppDesignSystem
import SwiftUI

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
    var undos: [WorkItem.ID?: Undos] = [:]
    /// What was just taken back or done again in the list, to scroll there.
    var shownAgain: WorkItem.ID?
    /// Without it people only read.
    let canEdit: Bool
    private var olderFails: Int
    /// The item that the app itself opened beside the list, until somebody does something with it.
    var unasked: WorkItem.ID?
    private let opened = ContinuousClock.now
    @ObservationIgnored private var moment: Date?
    /// What people chose. Its content can still be in iCloud.
    @ObservationIgnored private var picked: [WorkItem.Photo.ID: PickedFile] = [:]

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

    // MARK: Time

    /// The only now there is, for the app and for the components. The examples begin on `SampleData.today`, and from there
    /// the time goes on, so what was done last is the newest. In a recording a second takes a quarter of an hour: what is
    /// newer stays newer, and every picture shows the same time, however long the Mac needs for it.
    var now: Date {
        let passed = (ContinuousClock.now - opened) / .seconds(WorkNetwork.isRecording ? 1000 : 1)
        return moment ?? SampleData.today.addingTimeInterval(passed)
    }

    /// Without the time of the day, so that nobody draws 「今天」 again before it is another day.
    var today: Date { Calendar.current.startOfDay(for: now) }

    /// Everything in it happens in one moment. Items that change together keep their order.
    func atOnce(_ change: () -> Void) {
        let before = moment
        moment = now
        change()
        moment = before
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
        guard hasOlder else { return }
        items += WorkData.older
        hasOlder = false
    }

    /// Only the first project has more than fits on one page.
    func hasOlder(in project: Project) -> Bool { hasOlder && project == WorkData.projects[0] }

    /// A photo that somebody chose. It is there at once, and `file(of:)` reads its content. Its name tells it from the
    /// others, for VoiceOver and in the history.
    func photo(_ file: PickedFile) -> WorkItem.Photo {
        let id = file.id.uuidString
        picked[id] = file
        return .init(id: id, name: picked.count == 1 ? "新的照片" : "新的照片\(picked.count)", state: .uploading)
    }

    /// `nil` when it cannot be read, for example without a network. Then people can try again.
    func file(of photo: WorkItem.Photo) async -> URL? {
        if let url = photo.url { return url }
        return try? await picked[photo.id]?.file()
    }

    // MARK: Changes

    func update(_ id: WorkItem.ID, _ change: (inout WorkItem) -> Void) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        change(&items[index])
    }

    /// An item is read when somebody opens it, not when the app does.
    func read(_ id: WorkItem.ID) { update(id) { $0.isUnread = false } }

    /// The number of the next item.
    func nextID(in project: Project) -> WorkItem.ID {
        let numbers = items.filter { $0.project == project }.compactMap { Int($0.id.split(separator: "-")[1]) }
        return "\(project.id)-\((numbers.max() ?? 0) + 1)"
    }

    subscript(undosOn page: WorkItem.ID?) -> Undos {
        get { undos[page, default: Undos()] }
        set { undos[page] = newValue }
    }

    func item(_ id: WorkItem.ID) -> WorkItem? { items.first { $0.id == id } }

    /// Its parts, the one that was written first before the others.
    func children(of id: WorkItem.ID) -> [WorkItem] {
        items.filter { $0.parent == id }.sorted { $0.id.localizedStandardCompare($1.id) == .orderedAscending }
    }

    /// It begins now, and not when somebody opened the form.
    func add(_ item: WorkItem) {
        let now = now
        var item = item
        (item.reported, item.updated) = (now, now)
        item.changes = [.start(of: item.id, by: WorkData.me, at: now)]
        items.insert(item, at: 0)
    }

    func remove(_ id: WorkItem.ID) { items.removeAll { $0.id == id } }

    /// Changes one or several items and offers to take it back: 「還原狀態」 for one, 「還原3件」 for several. That
    /// leaves alone what others changed since then. Doing it again calls `change` again, also after its sheet has closed.
    /// - Parameter page: The item on whose page this is done, or `nil` on the list.
    func act(
        on field: String, of ids: Set<WorkItem.ID>, page: WorkItem.ID? = nil,
        _ change: @escaping (WorkItem.ID) -> Void
    ) {
        let undos = self[undosOn: page]
        self[undosOn: page] = undos
        // What was done last with these items: the action itself, or taking it back.
        var last: (before: [WorkItem], after: [WorkItem]) = ([], [])
        undos.run(ids.count == 1 ? field : "\(ids.count)件", isPossible: { [self] in
            zip(last.before, last.after).contains { item($0.id)?.takenBack(from: $0, to: $1) != nil }
        }, showing: { [self] in
            if page == nil { shownAgain = ids.first }
        }) { [self] in
            let before = items.filter { ids.contains($0.id) }
            atOnce { ids.forEach(change) }
            let after = items.filter { ids.contains($0.id) }
            guard after != before else { return nil }
            last = (before, after)
            return {
                for (before, after) in zip(before, after) {
                    self.update(before.id) { $0 = $0.takenBack(from: before, to: after) ?? $0 }
                }
                last = (after, before)
            }
        }
    }

    /// Only after a confirmation: this cannot be taken back. Sub-items go with their item. What is below a large one is
    /// work of its own, and stays without it.
    func delete(_ ids: Set<WorkItem.ID>) {
        let below = items.filter { $0.parent.map(ids.contains) ?? false }
        atOnce {
            for item in below where item.kind != .sub { edit(item.id, .parent, to: nil) }
        }
        let lost = ids.union(below.filter { $0.kind == .sub }.map(\.id))
        items.removeAll { lost.contains($0.id) }
    }
}

private extension WorkItem {
    /// The item without one action that led from one state to the other, and without what that wrote into the history.
    /// `nil` where nothing of it is left to take back, because all of it was changed again since then.
    func takenBack(from before: WorkItem, to after: WorkItem) -> WorkItem? {
        var item = self
        func restore<Value: Equatable>(_ field: WritableKeyPath<WorkItem, Value>) {
            guard before[keyPath: field] != after[keyPath: field] else { return }
            if item[keyPath: field] == after[keyPath: field] { item[keyPath: field] = before[keyPath: field] }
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
        // A photo that was removed comes back to its place, whatever has become of the others, as long as there is room.
        let (old, new) = (before.pictures.map(\.id), after.pictures.map(\.id))
        item.pictures.removeAll { new.contains($0.id) && !old.contains($0.id) }
        for (place, photo) in before.pictures.enumerated()
        where !new.contains(photo.id) && item.pictures.count < WorkPhotos.limit {
            item.pictures.insert(photo, at: min(place, item.pictures.count))
        }
        guard item != self else { return nil }
        // With it the item goes back to its place among those that changed last.
        restore(\.updated)
        item.changes.removeAll { after.changes.contains($0) && !before.changes.contains($0) }
        return item
    }
}

extension View {
    /// The items for everything below, and their now: the components say 「今天」 for the same day as the app.
    func workStore(_ store: WorkStore) -> some View { environment(store).environment(\.today, store.today) }
}
