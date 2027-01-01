import AppDesignSystem
import SwiftUI

/// An item in a list. Its title is never cut, as in Reminders, the list of tasks of iOS.
struct WorkRow: View {
    let item: WorkItem
    /// The title of a group says one of these things for all of its rows.
    var grouping = WorkOptions.Grouping.none

    var body: some View {
        ItemRow(item.title, people: faces, isUnread: item.isUnread) {
            item.kind.spokenMark
        } details: {
            WorkRowFacts(item: item, grouping: grouping)
        }
    }

    /// Who is responsible, as in Reminders on the Mac. No face when the title of the group says who it is. Of several
    /// people it names only the first.
    private var faces: [Avatar] {
        guard grouping != .assignee || item.assignees.count > 1 else { return [] }
        return item.assignees.map { person in
            let label = person == item.assignees.first ? "負責人\(person.name)" : person.name
            return Avatar(.image(person.face, name: person.name), size: .inline, label: label)
        }
    }
}

/// How far it is, how important and until when, below that its number. The first line is one text, which iOS breaks
/// where it has to.
private struct WorkRowFacts: View {
    let item: WorkItem
    let grouping: WorkOptions.Grouping

    @Environment(\.backgroundProminence) private var prominence
    @Environment(\.today) private var today

    private typealias Fact = (words: String, text: Text)

    var body: some View {
        if let first = progress.first {
            progress.dropFirst().reduce(first.text) { Text("\($0) · \($1.text)") }
                .imageScale(.small)
                .accessibilityLabel(progress.map { $0.words }.joined(separator: "，"))
        }
        Text(item.id)
    }

    private var progress: [Fact] {
        var facts: [Fact] = []
        if grouping != .status { facts.append((item.status.rawValue, item.status.written(on: prominence))) }
        if grouping != .priority, let marks = item.priority.marks(on: prominence) {
            facts.append(("優先順序\(item.priority.rawValue)", marks))
        }
        if let due = item.dueText(on: today) {
            let isLate = item.isOverdue(on: today)
            let words = "期限\(due)" + (isLate ? "，已逾期" : "")
            // On the blue ground of an open row it is as white as the text around it.
            let isRed = isLate && prominence != .increased
            facts.append((words, isRed ? Text(due).foregroundStyle(ColorToken.errorText.color) : Text(due)))
        }
        return facts
    }
}

/// Another item, as short as people can still tell which one it is.
struct WorkReference: View {
    let item: WorkItem

    var body: some View {
        ItemRow(item.title, subtitle: item.id) {
            item.kind.spokenMark
        }
    }
}

extension WorkItem.Kind {
    /// Many items have the same one, so it is small everywhere: ItemRow.spec.md. For where the name of the kind is
    /// written as well.
    @MainActor var mark: Avatar { avatar(label: nil) }
    /// In a list of items nothing else says which kind one is.
    @MainActor var spokenMark: Avatar { avatar(label: rawValue) }

    @MainActor private func avatar(label: String?) -> Avatar {
        Avatar(.symbol(symbol, hue: hue), shape: .thing, size: .inline, label: label)
    }
}

extension WorkItem.Status {
    /// As the versions in App Store Connect: the symbol has the colour, the word does not. On the blue ground of an open
    /// row it is as white as the word.
    func written(on prominence: BackgroundProminence) -> Text {
        let symbol = Text(Image(systemName: symbol))
        guard let color, prominence != .increased else { return Text("\(symbol) \(rawValue)") }
        return Text("\(symbol.foregroundStyle(color.color)) \(rawValue)")
    }
}

extension WorkItem.Priority {
    /// As in Reminders: exclamation marks in the colour of the app, more of them for what is more important, and none for
    /// what can wait.
    func marks(on prominence: BackgroundProminence) -> Text? {
        guard let symbol else { return nil }
        let marks = Text(Image(systemName: symbol))
        return prominence == .increased ? marks : marks.foregroundStyle(.tint)
    }

    /// Where people choose one, the marks stand beside the word.
    @ViewBuilder var choice: some View {
        if let symbol { Label(rawValue, systemImage: symbol) } else { Text(rawValue) }
    }
}

extension WorkItem {
    /// From the day after the due date.
    func isOverdue(on today: Date) -> Bool {
        !status.isClosed && due.map { $0 < Calendar.current.startOfDay(for: today) } ?? false
    }

    /// Only the day. Nothing once nobody works on it any more.
    func dueText(on today: Date) -> String? { status.isClosed ? nil : due?.dayText(.numeric, today: today) }
}
