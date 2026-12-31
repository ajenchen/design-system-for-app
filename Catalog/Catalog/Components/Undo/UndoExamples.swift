import AppDesignSystem
import SpecRecorder
import SwiftUI

enum UndoExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "list": Favorites()
        case "detail": BorrowedItem()
        case "searching": Searching(keepsBar: true)
        case "searching-ios": Searching(keepsBar: false)
        case "sheet": LoanSheet()
        default: MissingExample(id: id)
        }
    }
}

/// Rows that are swiped away, or taken out on their own page, which then goes back to this one.
private struct Favorites: View {
    @State private var items = SampleData.equipment.filter { $0.id != "projector" }
    @State private var path: [Equipment] = []
    @State private var undos: [Undo] = []

    var body: some View {
        TabView {
            Tab("喜好項目", systemImage: "star") {
                NavigationStack(path: $path) {
                    List {
                        ForEach(items) { item in
                            NavigationLink(value: item) { EquipmentRow(item: item) }
                        }
                        .onDelete { remove($0.map { items[$0].id }) }
                    }
                    .navigationTitle("喜好項目")
                    .undoButton($undos)
                    .background { ShakeListener(hasUndo: !undos.isEmpty) }
                    .navigationDestination(for: Equipment.self) { item in
                        EquipmentPage(item: item) {
                            path = []
                            remove([item.id])
                        }
                    }
                }
            }
            Tab("借用中", systemImage: "shippingbox") {}
            Tab("我的", systemImage: "person") {}
        }
        .onAppear { undos = [Undo("移除") { items = SampleData.equipment }] }
    }

    private func remove(_ ids: [Equipment.ID]) {
        let before = items
        withAnimation { items.removeAll { ids.contains($0.id) } }
        undos.append(Undo("移除") { withAnimation { items = before } })
    }
}

private struct EquipmentPage: View {
    let item: Equipment
    let remove: () -> Void

    var body: some View {
        List {
            LabeledContent("取件地點", value: item.place.name)
            LabeledContent("開放時間", value: item.place.hours)
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("從喜好項目中移除", systemImage: "star.slash", action: remove) }
    }
}

/// A small title with something else beside it.
private struct BorrowedItem: View {
    @State private var undos = [Undo("歸還") {}]
    @State private var path = [SampleData.equipment[2]]

    var body: some View {
        NavigationStack(path: $path) {
            List(SampleData.equipment) { item in
                NavigationLink(value: item) { EquipmentRow(item: item) }
            }
            .navigationTitle("器材")
            .navigationDestination(for: Equipment.self) { item in
                List {
                    LabeledContent("取件地點", value: item.place.name)
                    LabeledContent("狀態", value: "已歸還")
                }
                .navigationTitle(item.name)
                .navigationBarTitleDisplayMode(.inline)
                .navigationSubtitle("\(SampleData.day(4, .long))歸還")
                .undoButton($undos) { ToolbarItem(placement: .topBarTrailing) { ShareLink(item: item.name) } }
            }
        }
    }
}

/// A search that is going on, with something that was just taken out of what it found.
private struct Searching: View {
    /// Without it iOS takes the title bar away during a search. `undoButton` before `.searchable` asks for nothing.
    let keepsBar: Bool

    @State private var items = SampleData.equipment
    @State private var text = ""
    @State private var isSearching = false
    @State private var undos: [Undo] = []

    private var found: [Equipment] {
        items.filter { text.isEmpty || $0.name.localizedStandardContains(text) }
    }

    var body: some View {
        NavigationStack {
            if keepsBar { searchable(list).undoButton($undos).background { ShakeListener(hasUndo: !undos.isEmpty) } } else { searchable(list.undoButton($undos)) }
        }
        .onChange(of: isSearching) {
            if isSearching { remove(["projector"]) }
        }
    }

    private var list: some View {
        List {
            ForEach(found) { EquipmentRow(item: $0) }
                .onDelete { remove($0.map { found[$0].id }) }
        }
        .navigationTitle("喜好項目")
        .navigationSubtitle("剛剛更新")
    }

    private func searchable(_ content: some View) -> some View {
        content.searchable(text: $text, isPresented: $isSearching, prompt: "搜尋喜好項目")
    }

    private func remove(_ ids: [Equipment.ID]) {
        let before = items
        withAnimation { items.removeAll { ids.contains($0.id) } }
        undos.append(Undo("移除") { withAnimation { items = before } })
    }
}

private struct LoanSheet: View {
    @State private var isShown = true
    @State private var items = SampleData.equipment.filter { $0.id != "projector" }
    @State private var undos: [Undo] = []

    var body: some View {
        NavigationStack {
            List(SampleData.equipment) { EquipmentRow(item: $0) }
                .navigationTitle("器材")
        }
        .sheet(isPresented: $isShown) {
            NavigationStack {
                List {
                    ForEach(items) { EquipmentRow(item: $0) }
                        .onDelete { offsets in
                            let before = items
                            items.remove(atOffsets: offsets)
                            undos.append(Undo("移除") { items = before })
                        }
                }
                .navigationTitle("借用清單")
                .navigationBarTitleDisplayMode(.inline)
                .sheetCancelButton(hasChanges: items.count < SampleData.equipment.count)
                .undoButton($undos) {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("借用", systemImage: "checkmark", role: .confirm) {}
                    }
                }
                .background { ShakeListener(hasUndo: !undos.isEmpty) }
            }
            .specSurface()
            .onAppear { undos = [Undo("移除") { items = SampleData.equipment }] }
        }
    }
}
