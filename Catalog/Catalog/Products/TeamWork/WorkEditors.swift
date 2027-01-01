import AppDesignSystem
import SwiftUI

/// The page where people change one fact of an item.
struct WorkFactPage: View {
    let fact: WorkFact
    @Binding var item: WorkItem

    @Environment(WorkStore.self) private var store

    var body: some View {
        page
            .navigationTitle(fact.rawValue)
    }

    @ViewBuilder private var page: some View {
        switch fact {
        case .kind: WorkKindPage(item: $item, isNew: store.item(item.id) == nil)
        case .version: WorkVersionPage(version: $item.version)
        case .assignees: WorkPeopleList(title: fact.rawValue, people: $item.assignees)
        case .reviewers: WorkPeopleList(title: fact.rawValue, people: $item.reviewers)
        case .watchers: WorkPeopleList(title: fact.rawValue, people: $item.watchers)
        case .reporter: WorkReporterList(reporter: $item.reporter)
        case .parent: WorkParentList(item: $item)
        case .module: WorkModuleList(project: item.project, module: item.module, none: "無") { item.module = $0 }
        case .labels: WorkLabelsList(labels: $item.labels)
        case .points: WorkPointsPage(points: $item.points)
        case .design: WorkLinkPage(address: $item.design)
        // These are changed where they stand.
        case .title, .details, .steps, .status, .priority, .due, .start: EmptyView()
        }
    }
}

/// The same page for an item that is saved. Everything counts at once, as in Settings.
struct WorkFactEditor: View {
    let fact: WorkFact

    @Environment(WorkStore.self) private var store
    /// Several taps on one page are one change in the history.
    @State private var start: WorkItem

    init(fact: WorkFact, item: WorkItem) {
        self.fact = fact
        _start = State(initialValue: item)
    }

    var body: some View {
        // Never a copy: the list beside this page can change the same item.
        let item = store.item(start.id) ?? start
        WorkFactPage(fact: fact, item: Binding { item } set: { store.edit(fact, from: $0, since: start) })
    }
}

// MARK: Writing

/// One line.
struct WorkVersionPage: View {
    @Binding var version: String

    @FocusState private var isFocused: Bool

    var body: some View {
        Form {
            TextField("影響版本", text: $version, prompt: Text("例如7.4.1"))
                .accessibilityLabel("影響版本")
                .clearButton()
                .focused($isFocused)
        }
        .task { isFocused = true }
    }
}

/// A number, which can be too large. As long as it is, the one from before stays.
struct WorkPointsPage: View {
    static let limits = 1...40

    /// None at all is possible too.
    static func arePossible(_ points: Int?) -> Bool { points.map { limits.contains($0) } ?? true }

    @Binding var points: Int?

    @State private var number: Int?
    @State private var start: Int?

    init(points: Binding<Int?>) {
        _points = points
        _number = State(initialValue: points.wrappedValue)
        _start = State(initialValue: points.wrappedValue)
    }

    var body: some View {
        Form {
            Section {
                Stepper(value: Binding { number ?? 0 } set: { number = $0 }, in: Self.limits) {
                    NumberFieldRow("故事點數", value: $number, in: Self.limits, unit: "點", prompt: "選填")
                }
            } footer: {
                Text("跟做過的工作比：改一句話是1點，做一個新畫面大約是8點。")
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .onChange(of: number) { points = Self.arePossible(number) ? number : start }
    }
}

/// An address, which can be wrong. As long as it is, the one from before stays.
struct WorkLinkPage: View {
    @Binding var address: URL?

    @FocusState private var isFocused: Bool
    @State private var text: String
    @State private var isWrong = false
    @State private var start: URL?

    init(address: Binding<URL?>) {
        _address = address
        _start = State(initialValue: address.wrappedValue)
        _text = State(initialValue: address.wrappedValue?.absoluteString ?? "")
    }

    var body: some View {
        Form {
            Section {
                WorkLinkField(text: $text, isWrong: isWrong)
                    .focused($isFocused)
            }
            if let start, text == start.absoluteString { Link("打開連結", destination: start) }
        }
        .task { isFocused = true }
        .onChange(of: isFocused) { if !isFocused { isWrong = !text.isEmpty && URL(web: text) == nil } }
        .onChange(of: text) { address = text.isEmpty ? nil : URL(web: text) ?? start }
    }
}

/// The field for an address, with what is wrong with it.
struct WorkLinkField: View {
    @Binding var text: String
    let isWrong: Bool

    var body: some View {
        TextField("設計連結", text: $text, prompt: Text(verbatim: "https://example.com/design"))
            .accessibilityLabel("設計連結")
            .clearButton()
            .keyboardType(.URL)
            .textContentType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .fieldError(isWrong ? "這不是有效的網址，要以https://開頭。" : nil)
    }
}

extension URL {
    /// Only what a browser can open.
    init?(web text: String) {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespaces), encodingInvalidCharacters: false),
            ["http", "https"].contains(url.scheme), url.host()?.contains(".") == true
        else { return nil }
        self = url
    }
}

// MARK: Choosing one

/// The kinds by size, each with what it is for. Asks before a change empties something.
struct WorkKindPage: View {
    @Binding var item: WorkItem
    let isNew: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var next: WorkItem.Kind?

    var body: some View {
        List {
            // One picker for each size: in a single one iOS draws the headers and footers as if they were choices.
            ForEach(WorkItem.Level.allCases) { level in
                Section {
                    Picker("類型", selection: kind(of: level)) {
                        ForEach(WorkItem.Kind.allCases.filter { $0.level == level }) { kind in
                            ItemRow(kind.rawValue, subtitle: kind.about) { kind.mark }
                            .confirmationDialog(
                                "要更改類型嗎？", isPresented: asks(for: kind), titleVisibility: .visible
                            ) {
                                Button("更改類型", role: .destructive) { become(kind) }
                            } message: {
                                Text(loss(as: kind))
                            }
                            .tag(kind)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    .disabled(reason(level) != nil)
                } header: {
                    Text(level.rawValue)
                } footer: {
                    if let reason = reason(level) { Text(reason) }
                }
            }
        }
    }

    private func kind(of level: WorkItem.Level) -> Binding<WorkItem.Kind?> {
        Binding { item.kind.level == level ? item.kind : nil } set: { kind in
            guard let kind else { return }
            if item.lost(as: kind).isEmpty { become(kind) } else { next = kind }
        }
    }

    /// The question comes out of the kind that was tapped.
    private func asks(for kind: WorkItem.Kind) -> Binding<Bool> {
        Binding { next == kind } set: { if !$0 { next = nil } }
    }

    private func loss(as kind: WorkItem.Kind) -> String {
        let lost = item.lost(as: kind).map(\.rawValue).formatted(.list(type: .and))
        return "從「\(item.kind.rawValue)」改成「\(kind.rawValue)」，會清空\(lost)，因為「\(kind.rawValue)」沒有這些欄位。"
    }

    /// Why no kind of this size can be chosen.
    private func reason(_ level: WorkItem.Level) -> String? {
        guard level != item.kind.level else { return nil }
        if isNew { return level == .sub ? "子任務要從它的上層工作裡新增。" : nil }
        return "已經建立的工作不能改成\(level.rawValue)。"
    }

    private func become(_ kind: WorkItem.Kind) {
        item.become(kind)
        dismiss()
    }
}

/// The symbols stand where people choose. The value is only the word, as in Settings, and iOS leaves no room between a
/// symbol and the word there.
struct WorkStatusPicker: View {
    @Binding var status: WorkItem.Status

    var body: some View {
        Picker(selection: $status) {
            ForEach(WorkItem.Status.allCases) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
        } label: {
            Text("狀態")
        } currentValueLabel: {
            Text(status.rawValue)
        }
    }
}

struct WorkPriorityPicker: View {
    @Binding var priority: WorkItem.Priority

    var body: some View {
        Picker(selection: $priority) {
            ForEach(WorkItem.Priority.allCases) { priority in
                priority.choice.tag(priority)
            }
        } label: {
            Text("優先順序")
        } currentValueLabel: {
            Text(priority.rawValue)
        }
    }
}

struct WorkReporterList: View {
    @Binding var reporter: Person

    var body: some View {
        PeoplePicker(
            WorkData.people.map(\.item),
            selection: Binding { reporter.item } set: { if let id = $0?.id { reporter = WorkData.person(id) } },
            suggestions: [WorkData.me.item]
        )
        .dismissesAfterChoice()
    }
}

/// The modules of a project, level by level. Only one without further levels can be chosen. A tap chooses it and goes
/// back.
struct WorkModuleList: View {
    let project: Project
    let module: Module?
    var none: LocalizedStringResource?
    let choose: (Module?) -> Void

    var body: some View {
        SelectionList(
            from: .load {
                try await WorkNetwork.wait()
                return .tree(project.modules, children: \.modules, title: \.name)
            },
            selection: Binding { module?.id } set: { id in
                choose(project.leaves.first { $0.id == id })
            },
            none: none,
            prompt: "搜尋模組",
            isEnabled: { $0.modules == nil },
            row: { ItemRow($0.name) }
        )
        .dismissesAfterChoice()
        .navigationTitle("模組")
    }
}

/// The larger items this one can be a part of. A server looks for them and suggests some before people type.
struct WorkParentList: View {
    @Binding var item: WorkItem

    @Environment(WorkStore.self) private var store

    var body: some View {
        SelectionList(
            from: .search { text in
                try await WorkNetwork.wait()
                guard text.isEmpty else {
                    return [
                        SelectionSection(larger.filter {
                            $0.title.localizedStandardContains(text) || $0.id.localizedStandardContains(text)
                        }),
                    ]
                }
                // What is chosen may not be one of the first five, and has to be seen here.
                let chosen = store.items.filter { $0.id == item.parent }
                let others = larger.filter { $0.id != item.parent }
                return [SelectionSection("建議", Array((chosen + others).prefix(5)))]
            },
            selection: Binding { item.parent } set: { item.parent = $0 },
            // A piece of an item cannot be without it.
            none: item.kind == .sub ? nil : "無",
            prompt: "搜尋標題或編號"
        ) { WorkReference(item: $0) }
        .dismissesAfterChoice()
        // While somebody chooses, a title can be read nowhere else.
        .rows(.fromTop)
    }

    /// Of the next level up, in the same project.
    private var larger: [WorkItem] {
        let level: WorkItem.Level = item.kind == .sub ? .normal : .large
        return store.items.filter { $0.project == item.project && $0.kind.level == level && $0.id != item.id }
    }
}

// MARK: Choosing several

/// A tap takes out who is chosen.
struct WorkPeopleList: View {
    let title: String
    @Binding var people: [Person]

    var body: some View {
        PeoplePicker(
            WorkData.people.map(\.item),
            selection: Binding { people.map(\.item) } set: { people = $0.map { WorkData.person($0.id) } },
            suggestions: [WorkData.me.item]
        )
        .navigationTitle(title)
    }
}

/// A label is only its name.
struct WorkLabel: Identifiable {
    let id: String
}

struct WorkLabelsList: View {
    @Binding var labels: [String]

    var body: some View {
        SelectionList(
            WorkData.labels.map(WorkLabel.init),
            selection: Binding { Set(labels) } set: { chosen in labels = WorkData.labels.filter(chosen.contains) }
        ) { ItemRow($0.id) }
    }
}
