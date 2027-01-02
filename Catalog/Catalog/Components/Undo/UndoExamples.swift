import AppDesignSystem
import SpecRecorder
import SwiftUI

enum UndoExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "list": Favorites()
        case "redo": Favorites()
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
    @State private var items = SampleData.equipment
    @State private var path: [Equipment] = []
    @State private var undos = Undos()

    var body: some View {
        TabView {
            Tab("喜好項目", systemImage: "star") {
                NavigationStack(path: $path) {
                    // Read here, or iOS 27.3 misses what changes as the tabs appear: Undo.spec.md.
                    let items = items
                    ScrollViewReader { list in
                        List {
                            ForEach(items) { item in
                                NavigationLink(value: item) { EquipmentRow(item: item) }
                                    .contextMenu { RemoveButton { remove([item.id], from: list) } }
                            }
                            .onDelete { remove($0.map { items[$0].id }, from: list) }
                        }
                        .navigationTitle("喜好項目")
                        .undoButton($undos)
                        .navigationDestination(for: Equipment.self) { item in
                            EquipmentPage(item: item) {
                                path = []
                                remove([item.id], from: list)
                            }
                        }
                    }
                }
            }
            Tab("借用中", systemImage: "shippingbox") {}
            Tab("我的", systemImage: "person.crop.circle") {}
        }
        .onAppear { remove(["projector"]) }
    }

    /// Once it is back, the list goes where it stands.
    private func remove(_ ids: [Equipment.ID], from list: ScrollViewProxy? = nil) {
        undos.run("移除") { $items.remove(ids)?.showing { list?.scrollTo(ids[0]) } }
    }
}

private struct EquipmentPage: View {
    let item: Equipment
    var list = "喜好項目"
    var symbol = "star.slash"
    let remove: () -> Void

    var body: some View {
        List {
            LabeledContent("取件地點", value: item.place.name)
            LabeledContent("開放時間", value: item.place.hours)
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("從\(list)中移除", systemImage: symbol, action: remove) }
    }
}

/// A long press does what a swipe does, and so does the page of the thing: Menu.spec.md.
private struct RemoveButton: View {
    let action: () -> Void

    var body: some View { Button("移除", systemImage: "minus.circle", role: .destructive, action: action) }
}

/// A small title with something else beside it.
private struct BorrowedItem: View {
    /// From the start, because iOS 27.3 misses what changes as the page appears and is read only there: Undo.spec.md.
    @State private var isReturned = true
    @State private var undos = Undos()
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
                    LabeledContent("狀態", value: isReturned ? "已歸還" : LoanStatus.onLoan.rawValue)
                }
                .navigationTitle(item.name)
                .navigationBarTitleDisplayMode(.inline)
                .navigationSubtitle(isReturned ? "\(SampleData.day(0, .long))歸還" : "\(SampleData.day(4, .long))到期")
                .undoButton($undos) { ToolbarItem(placement: .topBarTrailing) { ShareLink(item: item.name) } }
            }
        }
        .onAppear {
            undos.run("歸還") {
                isReturned = true
                return { isReturned = false }
            }
        }
    }
}

private extension Undos {
    func remove(_ ids: [Equipment.ID], from items: Binding<[Equipment]>) { run("移除") { items.remove(ids) } }
}

/// A search that is going on, with something that was just taken out of what it found.
private struct Searching: View {
    /// Without it iOS takes the title bar away during a search. `undoButton` before `.searchable` asks for nothing.
    let keepsBar: Bool

    @State private var items = SampleData.equipment
    @State private var text = ""
    @State private var isSearching = false
    @State private var path: [Equipment] = []
    @State private var undos = Undos()

    private var found: [Equipment] {
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return items.filter { words.isEmpty || $0.name.localizedStandardContains(words) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            if keepsBar { searchable(list).undoButton($undos) } else { searchable(list.undoButton($undos)) }
        }
        .onChange(of: isSearching) {
            if isSearching { undos.remove(["projector"], from: $items) }
        }
    }

    private var list: some View {
        List {
            ForEach(found) { item in
                NavigationLink(value: item) { EquipmentRow(item: item) }
                    .contextMenu { RemoveButton { undos.remove([item.id], from: $items) } }
            }
            .onDelete { undos.remove($0.map { found[$0].id }, from: $items) }
        }
        .navigationTitle("喜好項目")
        .navigationSubtitle("剛剛更新")
        .navigationDestination(for: Equipment.self) { item in
            EquipmentPage(item: item) {
                path = []
                undos.remove([item.id], from: $items)
            }
        }
    }

    private func searchable(_ content: some View) -> some View {
        content.searchable(text: $text, isPresented: $isSearching, prompt: "搜尋喜好項目")
    }
}

/// Something was just taken out in a sheet. Once it is back, nothing has changed, and the sheet closes without a question.
private struct LoanSheet: View {
    private static let start = SampleData.equipment.filter { $0.status == .available }
    @State private var isShown = true
    @State private var items = start
    @State private var path: [Equipment] = []
    @State private var undos = Undos()

    var body: some View {
        NavigationStack {
            List(SampleData.equipment) { EquipmentRow(item: $0) }
                .navigationTitle("器材")
        }
        .sheet(isPresented: $isShown) {
            NavigationStack(path: $path) {
                List {
                    ForEach(items) { item in
                        NavigationLink(value: item) { EquipmentRow(item: item) }
                            .contextMenu { RemoveButton { undos.remove([item.id], from: $items) } }
                    }
                    .onDelete { undos.remove($0.map { items[$0].id }, from: $items) }
                }
                .navigationTitle("借用清單")
                .navigationBarTitleDisplayMode(.inline)
                .sheetCancelButton(hasChanges: items != Self.start)
                .undoButton($undos) {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("借用", systemImage: "checkmark", role: .confirm) {}
                    }
                }
                .navigationDestination(for: Equipment.self) { item in
                    EquipmentPage(item: item, list: "借用清單", symbol: "minus.circle") {
                        path = []
                        undos.remove([item.id], from: $items)
                    }
                }
            }
            .specSurface()
            .onAppear { undos.remove(["microphone"], from: $items) }
        }
    }
}
