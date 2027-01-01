import AppDesignSystem
import SpecRecorder
import SwiftUI
import UIKit

enum UndoExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "list": Favorites()
        case "own": Own { Favorites() }
        case "plain": Plain().ignoresSafeArea()
        case "detail": BorrowedItem()
        case "searching": Searching(keepsBar: true)
        case "searching-ios": Searching(keepsBar: false)
        case "sheet": LoanSheet()
        case "behind-sheet": BehindSheet()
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
    @State private var isReturned = true
    @State private var undos: [Undo] = []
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
        .onAppear { undos = [Undo("歸還") { isReturned = false }] }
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
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return items.filter { words.isEmpty || $0.name.localizedStandardContains(words) }
    }

    var body: some View {
        NavigationStack {
            if keepsBar { searchable(list).undoButton($undos) } else { searchable(list.undoButton($undos)) }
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
    private static let all = SampleData.equipment.filter { $0.status == .available }
    @State private var isShown = true
    @State private var items = all.filter { $0.id != "microphone" }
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
                .sheetCancelButton(hasChanges: items.count < Self.all.count)
                .undoButton($undos) {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("借用", systemImage: "checkmark", role: .confirm) {}
                    }
                }
            }
            .specSurface()
            .onAppear { undos = [Undo("移除") { items = Self.all }] }
        }
    }
}

/// Something was taken out, and then a sheet covers the list.
private struct BehindSheet: View {
    @State private var items = SampleData.equipment.filter { $0.id != "projector" }
    @State private var undos: [Undo] = []
    @State private var showsRules = false

    var body: some View {
        NavigationStack {
            List {
                Section { Button("查看借用規則") { showsRules = true } }
                ForEach(items) { EquipmentRow(item: $0) }
            }
            .navigationTitle("喜好項目")
            .undoButton($undos)
        }
        .sheet(isPresented: $showsRules) {
            NavigationStack {
                List { Text("一次最多借7天，逾期每天扣\(SampleData.price(50))。") }
                    .navigationTitle("借用規則")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button(role: .close) { showsRules = false } }
                    }
            }
        }
        .onAppear { undos = [Undo("移除") { items = SampleData.equipment }] }
    }
}

/// Only for a trial: the same page with an undo manager of its own.
private struct Own<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        Trace.usesOwn = true
        self.content = content()
    }

    var body: some View { content }
}

/// Only for a trial: iOS alone, as Apple writes it down for a page that can be shaken. Nothing of ours is in it.
private struct Plain: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Page { Page() }
    func updateUIViewController(_ page: Page, context: Context) {}

    final class Page: UIViewController {
        private let label = UILabel()

        override var canBecomeFirstResponder: Bool { true }

        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = .systemBackground
            label.text = "還原移除"
            label.frame = CGRect(x: 40, y: 200, width: 300, height: 40)
            view.addSubview(label)
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            becomeFirstResponder()
            undoManager?.registerUndo(withTarget: self) { page in
                Trace.note("plain: taken back by iOS")
                page.label.text = "投影機"
            }
            undoManager?.setActionName("移除")
            Trace.note("plain: first \(isFirstResponder), \(Trace.name(undoManager))")
            Task {
                for _ in 0..<20 {
                    try? await Task.sleep(for: .seconds(0.7))
                    Trace.note("plain: first \(isFirstResponder), \(Trace.name(undoManager)), windows: \(Trace.windows())")
                }
            }
        }
    }
}
