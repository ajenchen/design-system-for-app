import AppDesignSystem
import SpecRecorder
import SwiftUI

/// What has to be done, by whom and until when. It changes often and a little at a time, so people change everything
/// right here, as in Reminders: a text where it stands, any other fact from its row.
struct WorkContent: View {
    let item: WorkItem
    let focus: FocusState<WorkText?>.Binding

    @Environment(WorkStore.self) private var store
    /// What is written on this page counts as one change from here on.
    @State private var start: WorkItem
    /// While somebody writes it, the title can be empty. The item keeps the one from before until there is a new one.
    @State private var title: String?
    @State private var titleBefore = ""
    @State private var addsPart = false

    init(item: WorkItem, focus: FocusState<WorkText?>.Binding) {
        self.item = item
        self.focus = focus
        _start = State(initialValue: item)
    }

    var body: some View {
        List {
            header
            details
            Section {
                WorkFactLink(fact: .kind, item: item)
                WorkFactLink(fact: .status, item: item)
            }
            rating
            // From here on the order of 「詳細資訊」 in Reminders: date, tags, sub-items, priority, people, pictures.
            Section {
                WorkFactLink(fact: .due, item: item)
                WorkFactLink(fact: .labels, item: item)
            }
            if item.kind != .sub, store.canEdit || !store.children(of: item.id).isEmpty {
                WorkSubItems(item: item, adds: $addsPart)
            }
            Section {
                general
                NavigationLink("更多欄位") { WorkMoreFacts(item: item) }
                LabeledContent("建立時間", value: time(item.reported))
                LabeledContent("更新時間", value: time(item.updated))
            }
            if store.canEdit || !item.pictures.isEmpty {
                WorkPhotos(photos: item.pictures, page: item.id) { change in
                    store.update(item.id) { change(&$0.pictures) }
                }
            }
        }
        // On the list: a section gives what is written on it to each of its rows, and each would open the sheet.
        .sheet(isPresented: $addsPart) {
            WorkForm(project: item.project, parent: item) { child in
                withAnimation { store.add(child) }
            }
            .specSurface()
        }
        .onChange(of: focus.wrappedValue) { title = nil }
    }

    @ViewBuilder private var header: some View {
        let subtitle = "\(item.id) · \(item.project.name)"
        if store.canEdit {
            ItemHeader("標題", text: written, subtitle: subtitle) {
                item.kind.mark
            } actions: {
                // What people come to do stands in the page, as 「標示為已完成」 in Schoolwork.
                WorkActions.Finish(ids: [item.id], page: item.id)
                    .labelStyle(.titleOnly)
                    .buttonStyle(.borderedProminent)
            }
            .focused(focus, equals: .title)
        } else {
            ItemHeader(item.title, subtitle: subtitle) { item.kind.mark }
        }
    }

    /// Directly below the title and without one of its own, as the notes of a reminder.
    @ViewBuilder private var details: some View {
        let text = store.binding(item, .details, since: start)
        if WorkWords.areShown(text.wrappedValue, in: store) {
            Section { WorkWords(title: "說明", place: .details, text: text, focus: focus) }
        }
    }

    private var written: Binding<String> {
        Binding { title ?? item.title } set: {
            // Whoever deletes it letter by letter has saved each shorter one on the way.
            if title == nil { titleBefore = item.title }
            title = $0
            let name = $0.trimmingCharacters(in: .whitespacesAndNewlines)
            store.edit(item.id, .title, to: name.isEmpty ? titleBefore : name, since: start)
        }
    }

    /// Whoever asked for it says how it went, and can change it later. Everybody else reads it.
    @ViewBuilder private var rating: some View {
        if store.canEdit, item.status == .done, item.reporter == WorkData.me {
            Section("評分") {
                Rating("做得怎麼樣？", value: Binding { item.stars } set: { stars in
                    store.update(item.id) { $0.stars = stars }
                })
            }
            Section("想說的話") {
                TextField("想說的話", text: remark, prompt: Text("選填"), axis: .vertical)
                    .accessibilityLabel("想說的話")
                    .focused(focus, equals: .remark)
                    .staysInSight()
            }
        } else {
            if let stars = item.stars {
                Section("\(item.reporter.name)的評分") { Rating(stars) }
            }
            if !item.remark.isEmpty {
                Section("想說的話") { Text(item.remark) }
            }
        }
    }

    private var remark: Binding<String> {
        Binding { item.remark } set: { words in store.update(item.id) { $0.remark = words } }
    }

    @ViewBuilder private var general: some View {
        WorkFactLink(fact: .priority, item: item)
        WorkFactLink(fact: .assignees, item: item)
        WorkFactLink(fact: .reporter, item: item)
        WorkFactLink(fact: .watchers, item: item)
        if item.kind != .epic { WorkFactLink(fact: .parent, item: item) }
    }

    private func time(_ date: Date) -> String {
        date.dayText(withTime: true, today: SampleData.today)
    }
}

/// The fields that only this project has.
struct WorkMoreFacts: View {
    @Environment(WorkStore.self) private var store
    /// The item when this page opened.
    @State private var start: WorkItem
    @FocusState private var focus: WorkText?

    init(item: WorkItem) {
        _start = State(initialValue: item)
    }

    var body: some View {
        if let item = store.item(start.id) {
            let steps = store.binding(item, .steps, since: start)
            List {
                Section {
                    ForEach(item.kind.facts.filter { $0 != .steps }) { WorkFactLink(fact: $0, item: item) }
                }
                if item.kind.facts.contains(.steps), WorkWords.areShown(steps.wrappedValue, in: store) {
                    Section("重現步驟") {
                        WorkWords(
                            title: "重現步驟", place: .steps, text: steps, prompt: "一步一行，從打開app開始寫。",
                            focus: $focus
                        )
                    }
                }
            }
            .navigationTitle("更多欄位")
            .toolbar { WorkWritingEnd(focus: $focus) }
        }
    }
}

/// One fact and the way to change it. Who cannot change it can still read what is too long for a row.
struct WorkFactLink: View {
    let fact: WorkFact
    let item: WorkItem

    @Environment(WorkStore.self) private var store

    var body: some View {
        if store.canEdit {
            switch fact {
            // Nothing is due before it starts.
            case .due:
                OptionalDatePicker(
                    fact.rawValue, selection: store.binding(item, .due), in: (item.start ?? .distantPast)...
                )
            case .start:
                OptionalDatePicker(
                    fact.rawValue, selection: store.binding(item, .start), in: ...(item.due ?? .distantFuture)
                )
            case .status: WorkStatusPicker(status: store.binding(item, .status))
            case .priority: WorkPriorityPicker(priority: store.binding(item, .priority))
            default: NavigationLink { WorkFactEditor(fact: fact, item: item) } label: { row }
            }
        } else if fact == .parent, let parent = item.parent {
            NavigationLink { WorkDetail(id: parent) } label: { row }
        } else if WorkFactReader.hasMore(fact, in: item) {
            NavigationLink { WorkFactReader(fact: fact, item: item) } label: { row }
        } else {
            WorkFactRow(fact: fact, item: item, isLink: false)
        }
    }

    private var row: some View { WorkFactRow(fact: fact, item: item) }
}
