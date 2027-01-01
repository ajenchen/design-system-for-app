import AppDesignSystem
import SwiftUI

/// Everything that can be filled in about an item, in the words of the screens.
enum WorkFact: String, CaseIterable, Identifiable {
    case title = "標題"
    case kind = "類型"
    case status = "狀態"
    case details = "說明"
    case assignees = "負責人"
    case reporter = "提出的人"
    case watchers = "追蹤的人"
    case due = "期限"
    case priority = "優先順序"
    case parent = "上層工作"
    case version = "影響版本"
    case steps = "重現步驟"
    case module = "模組"
    case labels = "標籤"
    case start = "開始日期"
    case reviewers = "審查者"
    case points = "故事點數"
    case design = "設計連結"

    var id: String { rawValue }
}

extension WorkItem.Kind {
    /// The fields of the project that make sense for this kind.
    var facts: [WorkFact] {
        switch self {
        case .epic: [.module, .start, .reviewers, .design]
        case .story: [.module, .start, .reviewers, .points, .design]
        case .task: [.version, .steps, .module, .start, .reviewers, .points, .design]
        case .bug: [.version, .steps, .module, .start, .reviewers, .points]
        case .sub: [.module, .points]
        }
    }
}

extension WorkItem {
    /// What is filled in now and has no place in an item of the other kind.
    func lost(as kind: Kind) -> [WorkFact] {
        let lost = self.kind.facts.filter { !kind.facts.contains($0) && isFilled($0) }
        // The largest ones are not a part of anything.
        return kind.level == .large && parent != nil ? [.parent] + lost : lost
    }

    /// Becomes another kind. What has no place there is emptied.
    mutating func become(_ kind: Kind) {
        for fact in lost(as: kind) {
            switch fact {
            case .version: version = ""
            case .steps: steps = ""
            case .module: module = nil
            case .start: start = nil
            case .reviewers: reviewers = []
            case .points: points = nil
            case .design: design = nil
            case .parent: parent = nil
            default: break
            }
        }
        self.kind = kind
    }

    private func isFilled(_ fact: WorkFact) -> Bool {
        switch fact {
        case .version: !version.isEmpty
        case .steps: !steps.characters.isEmpty
        case .module: module != nil
        case .start: start != nil
        case .reviewers: !reviewers.isEmpty
        case .points: points != nil
        case .design: design != nil
        default: true
        }
    }
}

extension WorkStore {
    /// Takes over one fact from a copy that people have changed.
    ///
    /// - Parameter start: The item when they began. Everything since then is one change.
    func edit(_ fact: WorkFact, from copy: WorkItem, since start: WorkItem) {
        let id = copy.id
        switch fact {
        case .title: edit(id, .title, to: copy.title, since: start)
        case .kind:
            atOnce {
                edit(id, .kind, to: copy.kind, since: start)
                // What the new kind has no place for went away together with the old one.
                WorkFact.allCases.filter { $0 != .kind && !copy.kind.facts.contains($0) && $0.isOfProject }
                    .forEach { edit($0, from: copy, since: start) }
            }
        case .status: edit(id, .status, to: copy.status, since: start)
        case .details: edit(id, .details, to: copy.details, since: start)
        case .assignees: edit(id, .assignees, to: copy.assignees, since: start)
        case .reporter: edit(id, .reporter, to: copy.reporter, since: start)
        case .watchers: edit(id, .watchers, to: copy.watchers, since: start)
        case .due: edit(id, .due, to: copy.due, since: start)
        case .priority: edit(id, .priority, to: copy.priority, since: start)
        case .parent: edit(id, .parent, to: copy.parent, since: start)
        case .version: edit(id, .version, to: copy.version, since: start)
        case .steps: edit(id, .steps, to: copy.steps, since: start)
        case .module: edit(id, .module, to: copy.module, since: start)
        case .labels: edit(id, .labels, to: copy.labels, since: start)
        case .start: edit(id, .start, to: copy.start, since: start)
        case .reviewers: edit(id, .reviewers, to: copy.reviewers, since: start)
        case .points: edit(id, .points, to: copy.points, since: start)
        case .design: edit(id, .design, to: copy.design, since: start)
        }
    }
}

private extension WorkFact {
    var isOfProject: Bool { WorkItem.Kind.task.facts.contains(self) }
}

/// One fact of an item in a row, the same on the detail screen, in the form and where people can only read. The value
/// is words, as in Settings: symbols, pictures and colours are where people choose and in the lists of items.
struct WorkFactRow: View {
    let fact: WorkFact
    let item: WorkItem
    /// Whether a tap opens a page that shows the whole value.
    var isLink = true

    @Environment(WorkStore.self) private var store
    @Environment(\.today) private var today
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        LabeledContent(fact.rawValue) {
            // "Avoid truncating text in scrollable regions unless people can open a separate view to read the rest of
            // the content." https://developer.apple.com/design/human-interface-guidelines/typography
            Text(value ?? "未設定").lineLimit(isLink && !dynamicTypeSize.isAccessibilitySize ? 1 : nil)
        }
    }

    /// Nothing filled in is `nil`, also when it is an empty text or nobody.
    private var value: String? { words.flatMap { $0.isEmpty ? nil : $0 } }

    private var words: String? {
        switch fact {
        case .title: item.title
        case .kind: item.kind.rawValue
        case .status: item.status.rawValue
        case .priority: item.priority.rawValue
        case .details: String(item.details.characters)
        case .steps: String(item.steps.characters)
        case .assignees: names(item.assignees)
        case .reporter: item.reporter.name
        case .watchers: names(item.watchers)
        case .reviewers: names(item.reviewers)
        case .due: item.due?.dayText(today: today)
        case .start: item.start?.dayText(today: today)
        case .parent: item.parent.map { store.item($0)?.title ?? $0 }
        case .version: item.version
        case .module: item.module?.name
        case .labels: item.labels.joined(separator: "、")
        case .points: item.points.map { "\($0)點" }
        case .design: item.design?.host()
        }
    }

    private func names(_ people: [Person]) -> String { people.map(\.name).joined(separator: "、") }
}

/// What is too long for a row, for people who cannot change it.
struct WorkFactReader: View {
    let fact: WorkFact
    let item: WorkItem

    /// Whether the row hides something that this screen shows.
    static func hasMore(_ fact: WorkFact, in item: WorkItem) -> Bool {
        switch fact {
        case .assignees: item.assignees.count > 1
        case .watchers: item.watchers.count > 1
        case .reviewers: item.reviewers.count > 1
        case .labels: item.labels.count > 1
        case .design: item.design != nil
        default: false
        }
    }

    var body: some View {
        List {
            switch fact {
            case .assignees: people(item.assignees)
            case .watchers: people(item.watchers)
            case .reviewers: people(item.reviewers)
            case .labels: ForEach(item.labels, id: \.self) { ItemRow($0) }
            case .design:
                if let address = item.design {
                    Text(address.absoluteString)
                    Link("打開連結", destination: address)
                }
            default: EmptyView()
            }
        }
        .navigationTitle(fact.rawValue)
    }

    private func people(_ people: [Person]) -> some View {
        ForEach(people) { person in
            ItemRow(person.name, subtitle: person.team) { Avatar(.image(person.face, name: person.name)) }
        }
    }
}
