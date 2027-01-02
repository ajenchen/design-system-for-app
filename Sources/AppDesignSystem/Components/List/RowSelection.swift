import SwiftUI

/// What a list beside a page remembers: the open row, the chosen rows, and the columns on the screen. All of it stays when
/// somebody folds an iPhone Duo, opens it, or makes the window narrow. Rules: List.spec.md.
///
///     @State private var rows = RowSelection<Item.ID>()
///
///     NavigationSplitView(columnVisibility: $rows.visibility, preferredCompactColumn: $rows.column) {
///         groups
///     } content: {
///         List(items, selection: $rows.openOrChosenRows()) { … }
///             .toolbar { EditListButton() }
///             .environment(\.editMode, $rows.editMode)
///     } detail: {
///         // `all`: a search changes only the list.
///         if let item = all.first(where: { $0.id == rows.open }) { ItemPage(item).id(rows.open) } else { NoSelection("…") }
///     }
///     .keepsRows($rows, of: items.map(\.id), in: group)
///
/// Two columns in which nobody chooses several rows: `List(items, selection: $rows.openRow())` and
/// `.keepsRows($rows, of: items.map(\.id))`.
public struct RowSelection<ID: Hashable> {
    public var open: ID? {
        didSet {
            if open != oldValue { isGone = false }
            if open != nil { waits = false }
        }
    }
    /// The rows that are chosen in edit mode.
    public var chosen: Set<ID> = []
    public var editMode = EditMode.inactive
    /// The list and the page. A button in the corner brings the groups, as in Contacts.
    public var visibility = NavigationSplitViewVisibility.doubleColumn
    /// The column that a small display shows. People start with the list. iOS knows that by itself for two columns, unless a
    /// page is open from the start.
    public var column: NavigationSplitViewColumn

    private var isWide = false
    /// There was room for a page beside the list when the list was still empty.
    private var waits = false
    /// The next time that what is chosen is empty, iOS has emptied it, and nobody else. Somebody has folded the phone while they
    /// choose, and the page lies on the list: as they go back, iOS takes the mark off the row that was open.
    private var keepsChosen = false
    /// The same after several rows were chosen at once, for with that choosing begins. Of these rows one tap takes back only one.
    private var hasJustBegun = false
    /// The open row was in the list, and no longer is. What a link opens can still be on its way there.
    private var isGone = false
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
            RowLog.say("set \(newValue.count), was \(chosen.count), keeps \(keepsChosen), choosing \(isChoosing), open \(open != nil)")
            let isEmptiedByIOS = newValue.isEmpty && (keepsChosen || (hasJustBegun && chosen.count > 1))
            (keepsChosen, hasJustBegun) = (false, false)
            if isChoosing, isEmptiedByIOS {
                emptied += 1
            } else if isChoosing {
                chosen = newValue
            } else if newValue.count > 1 {
                // With a keyboard or a trackpad people choose several rows without edit mode.
                (chosen, editMode, hasJustBegun) = (newValue, .active, true)
            } else if newValue.isEmpty, isWide {
                // iOS does that when choosing is over. Nobody has closed the page beside the list.
                emptied += 1
            } else {
                open = newValue.first
            }
        }
    }

    /// Beside the list its first row is open, as in Contacts. Where the pages come one after the other, people start with
    /// the list.
    mutating func has(room: Bool, for ids: [ID]) {
        RowLog.say("room \(room), choosing \(isChoosing), open \(open != nil), chosen \(chosen.count)")
        isWide = room
        waits = room && open == nil
        // An empty page can have been left before this.
        keepsChosen = !room && (keepsChosen || isChoosing && open != nil)
        if room {
            show(ids)
            column = open == nil ? .content : .detail
        } else {
            // iOS 27.3 hides the list of an iPhone Duo that is held upright, and leaves it so when the phone is folded meanwhile.
            visibility = .doubleColumn
        }
    }

    /// Nobody can change what they no longer see: a row can go because of a search, the page beside it or the undo button. In
    /// another group nothing is open and nothing is chosen, only what is in that one too stays open.
    mutating func show(_ ids: [ID], ofAnotherGroup: Bool = false) {
        if ofAnotherGroup {
            (visibility, editMode, waits) = (.doubleColumn, .inactive, false)
            if let open, !ids.contains(open) { self.open = nil }
        }
        chosen.formIntersection(ids)
        if waits, let first = ids.first { open = first }
    }

    /// Whoever folds an iPhone Duo stays on the page that is open, also while they choose rows; the list with the chosen ones is
    /// behind it. iOS stays on a page that somebody has tapped, whatever `column` says. One that opened by itself stays because
    /// `column` is `.detail`.
    mutating func follow() {
        if open != nil { column = .detail } else if column == .detail { column = .content }
    }

    /// A search hides the open row as well, but then its page is still there.
    mutating func compare(_ before: [ID], with now: [ID]) {
        if let open, before.contains(open) != now.contains(open) { isGone = before.contains(open) }
    }

    var hasNothingOpen: Bool { open == nil || isGone }

    /// The page that lies on the list is empty. Says whether it has to go back by itself: with nothing open iOS does that, but
    /// not while somebody chooses, also when nothing is chosen yet.
    mutating func leaveEmptyPage() -> Bool {
        // As somebody taps a row, iOS first shows the page as it was before, which is empty.
        guard hasNothingOpen else { return false }
        RowLog.say("leaves the empty page, choosing \(isChoosing), chosen \(chosen.count)")
        (keepsChosen, open) = (isChoosing, nil)
        return isChoosing
    }

    /// The list is back, so from now on only people take a row back.
    mutating func hasLeftEmptyPage() { keepsChosen = false }

    mutating func stopChoosing() {
        chosen = []
        // Where the list is alone, its page is no longer on the screen.
        if !isWide { open = nil }
    }
}

public extension Binding {
    /// For a list of which one row can be open. `onTap` also runs for the row that is open already, and not for one that opens
    /// by itself. For one tap it can run twice.
    @MainActor
    func openRow<ID>(onTap: @escaping @MainActor (ID) -> Void = { _ in }) -> Binding<ID?> where Value == RowSelection<ID> {
        Binding<ID?> { wrappedValue.open } set: { id in
            wrappedValue.open = id
            if let id { onTap(id) }
        }
    }

    /// For a list of which one row can be open, and in edit mode several chosen.
    @MainActor
    func openOrChosenRows<ID>(onTap: @escaping @MainActor (ID) -> Void = { _ in }) -> Binding<Set<ID>> where Value == RowSelection<ID> {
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

/// For `NoSelection`.
struct EmptyPage {
    let hasNothingOpen: Bool
    /// `leaveEmptyPage`, as it is at that moment.
    let leave: @MainActor () -> Bool
    let hasLeft: @MainActor () -> Void
}

extension EnvironmentValues {
    @Entry var emptyPage: EmptyPage? = nil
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
            .environment(\.emptyPage, EmptyPage(hasNothingOpen: rows.hasNothingOpen) { rows.leaveEmptyPage() } hasLeft: { rows.hasLeftEmptyPage() })
            .onChange(of: width, initial: true) { rows.has(room: width == .regular, for: ids) }
            .onChange(of: rows.open) { rows.follow() }
            .onChange(of: rows.column) { RowLog.say("column \(rows.column)") }
            .onChange(of: rows.chosen) { RowLog.say("chosen is \(rows.chosen.count)") }
            .onChange(of: Shown(ids: ids, group: group)) { before, now in
                rows.compare(before.ids, with: now.ids)
                rows.show(now.ids, ofAnotherGroup: before.group != now.group)
            }
            .onChange(of: rows.isChoosing) { if !rows.isChoosing { rows.stopChoosing() } }
    }
}

/// Trial: what happens in which order, in a file that the test reads.
enum RowLog {
    static func say(_ text: String) {
        let line = Data(String(format: "%.2f app: %@\n", Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 1000), text).utf8)
        let url = URL(filePath: "/tmp/rows-log.txt")
        if let file = try? FileHandle(forWritingTo: url) {
            _ = try? file.seekToEnd()
            try? file.write(contentsOf: line)
            try? file.close()
        } else {
            try? line.write(to: url)
        }
    }
}
