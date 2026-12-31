import AppDesignSystem
import SwiftUI

/// The parcels beside one parcel on a wide screen, one after the other on a phone.
struct ParcelsView: View {
    @State private var store = ParcelStore()
    @State private var role = Role.desk
    @State private var opened: Parcel.ID?
    @State private var marked = Set<Parcel.ID>()
    @State private var editMode = EditMode.inactive
    @State private var query = ""
    @State private var filter: String?
    @State private var showsRegister = false
    @State private var reminders = 0
    @Environment(\.horizontalSizeClass) private var width

    private var found: [Parcel] {
        store.visible(to: role).filter { parcel in
            (filter == nil || parcel.state.id == filter)
                && (query.isEmpty || [parcel.resident, parcel.flat, parcel.carrier, parcel.shelf, parcel.trackingNo]
                    .contains { $0.localizedStandardContains(query) })
        }
    }

    private var state: ContentState {
        if !found.isEmpty { return .ready }
        return query.isEmpty ? .empty("沒有符合條件的包裹", systemImage: "shippingbox") : .noSearchResults(query)
    }

    var body: some View {
        NavigationSplitView {
            list
                .contentState(state) {
                    if filter != nil { Button("移除過濾條件") { filter = nil } }
                }
                .searchable(text: $query, prompt: "搜尋住戶、戶號、單號")
                .navigationTitle(editMode.isEditing && !marked.isEmpty ? "已選取\(marked.count)件" : "包裹")
                .toolbar { actions }
                .environment(\.editMode, $editMode)
                .sensoryFeedback(.success, trigger: reminders)
        } detail: {
            if let parcel = store.visible(to: role).first(where: { $0.id == opened }) {
                ParcelDetail(store: store, parcel: parcel, role: role).id(parcel.id)
            } else {
                NoSelection("未選取包裹")
            }
        }
        .onChange(of: width, initial: true) { openFirst() }
        .onChange(of: role) {
            opened = nil
            marked = []
            editMode = .inactive
            openFirst()
        }
        .onChange(of: editMode) { if !editMode.isEditing { marked = [] } }
        .onChange(of: filter) { marked = [] }
        .sheet(isPresented: $showsRegister) {
            RegisterSheet(store: store).specSurface()
        }
    }

    private var list: some View {
        List(selection: rows) {
            Section {
                ForEach(found) { parcel in
                    NavigationLink(value: parcel.id) { ParcelRow(parcel: parcel) }
                        .selectionDisabled(editMode.isEditing && !parcel.canRemind)
                }
            } footer: {
                if !found.isEmpty { Text(editMode.isEditing ? Shared.data.words.remindOnce : summary) }
            }
        }
    }

    /// The open parcel, or while the list is edited the chosen ones. One list for both: another one in its place closes the parcel.
    private var rows: Binding<Set<Parcel.ID>> {
        Binding {
            editMode.isEditing ? marked : Set([opened].compactMap(\.self))
        } set: { ids in
            if editMode.isEditing { marked = ids } else if !ids.isEmpty || width == .compact { opened = ids.first }
        }
    }

    private var summary: String {
        let rules = Shared.data.rules
        if role == .resident {
            let waiting = store.visible(to: role).filter { $0.status == "waiting" }.count
            return String(localized: "有\(waiting)件包裹待領取。請於\(rules.open)–\(rules.close)到櫃台領取。")
        }
        return String(localized: "櫃台服務時間\(rules.open)–\(rules.close)。到件超過\(rules.overdueDays)天未領取列為逾期。")
    }

    @ToolbarContentBuilder private var actions: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu("過濾條件", systemImage: "line.3.horizontal.decrease") {
                Picker("狀態", selection: $filter) {
                    Text("全部狀態").tag(String?.none)
                    ForEach(Shared.data.states) { Text($0.label).tag(Optional($0.id)) }
                }
            }
        }
        if editMode.isEditing {
            ToolbarItem(placement: .topBarTrailing) {
                Button("完成", systemImage: "checkmark", role: .confirm) { withAnimation { editMode = .inactive } }
            }
        } else {
            MoreMenu {
                if role != .resident {
                    Button("選取", systemImage: "checkmark.circle") { withAnimation { editMode = .active } }
                }
                Section("使用身分") {
                    Picker("使用身分", selection: $role) {
                        ForEach(Role.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
            }
        }
        if role != .resident {
            // https://developer.apple.com/documentation/swiftui/defaulttoolbaritem: with a button at the bottom iOS puts the
            // search above the list, where nobody sees it when the app opens. On iPad that is its place.
            if UIDevice.current.userInterfaceIdiom == .phone {
                DefaultToolbarItem(kind: .search, placement: .bottomBar)
            }
            ToolbarSpacer(.flexible, placement: .bottomBar)
            if editMode.isEditing {
                ToolbarItem(placement: .bottomBar) {
                    Button("提醒住戶", systemImage: "bell") {
                        store.remind(marked)
                        reminders += 1
                        editMode = .inactive
                    }
                    .disabled(marked.isEmpty)
                }
            } else {
                ToolbarItem(placement: .bottomBar) {
                    Button("登記到件", systemImage: "plus") { showsRegister = true }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    /// Beside the list the first one is open, as in Contacts.
    private func openFirst() {
        if width == .regular, opened == nil { opened = found.first?.id }
    }
}

private struct ParcelRow: View {
    let parcel: Parcel

    var body: some View {
        ItemRow(
            parcel.name, subtitle: "\(parcel.carrier) · 貨架\(parcel.shelf)",
            value: parcel.arrived.dayText(.numeric), tag: parcel.tag
        )
    }
}
