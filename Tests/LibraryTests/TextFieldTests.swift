@testable import AppDesignSystem
import XCTest

/// What Return and pasted breaks do to a name, and how a number with its unit is read again.
@MainActor
final class TextFieldTests: XCTestCase {
    /// iOS writes the break in the place of the words that are selected.
    func testReturnTakesNothingAway() throws {
        for new in ["\n器材小組", "器材\n小組", "器材小組\n", "器\n組", "\n組", "\n"] {
            let (name, isReturn) = try XCTUnwrap(NameField.inOneParagraph(new, after: "器材小組"), new)
            XCTAssertEqual(name, "器材小組", new)
            XCTAssertTrue(isReturn, new)
        }
        let (name, isReturn) = try XCTUnwrap(NameField.inOneParagraph("\n", after: ""))
        XCTAssertEqual(name, "")
        XCTAssertTrue(isReturn)
    }

    func testPastedBreaksBecomeSpaces() throws {
        let pasted = [
            ("器材小組", "器材小組一\n二", "器材小組一 二"), ("", "一\n\n二\n", "一 二"), ("器材小組", "一\n二", "一 二"),
            // The name had a break before somebody wrote.
            ("一\n二", "一\n二三", "一 二三"), ("一\n二", "一\n", "一"),
        ]
        for (old, new, expected) in pasted {
            let (name, isReturn) = try XCTUnwrap(NameField.inOneParagraph(new, after: old), new)
            XCTAssertEqual(name, expected, new)
            XCTAssertFalse(isReturn, new)
        }
        XCTAssertNil(NameField.inOneParagraph("器材小組", after: "器材"))
    }

    func testNumberWithUnit() throws {
        for unit in ["人", " GB", nil] {
            let format = NumberWithUnit(number: IntegerFormatStyle<Int>(), unit: unit)
            for number in [0, 7, 1234, -5] {
                XCTAssertEqual(try format.parseStrategy.parse(format.format(number)), number, unit ?? "")
            }
            XCTAssertEqual(try format.parseStrategy.parse("12"), 12)
            XCTAssertEqual(try format.parseStrategy.parse("12\(unit ?? "")3"), 123)
        }
    }
}
