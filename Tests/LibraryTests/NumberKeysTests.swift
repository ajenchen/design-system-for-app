@testable import AppDesignSystem
import SwiftUI
import XCTest

/// The keys for a number: with a minus only when its limits begin below zero, whatever the limits are.
@MainActor
final class NumberKeysTests: XCTestCase {
    private func keys(_ view: some View) throws -> UIKeyboardType {
        let shown = try Shown(view)
        defer { shown.close() }
        XCTAssertTrue(Shown.waits { !shown.all(UITextField.self).isEmpty })
        return try XCTUnwrap(shown.all(UITextField.self).first).keyboardType
    }

    func testKeysOfAField() throws {
        let limits: [(ClosedRange<Int>?, UIKeyboardType)] = [
            (nil, .numberPad), (0...5, .numberPad), (1...5, .numberPad), (-1...5, .numbersAndPunctuation),
            (Int.min...Int.max, .numbersAndPunctuation), (-5...0, .numbersAndPunctuation),
        ]
        for (limit, expected) in limits {
            let row = NumberFieldRow("名額", value: .constant(3 as Int?), in: limit)
            XCTAssertEqual(try keys(Form { row }), expected, "\(String(describing: limit))")
        }
        for (limit, expected) in [(0...5, .decimalPad), (-5...5, .numbersAndPunctuation)]
            as [(ClosedRange<Decimal>, UIKeyboardType)] {
            let row = NumberFieldRow("溫度", value: .constant(3 as Decimal?), in: limit)
            XCTAssertEqual(try keys(Form { row }), expected)
        }
    }

    /// The limits of a filter may have no end.
    func testKeysOfAFilter() throws {
        let limits: [(ClosedRange<Double>?, UIKeyboardType)] = [
            (nil, .decimalPad), (0...Double.infinity, .decimalPad), (-1...1, .numbersAndPunctuation),
            (-Double.infinity...Double.infinity, .numbersAndPunctuation),
        ]
        for (limit, expected) in limits {
            let field = FilterField<Double>.number("溫度", id: "degrees", in: limit) { $0 }
            let condition = FilterCondition("degrees", .greaterThan, .number(3))
            let page = NavigationStack { FilterConditionPage(condition: .constant(condition), field: field) }
            XCTAssertEqual(try keys(page), expected, "\(String(describing: limit))")
        }
    }
}
