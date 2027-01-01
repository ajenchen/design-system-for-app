import AppDesignSystem
import SwiftUI

/// A new item, or a piece of another one. `save` gets it when the person is done.
struct WorkForm: View {
    let project: Project
    /// The item that this is a piece of.
    var parent: WorkItem?
    let save: (WorkItem) -> Void

    @Environment(WorkStore.self) private var store

    var body: some View {
        WorkFormFields(start: start, isPiece: isPiece, save: save)
    }

    private var isPiece: Bool { parent?.kind.level == .normal }

    private var start: WorkItem {
        var item = WorkItem(
            id: store.nextID(in: project), project: project, title: "", kind: isPiece ? .sub : .task,
            status: .todo, module: parent?.module, reporter: WorkData.me, reported: SampleData.today,
            updated: SampleData.today, parent: parent?.id
        )
        item.changes = [.start(of: item.id, by: item.reporter, at: item.reported)]
        return item
    }
}

private struct WorkFormFields: View {
    private enum Field { case title, points, link }

    let isPiece: Bool
    let save: (WorkItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(WorkStore.self) private var store
    @State private var start: WorkItem
    @State private var draft: WorkItem
    @State private var link = ""
    @State private var isLinkWrong = false
    @FocusState private var focus: Field?
    @State private var hasBegun = false

    init(start: WorkItem, isPiece: Bool, save: @escaping (WorkItem) -> Void) {
        self.isPiece = isPiece
        self.save = save
        _start = State(initialValue: start)
        _draft = State(initialValue: start)
    }

    var body: some View {
        NavigationStack {
            Form {
                what
                // The order of the facts is the one of the page of an item.
                Section {
                    // Nothing is due before it starts.
                    OptionalDatePicker(
                        "期限", selection: $draft.due, in: max(SampleData.today, draft.start ?? .distantPast)...
                    )
                    page(.labels)
                }
                Section {
                    WorkPriorityPicker(priority: $draft.priority)
                    page(.assignees)
                    page(.reporter)
                    page(.watchers)
                    if !isPiece, draft.kind != .epic { page(.parent) }
                }
                Section("\(draft.project.name)的欄位") {
                    ForEach(draft.kind.facts.filter { $0 != .steps }) { ofProject($0) }
                }
                if draft.kind.facts.contains(.steps) {
                    Section {
                        RichTextEditor("重現步驟", text: $draft.steps)
                    } footer: {
                        Text("一步一行，從打開app開始寫。")
                    }
                }
                WorkPhotos(photos: draft.pictures) { $0(&draft.pictures) }
            }
            .scrollDismissesKeyboard(.immediately)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("新增", systemImage: "checkmark", role: .confirm, action: add)
                        .disabled(title.isEmpty)
                }
            }
            .navigationTitle(isPiece ? "新增子任務" : "新增工作")
            .navigationBarTitleDisplayMode(.inline)
            .sheetCancelButton(
                hasChanges: draft != start || !link.isEmpty,
                question: isPiece ? "確定要捨棄新的子任務嗎？" : "確定要捨棄新的工作嗎？"
            )
            .navigationDestination(for: WorkFact.self) { WorkFactPage(fact: $0, item: $draft) }
            .task {
                // It runs again after every page on top, and the keyboard would cover what was just chosen there.
                guard !hasBegun else { return }
                hasBegun = true
                focus = .title
            }
            .onChange(of: focus) { old, _ in
                if old == .link { isLinkWrong = !link.isEmpty && URL(web: link) == nil }
            }
            // The question before it said that the link goes. One that is not finished yet waits for its field.
            .onChange(of: draft.kind) { _, kind in
                if !kind.facts.contains(.design), URL(web: link) != nil { link = "" }
            }
        }
    }

    @ViewBuilder private var what: some View {
        Section {
            TextField("標題", text: $draft.title)
                .accessibilityLabel("標題")
                .focused($focus, equals: .title)
        }
        Section {
            RichTextEditor("說明", text: $draft.details)
        } footer: {
            Text("為什麼要做？做到什麼程度算完成？")
        }
        Section {
            if !isPiece { page(.kind) }
            WorkStatusPicker(status: $draft.status)
        } footer: {
            if draft.kind == .bug {
                Text("""
                    回報之前，先更新到最新版，再換一支手機試試，也找找看是不是已經有人回報。
                    [查看已知的問題⋯](https://example.com/known-issues)
                    """)
            }
        }
    }

    private var title: String { draft.title.trimmingCharacters(in: .whitespacesAndNewlines) }

    @ViewBuilder private func ofProject(_ fact: WorkFact) -> some View {
        switch fact {
        case .version:
            TextFieldRow("影響版本", text: $draft.version, prompt: "例如7.4.1")
        case .start:
            OptionalDatePicker("開始日期", selection: $draft.start, in: ...(draft.due ?? .distantFuture))
        case .points:
            NumberFieldRow("故事點數", value: $draft.points, in: WorkPointsPage.limits, unit: "點", prompt: "選填")
                .focused($focus, equals: .points)
        case .design:
            WorkLinkField(text: address, isWrong: isLinkWrong)
                .focused($focus, equals: .link)
        default:
            page(fact)
        }
    }

    /// What is typed can be wrong. The item has only what a browser can open.
    private var address: Binding<String> {
        Binding { link } set: { text in
            link = text
            draft.design = URL(web: text)
        }
    }

    private func page(_ fact: WorkFact) -> some View {
        NavigationLink(value: fact) { WorkFactRow(fact: fact, item: draft) }
    }

    private func add() {
        draft.title = title
        isLinkWrong = draft.kind.facts.contains(.design) && !link.isEmpty && URL(web: link) == nil
        // The row says itself what is possible.
        if !WorkPointsPage.arePossible(draft.points) {
            focus = .points
        } else if isLinkWrong {
            focus = .link
        } else {
            save(draft)
            store.upload(draft.pictures, to: draft.id)
            dismiss()
        }
    }
}
