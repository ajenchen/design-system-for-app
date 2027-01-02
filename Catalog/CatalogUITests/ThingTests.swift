@testable import SpecRecorderTesting
import XCTest

/// How `ScreenRecorder.step` finds which list has moved since its picture, and how far. No app is opened for this. The frames
/// are those of a list beside a page on an open iPhone Duo.
@MainActor
final class ThingTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 951, height: 669)
    /// Each row has the same mark, and none of them has moved.
    private let rows = [("投影機", 120.0), ("三腳架", 229), ("麥克風", 338)].flatMap { name, top in
        [
            Thing(label: "逾期", frame: CGRect(x: 46, y: top, width: 24, height: 24)),
            Thing(label: name, frame: CGRect(x: 80, y: top, width: 240, height: 22)),
        ]
    }

    /// The mark of each comment, and the facts of the thing above them.
    private func page(at offset: Double, marks: [Double] = []) -> [Thing] {
        marks.map { Thing(label: "未讀", frame: CGRect(x: 360, y: $0, width: 11, height: 11)) }
            + [("取件地點", 191.0), ("開放時間", 243), ("借用人", 295), ("歸還日", 503), ("用途", 555)].map { name, top in
                Thing(label: name, frame: CGRect(x: 380, y: top + offset, width: 90, height: 22))
            }
    }

    /// The mark of the second row once counted as that of the first, and the list that stood still was scrolled.
    func testSameMarkInEachRow() {
        let moved = Thing.moved(from: rows + page(at: 0), to: rows + page(at: -260), on: screen)
        XCTAssertEqual(moved?.way, 260)
        XCTAssertEqual(moved?.thing.frame.minX, 380, "It is not in the list that has moved")
    }

    /// The only mark in the picture is out of sight, and that of another comment is there.
    func testAnotherMarkHasCome() {
        let moved = Thing.moved(from: page(at: 0, marks: [610]), to: page(at: -260, marks: [420]), on: screen)
        XCTAssertEqual(moved?.way, 260)
    }

    func testEverythingStandsThere() {
        XCTAssertNil(Thing.moved(from: rows + page(at: 0), to: rows + page(at: 0), on: screen))
    }
}
