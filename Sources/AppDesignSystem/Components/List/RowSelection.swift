import SwiftUI

/// What a list beside a page remembers: the open row, the chosen rows, and the columns on the screen. All of it stays when
/// somebody folds an iPhone Duo, opens it, or makes the window narrow. Rules: List.spec.md.
///
///     @State private var rows = RowSelection<Item.ID>()
///
///     NavigationSplitView(columnVisibility: $rows.visibility, preferredCompactColumn: $rows.column) {
///         groups
///     } content: {
///         List(items, selection: $rows.several()) { … }
///             .toolbar { EditListButton() }
///             .environment(\.editMode, $rows.editMode)
///     } detail: {
///         if let item = items.first(where: { $0.id == rows.open }) { ItemPage(item).id(rows.open) } else { NoSelection("…") }
///     }
///     .keepsRows($rows, of: items.map(\.id), in: group)
///
/// Two columns in which nobody chooses several rows: `List(items, selection: $rows.one())` and
/// `.keepsRows($rows, of: items.map(\.id))`.
public struct RowSelection<ID: Hashable> {
    public var open: ID? { didSet { if open != nil { waits = false } } }
    /// The rows that are chosen in edit mode.
    public var chosen: Set<ID> = []
    public var editMode = EditMode.inactive
    /// The list and the page. A button in the corner brings the groups, as in Contacts.
    public var visibility = NavigationSplitViewVisibility.doubleColumn
    /// The column of three that a small display shows. People start with the list.
    public var column: NavigationSplitViewColumn {
        didSet { if isChoosing, !isWide, column == .content, oldValue == .detail { returns = true } }
    }

    private var isWide = false
    /// There was room for a page beside the list when the list was still empty.
    private var waits = false
    /// Somebody who is choosing goes back from the page to the list. iOS then empties what is chosen, as it takes the mark off
    /// the row that was open.
    private var returns = false
    /// How often iOS has emptied the selection by itself. Each time the list has to mark the open row again.
    fileprivate var emptied = 0

    public init(open: ID? = nil) {
        self.open = open
        column = open == nil ? .content : .detail
    }

    public var isChoosing: Bool { editMode.isEditing }

    /// The open row, and in edit mode the chosen ones.
    var selected: Set<ID> {
        get { isChoosing ? chosen : Set([open].compactMap(\.self)) }
        set {
            if isChoosing, newValue.isEmpty, returns {
                emptied += 1
            } else if isChoosing {
                chosen = newValue
            } else if newValue.count > 1 {
                // With a keyboard or a trackpad people choose several rows without edit mode.
                (chosen, editMode) = (newValue, .active)
            } else if newValue.isEmpty, isWide {
                // iOS does that when choosing is over. Nobody has closed the page beside the list.
                emptied += 1
            } else {
                open = newValue.first
            }
            returns = false
        }
    }

    /// Beside the list its first row is open, as in Contacts. Where the pages come one after the other, people start with
    /// the list.
    mutating func has(room: Bool, for ids: [ID]) {
        isWide = room
        waits = room && open == nil
        if room {
            fill(with: ids)
            column = open == nil ? .content : .detail
        } else {
            // iOS 27.3 hides the list of an iPhone Duo that is held upright, and leaves it so when the phone is folded meanwhile.
            visibility = .doubleColumn
        }
    }

    /// Nobody can change what they no longer see: a row can go because of a search, the page beside it or the undo button.
    mutating func fill(with ids: [ID]) {
        chosen.formIntersection(ids)
        if waits, let first = ids.first { open = first }
    }

    /// In another group nothing is open and nothing is chosen, only what is in that one too stays open.
    mutating func change(to ids: [ID]) {
        visibility = .doubleColumn
        editMode = .inactive
        waits = false
        if let open, !ids.contains(open) { self.open = nil }
    }

    /// Whoever folds an iPhone Duo stays on the page that is open, also while they choose rows: iOS stays there, whatever it is
    /// told. The list with the chosen rows is behind it.
    mutating func follow() {
        if open != nil { column = .detail } else if column == .detail { column = .content }
    }

    mutating func stopChoosing() {
        chosen = []
        // Where the list is alone, its page is no longer on the screen.
        if !isWide { open = nil }
    }
}

public extension Binding {
    /// For a list of which one row can be open. `onTap` also runs for the row that is open already, and not for one that opens
    /// by itself.
    @MainActor
    func one<ID>(onTap: @escaping @MainActor (ID) -> Void = { _ in }) -> Binding<ID?> where Value == RowSelection<ID> {
        Binding<ID?> { wrappedValue.open } set: { id in
            wrappedValue.open = id
            if let id { onTap(id) }
        }
    }

    /// For a list of which one row can be open, and in edit mode several chosen.
    @MainActor
    func several<ID>(onTap: @escaping @MainActor (ID) -> Void = { _ in }) -> Binding<Set<ID>> where Value == RowSelection<ID> {
        // With this the list marks the open row again when iOS has emptied the selection.
        _ = wrappedValue.emptied
        return Binding<Set<ID>> { wrappedValue.selected } set: { ids in
            wrappedValue.selected = ids
            if !wrappedValue.isChoosing, let id = ids.first { onTap(id) }
        }
    }
}

public extension View {
    /// Keeps what is open and what is chosen in the list of a `NavigationSplitView`: `RowSelection`. `ids` are the rows that the
    /// list shows, and `group` is what the first of three columns has chosen.
    func keepsRows<ID: Hashable>(_ rows: Binding<RowSelection<ID>>, of ids: [ID], in group: some Hashable = 0) -> some View {
        modifier(KeepsRows(rows: rows, ids: ids, group: group))
    }
}

private struct KeepsRows<ID: Hashable, Group: Hashable>: ViewModifier {
    private struct Shown: Equatable {
        let ids: [ID]
        let group: Group
    }

    @Binding var rows: RowSelection<ID>
    let ids: [ID]
    let group: Group
    @Environment(\.horizontalSizeClass) private var width

    func body(content: Content) -> some View {
        content
            .onChange(of: width, initial: true) { before, width in
                rows.has(room: width == .regular, for: ids)
                guard before == .regular, width != .regular, rows.open == nil else { return }
                switch ProcessInfo.processInfo.environment["GONE"] {
                case "next":
                    rows.column = .detail
                    Task { rows.column = .content }
                case "late":
                    rows.column = .detail
                    Task {
                        try? await Task.sleep(for: .milliseconds(700))
                        rows.column = .content
                    }
                case "groups":
                    rows.column = .sidebar
                    Task { rows.column = .content }
                default: break
                }
            }
            .onChange(of: rows.open) { rows.follow() }
            // Another group has other rows as well. What is open has to go first, or its first row opens.
            .onChange(of: Shown(ids: ids, group: group)) { before, now in
                if before.group != now.group { rows.change(to: ids) }
                rows.fill(with: ids)
            }
            .onChange(of: rows.isChoosing) { if !rows.isChoosing { rows.stopChoosing() } }
    }
}
