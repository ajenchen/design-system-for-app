import SpecRecorder
import SwiftUI

/// A date that may be missing, for a `Form` or `List`. The native `DatePicker` always has a date; this is the row that
/// Reminders has: the date small below the name, a switch behind them, and the calendar opens below. Rules:
/// DatePicker.spec.md.
public struct OptionalDatePicker: View {
    private let native: NativeDatePicker
    @Binding private var selection: Date?

    private static let nameToDate: CGFloat = 2

    @Environment(\.pageCalendar) private var calendar
    @Environment(\.today) private var today
    @State private var isExpanded = false

    /// Turning the switch on starts with today, or with the nearest date in `range`.
    public init(
        _ title: LocalizedStringResource,
        selection: Binding<Date?>,
        in range: some RangeExpression<Date> = Date.distantPast...Date.distantFuture,
        displayedComponents: DatePickerComponents = .date
    ) {
        self.init(
            String(localized: title), selection: selection, in: range, displayedComponents: displayedComponents
        )
    }

    @_disfavoredOverload
    public init(
        _ title: String,
        selection: Binding<Date?>,
        in range: some RangeExpression<Date> = Date.distantPast...Date.distantFuture,
        displayedComponents: DatePickerComponents = .date
    ) {
        native = NativeDatePicker(title: title, range: range.bounds, components: displayedComponents)
        _selection = selection
    }

    public var body: some View {
        Toggle(isOn: hasDate) {
            VStack(alignment: .leading, spacing: Self.nameToDate) {
                Text(native.title)
                if let selection {
                    Text(text(for: selection)).font(.footnote).foregroundStyle(.tint)
                }
            }
        }
        .contentShape(.rect)
        .onTapGesture {
            if selection != nil { expand() }
        }
        .accessibilityActions {
            if selection != nil {
                Button(nameOfExpanding, action: expand)
            }
        }
        .spec(
            "OptionalDatePicker", label: native.title,
            usage: "OptionalDatePicker(\"\(native.title)\", selection: $date)"
        )
        if selection != nil, isExpanded {
            // iOS would write the date once more, as a button. Reminders opens the calendar in its place, and a wheel
            // for a time.
            if native.components.contains(.date) {
                picker.datePickerStyle(.graphical)
            } else {
                picker.datePickerStyle(.wheel).labelsHidden()
            }
        }
    }

    private var picker: some View { native.picker(date) }

    private var nameOfExpanding: String {
        native.components.contains(.date)
            ? word(isExpanded ? "收起月曆" : "展開月曆", in: "DatePicker")
            : word(isExpanded ? "收起時間" : "展開時間", in: "DatePicker")
    }

    private func expand() {
        withAnimation { isExpanded.toggle() }
    }

    private var hasDate: Binding<Bool> {
        Binding {
            selection != nil
        } set: { isOn in
            withAnimation {
                selection = isOn ? min(max(today, native.range.lowerBound), native.range.upperBound) : nil
                isExpanded = isOn
            }
        }
    }

    private var date: Binding<Date> {
        Binding { selection ?? today } set: { selection = $0 }
    }

    private func text(for date: Date) -> String {
        let hasTime = native.components.contains(.hourAndMinute)
        return hasTime && !native.components.contains(.date)
            ? date.timeText(calendar: calendar)
            : date.dayText(withTime: hasTime, today: today, calendar: calendar)
    }
}
