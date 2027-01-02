@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// What stands below the menu: two dates, or a wheel with three columns.
@MainActor
final class RelativeRangeTests: XCTestCase {
    @MainActor @Observable
    final class Model {
        var range = RelativeRange(isPast: false, number: 1, unit: .day)
        var days: DateFilter?
    }

    private struct Wheel: View {
        @Bindable var model: Model

        var body: some View { RelativeRangeWheel(range: $model.range) }
    }

    private struct Days: View {
        @Bindable var model: Model

        var body: some View { Form { RelativeDatePicker("歸還日", selection: $model.days) } }
    }

    /// Two fingers turn two columns, and iOS says of each by itself that it stands.
    func testAColumnThatStandsLeavesTheOthersAlone() throws {
        let model = Model(), shown = try Shown(Wheel(model: model))
        defer { shown.close() }
        let wheel = try XCTUnwrap(shown.all(UIPickerView.self).first)
        // Where a finger has the numbers at this moment.
        wheel.selectRow(29, inComponent: 1, animated: false)
        wheel.selectRow(1, inComponent: 0, animated: false)
        wheel.delegate?.pickerView?(wheel, didSelectRow: 1, inComponent: 0)
        Shown.wait(0.5)
        XCTAssertEqual(model.range, RelativeRange(isPast: true, number: 1, unit: .day), "The numbers still turn")
        XCTAssertEqual(wheel.selectedRow(inComponent: 1), 29, "The numbers are stopped")
        wheel.delegate?.pickerView?(wheel, didSelectRow: 29, inComponent: 1)
        Shown.wait(0.5)
        XCTAssertEqual(model.range, RelativeRange(isPast: true, number: 30, unit: .day))
        // What the app chooses is shown.
        model.range = RelativeRange(isPast: false, number: 3, unit: .year)
        Shown.wait(0.5)
        XCTAssertEqual((0...2).map(wheel.selectedRow(inComponent:)), [0, 2, 3])
    }

    /// An app can have the two days in either order, and what passes is the same.
    func testTheEarlierDayIsTheStart() throws {
        let early = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_804_500_000))
        let late = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: 5, to: early))
        for range in [DateFilter.between(early, late), .between(late, early)] {
            let model = Model()
            model.days = range
            let shown = try Shown(Days(model: model))
            defer { shown.close() }
            let dates = shown.all(UIDatePicker.self).map(\.date)
            XCTAssertEqual(dates.count, 2)
            XCTAssertEqual(dates.first, early, "\(range): 開始")
            XCTAssertEqual(dates.last, late, "\(range): 結束")
        }
    }
}
