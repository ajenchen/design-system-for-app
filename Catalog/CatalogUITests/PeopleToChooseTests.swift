import SpecRecorderTesting
import XCTest

/// The rows of a `PeoplePicker`, where a tap chooses and no page behind a row has all of its words.
@MainActor
final class PeopleToChooseTests: XCTestCase {
    /// Above and below the picture of a person.
    private let margin: CGFloat = 16
    private let picture: CGFloat = 45

    /// Few words leave the row as high as in Contacts. Many go on in the next line, and at the largest text the picture
    /// stays between the circle and the name.
    func testLongNamesAreNotCut() throws {
        try skipUnlessWanted("peoplepicker-longest", in: "PeoplePicker")
        let recorder = try ScreenRecorder("peoplepicker-longest-measured", scene: "PeoplePicker/longest")
        let app = recorder.app
        let short = app.staticTexts["林以澄"].firstMatch
        XCTAssertTrue(short.waitForExistence(timeout: 20), app.debugDescription)
        let line = short.frame.height
        XCTAssertEqual(app.row(beginningWith: "林以澄").frame.height, picture + 2 * margin, accuracy: 0.5)
        for person in [
            ["瑪克西米利安娜．費瑟斯通豪－康斯坦丁諾普魯", "週六上午的親子木工班、屋頂菜園和水電志工"],
            ["Alexandria Montgomery-Featherstonehaugh", "Saturday Woodworking and Rooftop Garden"],
        ] {
            let words = person.map { app.staticTexts[$0].firstMatch.frame }
            for (text, frame) in zip(person, words) { XCTAssertGreaterThan(frame.height, line * 1.5, text) }
            let row = app.row(beginningWith: person[0]).frame
            XCTAssertEqual(words[0].minY - row.minY, margin, accuracy: 0.5, person[0])
            XCTAssertEqual(row.maxY - words[1].maxY, margin, accuracy: 0.5, person[1])
        }

        try recorder.restart(.largest)
        XCTAssertTrue(short.waitForExistence(timeout: 20), app.debugDescription)
        let row = app.row(beginningWith: "林以澄")
        let face = row.images.matching(NSPredicate(format: "label BEGINSWITH %@", "People/")).firstMatch.frame
        XCTAssertEqual(face.width, picture, accuracy: 0.5, app.debugDescription)
        XCTAssertGreaterThan(face.minX, row.images["圓形"].firstMatch.frame.maxX)
        XCTAssertLessThan(face.maxX, short.frame.minX)
    }
}
