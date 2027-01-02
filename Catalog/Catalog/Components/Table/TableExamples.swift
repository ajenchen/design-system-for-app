import AppDesignSystem
import SwiftUI

enum TableExamples: ExampleSet {
    @ViewBuilder
    static func example(_ id: String) -> some View {
        switch id {
        case "sorting": SortedLoans()
        case "selection": ChosenLoans()
        default: MissingExample(id: id)
        }
    }
}

private struct Loan: Identifiable {
    let id: Int
    let item: Equipment
    let person: String
    let days: Int
    let dueDate: Date

    var name: String { item.name }
    /// What is due today is not late yet.
    var isLate: Bool { dueDate < Calendar.current.startOfDay(for: SampleData.today) }
    var status: String { isLate ? "逾期" : "借出中" }
    var hue: Hue { isLate ? .red : .blue }
    var due: String { dueDate.dayText(.numeric, today: SampleData.today) }

    static let all: [Loan] = {
        let people = ["許家禾", "林以澄", "葉沐恩", "許家禾", "丁國維", "林以澄", "袁佳慧", "葉沐恩"]
        let days = [7, 14, 3, 2, 5, 7, 5, 10]
        let left = [4, 9, -2, 1, 3, -1, 2, 6]
        return SampleData.equipment.enumerated().map { index, item in
            Loan(
                id: index, item: item, person: people[index], days: days[index],
                dueDate: Calendar.current.date(byAdding: .day, value: left[index], to: SampleData.today)!
            )
        }
    }()
}

private struct SortedLoans: View {
    @State private var order = [KeyPathComparator(\Loan.dueDate)]
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.dynamicTypeSize) private var textSize

    /// All that the wide table can be sorted by.
    private let columns: [(name: String, comparator: KeyPathComparator<Loan>)] = [
        ("器材", KeyPathComparator(\Loan.name)), ("借用人", KeyPathComparator(\Loan.person)),
        ("歸還日", KeyPathComparator(\Loan.dueDate)), ("狀態", KeyPathComparator(\Loan.status)),
        ("借幾天", KeyPathComparator(\Loan.days)),
    ]

    /// Five columns with very large text do not fit on an iPad either.
    private var isNarrow: Bool { width == .compact || textSize.isAccessibilitySize }

    var body: some View {
        NavigationStack {
            Table(Loan.all.sorted(using: order), sortOrder: $order) {
                TableColumn("器材", value: \.name) { loan in
                    if isNarrow { LoanRow(loan: loan) } else { Text(loan.name) }
                }
                TableColumn("借用人", value: \.person)
                TableColumn("歸還日", value: \.dueDate) { Text($0.due) }
                TableColumn("狀態", value: \.status) { Tag($0.status, hue: $0.hue) }
                TableColumn("借幾天", value: \.days) { Text($0.days, format: .number).monospacedDigit() }
                    .alignment(.numeric)
            }
            // A narrow table shows only its first column.
            .environment(\.horizontalSizeClass, isNarrow ? .compact : width)
            .navigationTitle("借出中")
            .toolbar {
                if isNarrow {
                    MoreMenu { sorting }
                }
            }
        }
    }

    /// Only when it is narrow: there are no names of columns to tap then. In 更多, as in Files: files-menu.
    private var sorting: some View {
        ForEach(columns, id: \.name) { column in
            let isChosen = isSorted(by: column.comparator)
            Toggle(isOn: Binding { isChosen } set: { _ in choose(column.comparator) }) {
                Text(column.name)
                if isChosen { Text(order.first?.order == .forward ? "升冪排序" : "降冪排序") }
            }
        }
    }

    /// Whichever way round it is.
    private func isSorted(by comparator: KeyPathComparator<Loan>) -> Bool {
        let current: PartialKeyPath<Loan>? = order.first?.keyPath
        return current == comparator.keyPath as PartialKeyPath<Loan>
    }

    /// Choosing the same column again turns it round, as a tap on its name does.
    private func choose(_ comparator: KeyPathComparator<Loan>) {
        if isSorted(by: comparator) {
            order[0].order = order[0].order == .forward ? .reverse : .forward
        } else {
            order = [comparator]
        }
    }
}

private struct ChosenLoans: View {
    @State private var chosen: Set<Loan.ID> = [2, 5]
    @State private var editMode = EditMode.active
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.dynamicTypeSize) private var textSize

    private let loans = Loan.all.sorted { $0.dueDate < $1.dueDate }
    private var isNarrow: Bool { width == .compact || textSize.isAccessibilitySize }

    var body: some View {
        NavigationStack {
            table
                .navigationTitle(editMode.isEditing && !chosen.isEmpty ? "已選取\(chosen.count)件" : "借出中")
                .onChange(of: editMode) { if !editMode.isEditing { chosen = [] } }
                .toolbar {
                    EditListButton()
                    if editMode.isEditing {
                        ToolbarItem(placement: .bottomBar) {
                            // Only words: 「Consider using text when a short label communicates more clearly than an
                            // icon」, https://developer.apple.com/design/human-interface-guidelines/buttons
                            Button("提醒歸還") {}.disabled(chosen.isEmpty)
                        }
                        ToolbarSpacer(.flexible, placement: .bottomBar)
                        ToolbarItem(placement: .bottomBar) {
                            // Here too: https://developer.apple.com/design/human-interface-guidelines/buttons
                            Button("延長") {}.disabled(chosen.isEmpty)
                        }
                    }
                }
                .environment(\.editMode, $editMode)
        }
    }

    private var table: some View {
        Table(loans, selection: $chosen) {
            TableColumn("器材") { loan in
                if isNarrow {
                    LoanRow(loan: loan)
                } else {
                    Label {
                        Text(loan.name)
                    } icon: {
                        Avatar(.symbol(loan.item.symbol, hue: loan.item.hue), shape: .thing, size: .inline)
                    }
                }
            }
            TableColumn("借用人", value: \.person)
            TableColumn("歸還日") { Text($0.due) }
            TableColumn("狀態") { Tag($0.status, hue: $0.hue) }
        }
        .environment(\.horizontalSizeClass, isNarrow ? .compact : width)
    }
}

private struct LoanRow: View {
    let loan: Loan

    var body: some View {
        ItemRow(
            loan.name, subtitle: "\(loan.person) · 期限\(loan.due)", tag: Tag(loan.status, hue: loan.hue)
        ) {
            Avatar(.symbol(loan.item.symbol, hue: loan.item.hue), shape: .thing)
        }
    }
}
