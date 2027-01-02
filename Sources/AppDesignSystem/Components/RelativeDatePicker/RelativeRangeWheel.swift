import SwiftUI
import UIKit

struct RelativeRange: Equatable {
    var isPast: Bool
    var number: Int
    var unit: DateFilter.Unit

    var filter: DateFilter { isPast ? .last(number, unit) : .next(number, unit) }
}

/// 「範圍」 with 「過去2個月」 at its end. A tap opens the wheel below it, and as long as that is open the value has the
/// accent colour, as when Calendar repeats something: `dates-calendar-custom`, `dates-calendar-custom-every`.
struct RelativeRangeRow: View {
    @Binding var range: RelativeRange
    @State private var isOpen = false

    var body: some View {
        Button { withAnimation { isOpen.toggle() } } label: {
            LabeledContent(word("範圍", in: "RelativeDatePicker")) {
                let value = Text(range.filter.title())
                // Inside a button iOS paints the value black, and the one of Calendar is grey.
                if isOpen { value.foregroundStyle(.tint) } else { value.foregroundStyle(.secondary) }
            }
        }
        .foregroundStyle(.primary)
        .accessibilityIdentifier("RelativeDatePicker.range")
        if isOpen { RelativeRangeWheel(range: $range) }
    }
}

/// 「未來 1 週」, the wheel of iOS with three columns. The wheel of SwiftUI has only one.
struct RelativeRangeWheel: UIViewRepresentable {
    @Binding var range: RelativeRange

    func makeUIView(context: Context) -> UIPickerView {
        let wheel = UIPickerView()
        wheel.dataSource = context.coordinator
        wheel.delegate = context.coordinator
        return wheel
    }

    func updateUIView(_ wheel: UIPickerView, context: Context) {
        context.coordinator.range = $range
        let rows = Column.rows(of: range)
        for (column, row) in rows.enumerated() where context.coordinator.rows[column] != row {
            wheel.selectRow(row, inComponent: column, animated: false)
        }
        context.coordinator.rows = rows
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView wheel: UIPickerView, context: Context) -> CGSize? {
        CGSize(width: proposal.replacingUnspecifiedDimensions().width, height: wheel.intrinsicContentSize.height)
    }

    func makeCoordinator() -> Coordinator { Coordinator(range: $range) }

    private enum Column: Int, CaseIterable {
        case direction, number, unit

        /// Up to three digits.
        static let numbers = 1...999

        var titles: [String] {
            switch self {
            case .direction: [word("未來", in: "RelativeDatePicker"), word("過去", in: "RelativeDatePicker")]
            case .number: Self.numbers.map { $0.formatted() }
            case .unit: DateFilter.Unit.allCases.map(\.title)
            }
        }

        static func rows(of range: RelativeRange) -> [Int] {
            [
                range.isPast ? 1 : 0,
                min(max(range.number, numbers.lowerBound), numbers.upperBound) - numbers.lowerBound,
                DateFilter.Unit.allCases.firstIndex(of: range.unit) ?? 0,
            ]
        }

        static func range(at rows: [Int]) -> RelativeRange {
            RelativeRange(
                isPast: rows[0] == 1, number: numbers.lowerBound + rows[1], unit: DateFilter.Unit.allCases[rows[2]]
            )
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIPickerViewDataSource, UIPickerViewDelegate {
        fileprivate var range: Binding<RelativeRange>
        /// What each column was told, or said when it stood still. iOS says so of one column at a time, and where the
        /// others are at that moment is only on their way.
        fileprivate var rows = Column.allCases.map { _ in 0 }
        private let titles = Column.allCases.map(\.titles)

        fileprivate init(range: Binding<RelativeRange>) {
            self.range = range
        }

        func numberOfComponents(in wheel: UIPickerView) -> Int { titles.count }

        func pickerView(_ wheel: UIPickerView, numberOfRowsInComponent column: Int) -> Int { titles[column].count }

        func pickerView(_ wheel: UIPickerView, titleForRow row: Int, forComponent column: Int) -> String? {
            titles[column][row]
        }

        func pickerView(_ wheel: UIPickerView, didSelectRow row: Int, inComponent column: Int) {
            rows[column] = row
            range.wrappedValue = Column.range(at: rows)
        }
    }
}
