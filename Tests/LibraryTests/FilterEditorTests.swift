@testable import AppDesignSystem
import XCTest

/// What a filter lets through: nothing to compare, one rule, several, and what was saved before something else changed.
final class FilterEditorTests: XCTestCase {
    private struct Loan {
        var name: String?
        var days: Double?
        var due: Date?
        var places: [String] = []
        var isLate = false
    }

    private let today = Date(timeIntervalSince1970: 1_800_000_000)
    private let places = [FilterOption("圖書室", id: "library"), FilterOption("體育館", id: "gym")]

    private var fields: [FilterField<Loan>] {
        [
            .text("名稱", id: "name") { $0.name }, .number("天數", id: "days") { $0.days },
            .date("歸還日期", id: "due") { $0.due }, .choice("地點", id: "place", options: places) { $0.places },
            .yesNo("逾期", id: "late") { $0.isLate },
        ]
    }

    private func passes(_ loan: Loan, _ query: FilterQuery) -> Bool { query.matches(loan, fields, today: today) }

    /// As long as nothing says what to look for, everything is there, and the button is not highlighted.
    func testNothingToFilterBy() {
        var off = FilterQuery([FilterCondition("name", .equalTo, .text("鏡頭"))])
        off.isOn = false
        let without: [FilterCondition] = [
            FilterCondition("name", .contains), FilterCondition("name", .contains, .text("  \n")),
            FilterCondition("place", .equalTo, .anyOf([])), FilterCondition("gone", .equalTo, .text("鏡頭")),
        ]
        let queries = [
            FilterQuery(), FilterQuery(match: .any), FilterQuery(without), FilterQuery(match: .any, without), off,
        ]
        for query in queries {
            XCTAssertTrue(passes(Loan(), query), "\(query)")
            XCTAssertEqual(query.activeCount(in: fields), 0, "\(query)")
        }
        // A rule that is not complete does not help one that is.
        let query = FilterQuery(match: .any, without + [FilterCondition("name", .equalTo, .text("鏡頭"))])
        XCTAssertFalse(passes(Loan(name: "相機"), query))
        XCTAssertEqual(query.activeCount(in: fields), 1)
    }

    /// Several rules of one field: one is enough. Of several fields: all of them, or one.
    func testRulesTogether() {
        let rules = [
            FilterCondition("name", .contains, .text("鏡頭")), FilterCondition("name", .contains, .text("相機")),
            FilterCondition("days", .greaterThan, .number(7)),
        ]
        let loans = [
            (Loan(name: "相機", days: 8), true, true), (Loan(name: "相機", days: 7), false, true),
            (Loan(name: "腳架", days: 8), false, true), (Loan(name: "腳架", days: 7), false, false),
        ]
        for (loan, all, any) in loans {
            XCTAssertEqual(passes(loan, FilterQuery(rules)), all, "\(loan)")
            XCTAssertEqual(passes(loan, FilterQuery(match: .any, rules)), any, "\(loan)")
        }
    }

    /// Nothing is not equal to something and does not contain it. Every other comparison needs a value.
    func testLoanWithoutValues() {
        let rules: [(FilterCondition, Bool)] = [
            (FilterCondition("name", .contains, .text("鏡")), false),
            (FilterCondition("name", .doesNotContain, .text("鏡")), true),
            (FilterCondition("name", .equalTo, .text("鏡")), false),
            (FilterCondition("name", .notEqualTo, .text("鏡")), true),
            (FilterCondition("name", .notSet), true),
            (FilterCondition("days", .equalTo, .number(0)), false),
            (FilterCondition("days", .notEqualTo, .number(0)), true),
            (FilterCondition("days", .lessThan, .number(5)), false),
            (FilterCondition("days", .greaterThanOrEqualTo, .number(-5)), false),
            (FilterCondition("days", .notSet), true),
            (FilterCondition("due", .equalTo, .date(.before(today))), false),
            (FilterCondition("due", .notSet), true),
            (FilterCondition("place", .equalTo, .anyOf(["gym"])), false),
            (FilterCondition("place", .notEqualTo, .anyOf(["gym"])), true),
            (FilterCondition("place", .notSet), true),
            (FilterCondition("late", .equalTo, .yesNo(true)), false),
        ]
        for (rule, expected) in rules {
            XCTAssertEqual(passes(Loan(), FilterQuery([rule])), expected, "\(rule)")
        }
    }

    func testLimitsOfNumbersAndWords() {
        let loan = Loan(name: " Camera ", days: 7, due: today, places: ["gym", "library"])
        let rules: [(FilterCondition, Bool)] = [
            (FilterCondition("name", .equalTo, .text("camera\n")), true),
            (FilterCondition("name", .notEqualTo, .text("CAMERA")), false),
            (FilterCondition("name", .notSet), false),
            (FilterCondition("days", .greaterThan, .number(7)), false),
            (FilterCondition("days", .greaterThanOrEqualTo, .number(7)), true),
            (FilterCondition("days", .lessThan, .number(7)), false),
            (FilterCondition("days", .lessThanOrEqualTo, .number(7)), true),
            (FilterCondition("due", .equalTo, .date(.today)), true),
            (FilterCondition("due", .equalTo, .date(.before(today))), false),
            (FilterCondition("place", .equalTo, .anyOf(["gym", "gone"])), true),
            (FilterCondition("place", .notEqualTo, .anyOf(["gym"])), false),
            (FilterCondition("place", .equalTo, .anyOf(["gone"])), false),
        ]
        for (rule, expected) in rules {
            XCTAssertEqual(passes(loan, FilterQuery([rule])), expected, "\(rule)")
        }
    }

    /// What was saved comes back the same, also from a server that does not know `isOn`.
    func testSavedFilter() throws {
        let query = FilterQuery(match: .any, [
            FilterCondition("due", .equalTo, .date(.last(2, .month))),
            FilterCondition("place", .equalTo, .anyOf(["gym"]), titles: ["gym": "體育館"]),
        ])
        XCTAssertEqual(try JSONDecoder().decode(FilterQuery.self, from: try JSONEncoder().encode(query)), query)
        let old = Data(#"{"match": "all", "conditions": []}"#.utf8)
        XCTAssertTrue(try JSONDecoder().decode(FilterQuery.self, from: old).isOn)
    }

    /// An option that is gone still filters, so the card counts it.
    func testWhatIsGoneIsCounted() throws {
        let field = try XCTUnwrap(fields.first { $0.id == "place" })
        let text = try XCTUnwrap(FilterCondition("place", .equalTo, .anyOf(["gym", "gone"])).chosenValues(of: field))
        XCTAssertTrue(text.contains("體育館"), text)
        XCTAssertTrue(text.contains(word("\(1)個已經不在的項目", in: "FilterEditor")), text)
        XCTAssertFalse(text.contains("圖書室"), text)
    }
}
