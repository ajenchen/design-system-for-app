import SwiftUI

/// Everything that happened to something, newest first, one section for each day. Put it in a `List`, alone or among
/// your own sections. Its rows are `ChangeRow`s. Rules: ChangeHistory.spec.md.
public struct ChangeHistory<Item: Identifiable, Row: View>: View {
    private struct Day: Identifiable {
        let id: Date
        let items: [Item]
    }

    private let items: [Item]
    private let date: (Item) -> Date
    private let row: (Item) -> Row

    @Environment(\.pageCalendar) private var calendar
    @Environment(\.today) private var today

    public init(_ items: [Item], date: @escaping (Item) -> Date, @ViewBuilder row: @escaping (Item) -> Row) {
        self.items = items
        self.date = date
        self.row = row
    }

    public var body: some View {
        ForEach(days) { day in
            Section(day.id.dayText(today: today, calendar: calendar)) {
                ForEach(day.items, content: row)
            }
        }
    }

    private var days: [Day] {
        Dictionary(grouping: items) { calendar.startOfDay(for: date($0)) }
            .map { day, items in Day(id: day, items: items.sorted { date($0) > date($1) }) }
            .sorted { $0.id > $1.id }
    }
}
