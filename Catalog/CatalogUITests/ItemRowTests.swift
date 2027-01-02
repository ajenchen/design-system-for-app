import SpecRecorderTesting
import XCTest

/// What stands at the end of a row, and whether an open row can be read.
@MainActor
final class ItemRowTests: XCTestCase {
    /// Reminders on the Mac has it at the middle of the name: https://support.apple.com/zh-tw/guide/reminders/remnf1ce7672/mac
    func testFaceStandsOnTheFirstLine() throws {
        try skipUnlessWanted("itemrow-person", in: "ItemRow")
        continueAfterFailure = true
        let recorder = try ScreenRecorder("itemrow-person-place", scene: "ItemRow/person")
        let texts = recorder.app.staticTexts
        let short = texts["把三腳架搬到活動中心"].firstMatch
        let long = texts.matching(NSPredicate(format: "label BEGINSWITH %@", "借用投影機之前")).firstMatch
        let faces = recorder.app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "負責的人是"))
        XCTAssertTrue(short.waitForExistence(timeout: 20), recorder.app.debugDescription)
        // iOS names one person once more, inside of the group that has the names of all.
        let groups = faces.allElementsBoundByIndex.map(\.frame).reduce(into: [CGRect]()) { groups, face in
            if !groups.contains(where: { $0.insetBy(dx: -1, dy: -1).contains(face) }) { groups.append(face) }
        }
        guard groups.count == 4 else { return XCTFail("\(groups): \(recorder.app.debugDescription)") }
        let line = short.frame.height
        XCTAssertGreaterThan(long.frame.height, line * 1.5, "The long name has one line")
        for (index, name) in [short, long].enumerated() {
            XCTAssertEqual(groups[index].midY, name.frame.minY + line / 2, accuracy: 0.7, name.label)
        }
        // One, two, three and five people: each next one 15.5 further, and of the fourth the edge.
        for (index, width) in [24, 39.5, 55, 59.5].enumerated() {
            XCTAssertEqual(groups[index].width, width, accuracy: 0.7, "The faces of row \(index)")
        }
    }

    /// Beside letters three times as high nobody could tell whose face it is: the row writes the name as its last line.
    func testNameOfAPersonIsWritten() throws {
        try skipUnlessWanted("itemrow-person", in: "ItemRow")
        let recorder = try ScreenRecorder("itemrow-person-largest", scene: "ItemRow/person")
        try recorder.restart(.largest)
        let row = recorder.app.cells.firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20), recorder.app.debugDescription)
        // Without the text that is the whole row.
        let texts = row.staticTexts.allElementsBoundByIndex.filter { $0.frame.height < row.frame.height / 2 }
        let name = texts.first { $0.label.hasPrefix("負責的人是") }
        XCTAssertNotNil(name, recorder.app.debugDescription)
        XCTAssertEqual(name?.frame.maxY, texts.map(\.frame.maxY).max(), "It is the last line")
    }

    /// The name gives way to a tag, but not more than half of its width: then the tag stands below it.
    func testWideTagStandsBelowTheName() throws {
        try skipUnlessWanted("itemrow-states", in: "ItemRow")
        let app = try ScreenRecorder("itemrow-states-tags", scene: "ItemRow/states").app
        let name = app.staticTexts["活動中心的投影機開不了，換過燈泡也一樣"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 20), app.debugDescription)
        let tags = ["處理中", "等東館櫃台確認"].map { label in
            app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
        }
        let short = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", "圖書室的冷氣在滴水")).firstMatch
        XCTAssertEqual(tags[0].frame.midY, short.frame.midY, accuracy: 2, "Beside the name: \(app.debugDescription)")
        if app.window.frame.width < 500 {
            XCTAssertGreaterThanOrEqual(tags[1].frame.minY, name.frame.maxY, "Below the name: \(app.debugDescription)")
            XCTAssertEqual(tags[1].frame.minX, name.frame.minX, accuracy: 0.5, "Below the name")
        } else {
            XCTAssertEqual(tags[1].frame.midY, name.frame.midY, accuracy: 2, "There is room beside the name")
        }
    }

    /// On iPad iOS paints an open row in the blue of the app. Our blue marks and red dates would be gone there.
    func testAllWordsOfAnOpenRowCanBeRead() throws {
        try skipUnlessWanted("itemrow-arrows-in-columns", in: "ItemRow", devices: ["ipad", "duo"], iphone: false)
        continueAfterFailure = true
        let recorder = try ScreenRecorder("itemrow-open-words", scene: "ItemRow/arrows-in-columns")
        let app = recorder.app
        // The list of reports has a red date inside another text, and its first row is open from the start.
        let rows = [
            ("ItemRow/arrows-in-columns", "歸還露營燈", true, ["東館櫃台", "9:30", "2027"]),
            ("List/reports", "冷氣在滴水", true, ["圖書室", "處理中"]),
            ("List/reports", "投影機開不了", true, ["活動中心", "昨天"]),
            ("List/reports", "冷氣在滴水", false, ["圖書室", "處理中"]),
        ]
        for (index, (scene, name, needsTap, words)) in rows.enumerated() {
            try recorder.restart(scene: scene)
            let title = self.title(name, in: app)
            XCTAssertTrue(title.waitForExistence(timeout: 20), app.debugDescription)
            if needsTap { title.tap() }
            try recorder.shoot("open-\(index + 1)")
            try checkWords([(name, words)], in: recorder)
        }
    }

    /// The same after a menu, which makes the row grey for as long as it is open. Here it sorts the list anew.
    func testAllWordsCanBeReadAfterAMenu() throws {
        try skipUnlessWanted("itemrow-arrows-in-columns", in: "ItemRow", devices: ["ipad", "duo"], iphone: false)
        continueAfterFailure = true
        let recorder = try ScreenRecorder("itemrow-open-after-menu", scene: "List/reports")
        let app = recorder.app
        let name = "冷氣在滴水"
        XCTAssertTrue(title(name, in: app).waitForExistence(timeout: 20), app.debugDescription)
        for (index, order) in ["期限", "通報時間"].enumerated() {
            app.buttons["更多"].firstMatch.tap()
            app.buttons.matching(identifier: order).onTop.tap()
            pause(2)
            try recorder.shoot("after-\(index + 1)")
            try checkWords([(name, ["圖書室", "處理中"])], in: recorder)
        }
    }

    /// The same for every one of several chosen rows. SwiftUI says only to the last one that it stands on blue.
    func testAllWordsOfChosenRowsCanBeRead() throws {
        try skipUnlessWanted("itemrow-arrows-in-columns", in: "ItemRow", devices: ["ipad", "duo"], iphone: false)
        continueAfterFailure = true
        let recorder = try ScreenRecorder("itemrow-chosen-words", scene: "List/reports")
        let app = recorder.app
        app.buttons["編輯"].firstMatch.tap()
        // First the ones with marks and with a red date, last one with neither.
        let rows = [
            ("冷氣在滴水", ["處理中", "圖書室"]), ("投影機開不了", ["等零件", "昨天", "活動中心"]), ("樓梯的燈一直閃", ["東館"]),
        ]
        func choose() {
            for (name, _) in rows {
                // The buttons at the bottom of an open iPhone Duo lie on the last rows, and would take the tap.
                let hidden = app.row(name).frame.maxY - (recorder.screen.height - 80)
                if hidden > 0 {
                    let start = title(rows[0].0, in: app).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                    let end = start.withOffset(CGVector(dx: 0, dy: -hidden - 10))
                    start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
                }
                title(name, in: app).tap()
            }
            // Scrolled and with four buttons, the bar of the list on an iPhone Duo has no room for its title. It keeps the name.
            let bar = app.navigationBars["已選取\(rows.count)件"].firstMatch
            XCTAssertTrue(bar.waitForExistence(timeout: 5), "A tap went elsewhere: \(app.debugDescription)")
        }
        choose()
        try recorder.shoot("chosen")
        try checkWords(rows, in: recorder)
        // Behind a question iOS makes that blue grey, and SwiftUI goes on saying to the row that was chosen last that it is
        // strong: its marks were black. So one with a coloured mark is chosen again. The line begins with its mark.
        for _ in 0..<2 { title(rows[1].0, in: app).tap() }
        let places = rows.prefix(2).map { name, _ -> (name: String, mark: CGRect, ground: CGRect) in
            let line = app.row(name).staticTexts.matching(NSPredicate(format: "label CONTAINS '期限'")).firstMatch.frame
            let row = app.row(name).frame
            return (
                name, CGRect(x: line.minX, y: line.minY, width: 15, height: 20),
                CGRect(x: row.maxX - 40, y: row.maxY - 8, width: 20, height: 4)
            )
        }
        app.buttons["刪除"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["要刪除\(rows.count)件通報嗎？"].waitForExistence(timeout: 5), app.debugDescription)
        let picture = try Picture(recorder)
        for (name, mark, ground) in places {
            XCTAssertFalse(picture.isColored(in: ground), "\(name): iOS leaves it blue, so this proves nothing")
            XCTAssertTrue(picture.isColored(in: mark), "\(name): its mark has lost its colour")
        }
        try recorder.shoot("asked")
        app.buttons.matching(NSPredicate(format: "label == '刪除'")).onTop.tap()
        for (name, _) in rows {
            XCTAssertTrue(app.row(name).waitForNonExistence(timeout: 5), "\(name) is still there")
        }
        // Whoever writes takes the focus from the rows. iOS makes all of them grey and says so only to the last one.
        if UIDevice.current.userInterfaceIdiom == .pad {
            try recorder.restart(.standard, scene: "List/reports")
            XCTAssertTrue(app.buttons["編輯"].waitForExistence(timeout: 20), app.debugDescription)
            app.buttons["編輯"].firstMatch.tap()
            choose()
            app.searchFields.firstMatch.tap()
            pause(1)
            try recorder.shoot("chosen-search")
            try checkWords(
                [("冷氣在滴水", ["圖書室"]), ("投影機開不了", ["活動中心"]), ("樓梯的燈一直閃", ["東館"])], in: recorder,
                withPictures: false
            )
            try checkColors(
                [("冷氣在滴水", "處理中", false), ("投影機開不了", "等零件", true), ("樓梯的燈一直閃", nil, false)], in: recorder
            )
        }
        // In a table a tag and a symbol stand in a cell without a row of ours. In dark mode a tint lets the blue through.
        for look in [ScreenRecorder.Look.standard, .dark] {
            try recorder.restart(look, scene: "Table/selection")
            XCTAssertTrue(title("投影機", in: app).waitForExistence(timeout: 20), app.debugDescription)
            try recorder.shoot("table-\(look)")
            // The red of the design system on its tint stands out 3.7 in a dark card, and 4.5 with Increase Contrast.
            try checkWords([("投影機", ["逾期"]), ("補光燈", ["逾期"])], in: recorder, atLeast: 3)
        }
    }

    /// Trial: chosen rows before, while and after somebody writes in a field beside them, for each way to hear of it.
    func testTrialRowsHearTheFocus() throws {
        try skipUnlessWanted("itemrow-arrows-in-columns", in: "ItemRow", devices: ["ipad", "duo"], iphone: false)
        continueAfterFailure = true
        let recorder = try ScreenRecorder("itemrow-focus-trial", scene: "focus-trial")
        let app = recorder.app
        let names = ["冷氣在滴水", "投影機開不了", "大門關不緊"]
        let way = URL(fileURLWithPath: try XCTUnwrap(app.launchEnvironment["SPEC_RECORDER_COMMANDS"]) + ".way")
        defer { try? FileManager.default.removeItem(at: way) }
        for kind in ["none", "focus", "timer"] {
            try Data(kind.utf8).write(to: way)
            try recorder.restart(.standard, scene: "focus-trial")
            XCTAssertTrue(title(names[0], in: app).waitForExistence(timeout: 20), app.debugDescription)
            func look(_ when: String) throws {
                pause(1)
                let picture = try Picture(recorder)
                for name in names {
                    let (row, title) = (app.row(name), self.title(name, in: app).frame)
                    let end = row.frame
                    let ground = CGRect(x: end.maxX - 40, y: end.minY + 3, width: 20, height: 4)
                    let things = [title] + pictures(before: title, in: row)
                    let said = things.map { "\(picture.isColored(in: $0)) \((picture.contrast(in: $0) * 100).rounded() / 100)" }
                    print("WAYS focus \(kind) \(when) \(name): ground \(picture.isColored(in: ground)), title and pictures \(said)")
                }
                try recorder.shoot("\(kind)-\(when)")
            }
            for name in names { title(name, in: app).tap() }
            try look("chosen")
            app.textFields.firstMatch.tap()
            try look("writing")
            app.textFields.firstMatch.typeText("\n")
            try look("written")
            for _ in 0..<2 { title(names[1], in: app).tap() }
            try look("chosen-again")
        }
    }

    private func title(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.row(name).staticTexts.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
    }

    private func checkWords(
        _ rows: [(name: String, words: [String])], in recorder: ScreenRecorder, atLeast enough: CGFloat = 2,
        withPictures: Bool = true
    ) throws {
        let app = recorder.app
        let picture = try Picture(recorder)
        for (name, words) in rows {
            // The white of iOS for a second line stands out 2.3, red on blue 1.4.
            let title = self.title(name, in: app).frame
            let marks = CGRect(origin: title.origin, size: CGSize(width: 14, height: title.height))
            XCTAssertGreaterThan(picture.contrast(in: marks), 3, "The first letters of \(name)")
            for frame in withPictures ? pictures(before: title, in: app.row(name)) : [] {
                XCTAssertGreaterThan(picture.contrast(in: frame), 3, "The picture of \(name)")
            }
            for word in words {
                let named = NSPredicate(format: "label CONTAINS %@", word)
                // A tag is a text as well, with its words as another one in it.
                let texts = app.row(name).staticTexts.matching(named).allElementsBoundByIndex.map { ($0.label, $0.frame) }
                guard let (label, text) = texts.min(by: { $0.1.width < $1.1.width }) else {
                    XCTFail("\(word): \(app.debugDescription)")
                    continue
                }
                // Only the word counts: its first letter or the symbol of a status before it. What does not begin its line
                // ends it, as 「昨天」 does, and there the last letter counts.
                let start = label.hasPrefix(word) ? text.minX : text.maxX - 13
                let letters = CGRect(x: start, y: text.minY, width: 13, height: text.height)
                XCTAssertGreaterThan(picture.contrast(in: letters), enough, "\(word) of \(name)")
            }
        }
    }

    /// The circle for choosing, and the small picture that says what kind it is. A picture with a ground of its own is
    /// larger and keeps its colour.
    private func pictures(before title: CGRect, in row: XCUIElement) -> [CGRect] {
        row.images.allElementsBoundByIndex.map(\.frame)
            .filter { $0.maxX < title.minX && $0.width < 40 }
            .sorted { $0.minX < $1.minX }
    }

    /// Where iOS has made the ground of a chosen row grey, all that is white on blue has its own colour again. How much it
    /// stands out there says nothing about that: the lamp 2.1, and 2.6 on white.
    private func checkColors(_ rows: [(name: String, state: String?, isLate: Bool)], in recorder: ScreenRecorder) throws {
        let app = recorder.app
        let picture = try Picture(recorder)
        for (name, state, isLate) in rows {
            let row = app.row(name)
            let found = pictures(before: title(name, in: app).frame, in: row)
            guard found.count == 2 else { XCTFail("\(name): \(found)"); continue }
            let (circle, kind, end) = (found[0], found[1], row.frame)
            let ground = CGRect(x: end.maxX - 40, y: end.maxY - 8, width: 20, height: 4)
            XCTAssertFalse(picture.isColored(in: ground), "\(name): iOS leaves it blue, so this proves nothing")
            // The dot for what is not read stands between the two.
            var parts = [
                ("dot", CGRect(x: circle.maxX + 1, y: kind.midY - 3, width: kind.minX - circle.maxX - 2, height: 6)),
                ("picture", kind),
            ]
            if let state {
                // 「◔ 等零件 · !!! · 昨天」
                let line = row.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", state)).firstMatch.frame
                let (mark, rest) = line.divided(atDistance: 13, from: .minXEdge)
                let (date, middle) = rest.divided(atDistance: 30, from: .maxXEdge)
                parts += [("mark of its state", mark), ("priority", middle)]
                if isLate { parts.append(("date that is over", date)) }
            }
            for (part, frame) in parts {
                XCTAssertTrue(picture.isColored(in: frame), "\(name): the \(part) has lost its colour")
            }
        }
    }

    /// The button is 28 high. A touch five points above it or below it presses it all the same, and what helps people
    /// to touch gets a place of 44.
    func testButtonIsEasyToTouch() throws {
        try skipUnlessWanted("itemrow-trailing", in: "ItemRow")
        let app = try ScreenRecorder("itemrow-trailing-touch", scene: "ItemRow/trailing").app
        let row = app.row("補光燈")
        XCTAssertTrue(row.waitForExistence(timeout: 20), app.debugDescription)
        let button = row.buttons["借用"].firstMatch.frame
        XCTAssertGreaterThanOrEqual(min(button.width, button.height), 43.5, "\(button)")
        let borrowed = app.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES '[0-9].*歸還'"))
            .firstMatch
        for (side, isBorrowed) in [(-1.0, true), (1.0, false)] {
            // The margin of the row, half a picture and half a button; then half the button and five points.
            let place = CGVector(dx: row.frame.width - 20 - 29, dy: 15 + 22.5 + side * (14 + 5))
            row.coordinate(withNormalizedOffset: .zero).withOffset(place).tap()
            let isPressed = isBorrowed
                ? borrowed.waitForExistence(timeout: 5) : borrowed.waitForNonExistence(timeout: 5)
            XCTAssertTrue(isPressed, "\(side): \(app.debugDescription)")
        }
    }
}
