@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Two columns that turn at the same time.
@MainActor
final class RelativeRangeWheelTests: XCTestCase {
    @MainActor @Observable
    final class Model {
        var range = RelativeRange(isPast: false, number: 1, unit: .day)
    }

    private struct Page: View {
        @Bindable var model: Model

        var body: some View {
            VStack {
                Text(model.range.filter.title())
                RelativeRangeWheel(range: $model.range)
            }
        }
    }

    /// iOS says of each column by itself that it stands. What the others show meanwhile is only on its way.
    func testAColumnThatStandsLeavesTheOthersAlone() throws {
        let model = Model(), shown = try Shown(Page(model: model))
        defer { shown.close() }
        let wheel = try XCTUnwrap(shown.all(UIPickerView.self).first)
        // Where a finger has the numbers.
        wheel.selectRow(29, inComponent: 1, animated: false)
        wheel.selectRow(1, inComponent: 0, animated: false)
        wheel.delegate?.pickerView?(wheel, didSelectRow: 1, inComponent: 0)
        Shown.wait(0.5)
        print("WAYS wheel: \(model.range), the numbers stand at \(wheel.selectedRow(inComponent: 1))")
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

    /// Trial: what iOS says about a column that turns, and whether it goes on.
    func testTrialTurning() throws {
        for way in ["selectRow", "scroll"] {
            let model = Model(), shown = try Shown(Page(model: model))
            defer { shown.close() }
            let wheel = try XCTUnwrap(shown.all(UIPickerView.self).first)
            let tables = Shown.all(UITableView.self, in: wheel).filter { $0.contentSize.height > 9_000 }
            print("WAYS turning \(way): \(tables.map { "\(type(of: $0)) \($0.frame) \($0.contentSize)" })")
            if way == "selectRow" {
                wheel.selectRow(300, inComponent: 1, animated: true)
            } else {
                for table in tables { table.setContentOffset(CGPoint(x: 0, y: table.contentOffset.y + 3_000), animated: true) }
            }
            for time in 0..<15 {
                Shown.wait(0.05)
                if time == 2 {
                    wheel.selectRow(1, inComponent: 0, animated: false)
                    wheel.delegate?.pickerView?(wheel, didSelectRow: 1, inComponent: 0)
                }
                print("WAYS turning \(way) \(time): row \(wheel.selectedRow(inComponent: 1)),",
                      "offsets \(tables.map(\.contentOffset.y)), number \(model.range.number)")
            }
        }
    }
}
