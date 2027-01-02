import SpecRecorder
import SwiftUI

/// The native date picker for a `Form` or `List`, which keeps to its row at every text size. It takes what `DatePicker`
/// takes. At the largest text sizes iOS draws the date over the edges of a row that is too narrow for it; such a row takes
/// the other style of iOS, the open calendar. Rules: DatePicker.spec.md.
public struct DatePickerRow: View {
    private let native: NativeDatePicker
    @Binding private var selection: Date

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// - Parameter range: Which dates can be chosen, such as `today...`.
    public init(
        _ title: LocalizedStringResource,
        selection: Binding<Date>,
        in range: some RangeExpression<Date> = Date.distantPast...Date.distantFuture,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.init(
            String(localized: title), selection: selection, in: range, displayedComponents: displayedComponents
        )
    }

    @_disfavoredOverload
    public init(
        _ title: String,
        selection: Binding<Date>,
        in range: some RangeExpression<Date> = Date.distantPast...Date.distantFuture,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        native = NativeDatePicker(title: title, range: range.bounds, components: displayedComponents)
        _selection = selection
    }

    public var body: some View {
        Group {
            if isUsual {
                picker
            } else {
                ViewThatFits(in: .horizontal) {
                    picker.frame(idealWidth: longest, maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .leading) {
                        Text(native.title)
                        picker.datePickerStyle(.graphical)
                    }
                }
            }
        }
        .spec("DatePickerRow", label: native.title, usage: "DatePickerRow(\"\(native.title)\", selection: $date)")
    }

    private var picker: some View { native.picker($selection) }

    /// From the third accessibility size the longest date, such as 「2027年12月28日」, is wider than its place on an iPhone.
    private var isUsual: Bool { dynamicTypeSize <= .accessibility2 || !native.components.contains(.date) }

    /// How wide that date is at the largest size; a time goes below it. A sheet on an iPad has room for it, although its
    /// `horizontalSizeClass` is that of an iPhone: `sheet-form-ipad`.
    private var longest: CGFloat { 432 }
}

/// The picker of iOS, with what a row of ours was given for it.
struct NativeDatePicker {
    let title: String
    let range: ClosedRange<Date>
    let components: DatePickerComponents

    /// `.rows(.fromTop)` also reaches the name inside a date picker, and says that the middle of it is its first line.
    /// iOS puts that line in the middle of the cell, so the date would go over the lower edge.
    @MainActor func picker(_ selection: Binding<Date>) -> some View {
        DatePicker(title, selection: selection, in: range, displayedComponents: components).labeledContentStyle(.automatic)
    }
}

public extension Date {
    /// The end after its start moved: as many days and hours later as before, as in Calendar. Between two days the clocks
    /// can change, so the seconds between them do not say how many days they are apart.
    /// - Parameter calendar: The one of the page with its time zone, when it has others than the phone.
    func following(_ start: Date, to newStart: Date, calendar: Calendar = .current) -> Date {
        let length = calendar.dateComponents([.day, .hour, .minute, .second], from: start, to: self)
        return calendar.date(byAdding: length, to: newStart) ?? self
    }
}

extension RangeExpression<Date> {
    /// The first and the last date that can be chosen. The native pickers know no other kind of range. They choose whole
    /// minutes, so a second less is the last one before an end that is not included.
    var bounds: ClosedRange<Date> {
        switch self {
        case let range as ClosedRange<Date>: range
        case let range as Range<Date>: range.lowerBound...max(range.lowerBound, range.upperBound - 1)
        case let range as PartialRangeFrom<Date>: range.lowerBound...Date.distantFuture
        case let range as PartialRangeThrough<Date>: Date.distantPast...range.upperBound
        case let range as PartialRangeUpTo<Date>: Date.distantPast...(range.upperBound - 1)
        default: Date.distantPast...Date.distantFuture
        }
    }
}
