import AppDesignSystem
import SwiftUI

/// A field that people change on the detail screen, with the words the history uses for it.
struct WorkField<Value: Equatable & Sendable>: Sendable {
    let name: String
    let path: WritableKeyPath<WorkItem, Value> & Sendable
    let text: @Sendable (Value) -> String?
}

extension WorkField where Value == WorkItem.Status {
    static var status: Self { Self(name: "狀態", path: \.status) { $0.rawValue } }
}

extension WorkField where Value == WorkItem.Priority {
    static var priority: Self { Self(name: "優先順序", path: \.priority) { $0.rawValue } }
}

extension WorkField where Value == WorkItem.Kind {
    static var kind: Self { Self(name: "類型", path: \.kind) { $0.rawValue } }
}

extension WorkField where Value == Person {
    static var reporter: Self { Self(name: "提出的人", path: \.reporter) { $0.name } }
}

extension WorkField where Value == String {
    static var title: Self { Self(name: "標題", path: \.title) { $0 } }
    static var version: Self { Self(name: "影響版本", path: \.version) { $0.isEmpty ? nil : $0 } }
}

extension WorkField where Value == [Person] {
    static var assignees: Self { Self(name: "負責人", path: \.assignees) { list($0.map(\.name)) } }
    static var reviewers: Self { Self(name: "審查者", path: \.reviewers) { list($0.map(\.name)) } }
    static var watchers: Self { Self(name: "追蹤的人", path: \.watchers) { list($0.map(\.name)) } }
}

extension WorkField where Value == [String] {
    static var labels: Self { Self(name: "標籤", path: \.labels, text: list) }
}

extension WorkField where Value == Module? {
    static var module: Self { Self(name: "模組", path: \.module) { $0?.name } }
}

extension WorkField where Value == Date? {
    static var due: Self { Self(name: "期限", path: \.due) { $0?.formatted(date: .long, time: .omitted) } }
    static var start: Self { Self(name: "開始日期", path: \.start) { $0?.formatted(date: .long, time: .omitted) } }
}

extension WorkField where Value == Int? {
    static var points: Self { Self(name: "故事點數", path: \.points) { $0?.formatted() } }
}

extension WorkField where Value == URL? {
    static var design: Self { Self(name: "設計連結", path: \.design) { $0?.absoluteString } }
}

extension WorkField where Value == WorkItem.ID? {
    static var parent: Self { Self(name: "上層工作", path: \.parent) { $0 } }
}

extension WorkField where Value == AttributedString {
    static var details: Self { Self(name: "說明", path: \.details) { String($0.characters) } }
    static var steps: Self { Self(name: "重現步驟", path: \.steps) { String($0.characters) } }
}

/// Several names the way the history writes them.
private func list(_ names: [String]) -> String? {
    names.isEmpty ? nil : names.joined(separator: "、")
}

extension WorkStore {
    /// Changes one field and writes the change into the history.
    ///
    /// - Parameter start: The item before somebody began to write. Everything since then is one change.
    func edit<Value>(_ id: WorkItem.ID, _ field: WorkField<Value>, to value: Value, since start: WorkItem? = nil) {
        guard let current = item(id)?[keyPath: field.path], current != value else { return }
        let old = start?[keyPath: field.path] ?? current
        // They are about what was done last.
        undos = [:]
        update(id) { item in
            item[keyPath: field.path] = value
            item.updated = SampleData.today
            if let start {
                item.changes.removeAll { $0.field == field.name && !start.changes.contains($0) }
            }
            guard old != value else { return }
            item.changes.append(
                .init(
                    id: UUID().uuidString, author: WorkData.me, date: SampleData.today,
                    field: field.name, before: field.text(old), after: field.text(value)
                )
            )
        }
    }

    /// Goes on with what a form had not finished when it closed.
    func upload(_ photos: [WorkItem.Photo], to id: WorkItem.ID) {
        for photo in photos where photo.state != .ready {
            Task {
                let url = await file(of: photo)
                try? await WorkNetwork.wait()
                update(id) {
                    $0.pictures.change(photo.id) {
                        $0.url = url
                        $0.state = url == nil ? .failed : .ready
                    }
                }
            }
        }
    }

    func binding<Value>(
        _ item: WorkItem, _ field: WorkField<Value>, since start: WorkItem? = nil
    ) -> Binding<Value> {
        Binding { item[keyPath: field.path] } set: { self.edit(item.id, field, to: $0, since: start) }
    }
}

