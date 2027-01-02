@testable import AppDesignSystem
import XCTest

/// How many sentences a change has, and what is in them.
final class ChangeHistoryTests: XCTestCase {
    func testSentences() throws {
        XCTAssertEqual(FieldChange("負責人").sentences, [])
        XCTAssertEqual(FieldChange("負責人", added: ["小禾"]).sentences.count, 1)
        let both = FieldChange("負責人", added: ["小禾", "陳小明"], removed: ["Amy"]).sentences
        XCTAssertEqual(both.count, 2)
        XCTAssertTrue(both[0].contains("小禾") && both[0].contains("陳小明") && !both[0].contains("Amy"), both[0])
        XCTAssertTrue(both[1].contains("Amy"), both[1])
        let first = try XCTUnwrap(FieldChange("地點", from: nil, to: "體育館").sentences.first)
        XCTAssertTrue(first.contains(word("未設定")) && first.contains("體育館"), first)
    }
}
