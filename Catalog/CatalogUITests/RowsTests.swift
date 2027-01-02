import SpecRecorderTesting
import XCTest

/// 「一列的排法」 in Layout.spec.md, one test for each place of its table. The numbers come from what iOS says about the
/// screen, not from our own layout. The pages are in RowPages.swift.
@MainActor
final class RowsTests: XCTestCase {
    /// Half of the picture that a row has at its start.
    private let half: CGFloat = 22.5

    override func setUp() async throws {
        continueAfterFailure = true
    }

    // MARK: In the middle

    /// A name, with a note, with a picture: every text stands to the point where iOS puts it, at three text sizes.
    func testCentredRowsAreThoseOfIOS() throws {
        let app = try open("rows-like-ios")
        var before: [Row] = []
        for size in ["large", "xxxLarge", "small"] {
            let rows = try rows(in: app) { rows in
                rows.count == 8 && zip(before, rows).allSatisfy { $0.lineHeight != $1.lineHeight }
            }
            guard rows.count == 8 else { return XCTFail("\(size): 8 rows expected, \(rows.count) found") }
            for (before, row) in zip(before, rows) {
                XCTAssertNotEqual(before.lineHeight, row.lineHeight, "\(size): the button changes the size of the text")
            }
            before = rows
            // SwiftUI and UIKit begin a row at another distance from the edge of the list: here a text without a picture.
            let edge = rows[7].start - rows[6].start
            for index in [0, 2, 4, 6] {
                let (ios, ours) = (rows[index], rows[index + 1])
                let place = "\(size), \(ios.texts.map(\.name))"
                print("ROWS \(place): \(ios) | \(ours)")
                XCTAssertEqual(ours.cell.height, ios.cell.height, accuracy: 0.5, "\(place): height")
                XCTAssertEqual(ours.texts.map(\.name), ios.texts.map(\.name), "\(place): texts")
                for (ours, ios) in zip(ours.texts, ios.texts) {
                    XCTAssertEqual(ours.frame.minX - edge, ios.frame.minX, accuracy: 0.5, "\(place): \(ios.name)")
                    XCTAssertEqual(ours.frame.minY, ios.frame.minY, accuracy: 0.5, "\(place): \(ios.name)")
                    XCTAssertEqual(ours.frame.height, ios.frame.height, accuracy: 0.5, "\(place): \(ios.name)")
                }
            }
            app.buttons["換字級"].firstMatch.tap()
        }
    }

    /// Too many words leave the row as high as few, and the page behind it has all of them.
    func testCentredRowsCutTheirWords() throws {
        let app = try open("rows-cut")
        let rows = try rows(in: app)
        guard rows.count == 3 else { return XCTFail("3 rows expected, \(rows.count) found") }
        for row in rows {
            print("ROWS cut \(row)")
            XCTAssertEqual(row.cell.height, rows[0].cell.height, accuracy: 0.5, "\(row)")
        }
        let words = rows[1].texts[0].name
        app.cells.element(boundBy: 1).tap()
        let whole = app.staticTexts[words].firstMatch
        XCTAssertTrue(whole.waitForExistence(timeout: 10))
        pause(1)
        XCTAssertGreaterThan(whole.frame.height, 60, "All of its lines")
    }

    /// Short rows of iOS stay as they are when their group stands from the top. Only a switch or a value beside two
    /// lines leaves their middle and stands on the first one.
    func testShortRowsOfIOSStay() throws {
        let app = try open("rows-short-ios")
        let system = try rows(in: app)
        let ours = try rows(in: open("rows-short"))
        XCTAssertEqual(ours.count, system.count)
        XCTAssertGreaterThan(system.count, 8)
        for (index, (ours, system)) in zip(ours, system).enumerated() {
            XCTAssertEqual(ours.cell.height, system.cell.height, accuracy: 0.5, "Row \(index)")
            print("ROWS short \(index) \(system) | \(ours)")
            let hasNote = system.texts.contains { $0.frame.minY > 35 }
            for thing in system.things {
                // How a row is read as a whole is not the same: some of its texts have no place of their own then.
                guard let same = ours[thing.name] else {
                    XCTAssertTrue(thing.isText, "Row \(index), \(thing.name) is not there")
                    continue
                }
                let isAtEnd = thing.frame.minX > system.cell.width / 2
                let line = hasNote && isAtEnd ? 25.2 : thing.frame.midY
                XCTAssertEqual(same.minX, thing.frame.minX, accuracy: 0.5, "Row \(index), \(thing.name)")
                XCTAssertEqual(same.midY, line, accuracy: 1, "Row \(index), \(thing.name)")
            }
        }
    }

    /// The title and the note of a section are no rows: their symbols stay as small, and as near to the words, as in iOS.
    func testTitlesOfSectionsStay() throws {
        let system = try rows(in: open("rows-swipe-ios"))
        let ours = try rows(in: open("rows-swipe"))
        XCTAssertEqual(system.count, 4, "The title, two rows, the note")
        XCTAssertEqual(ours.count, system.count)
        for (ours, system) in zip(ours, system) {
            print("ROWS titles \(system) | \(ours)")
            XCTAssertEqual(ours.cell.height, system.cell.height, accuracy: 0.5, "\(system)")
            for symbol in system.things where !symbol.isText {
                let same = try XCTUnwrap(ours[symbol.name], "\(ours)")
                XCTAssertEqual(same.minX, symbol.frame.minX, accuracy: 0.5, "\(symbol.name)")
                XCTAssertEqual(same.width, symbol.frame.width, accuracy: 0.5, "\(symbol.name)")
            }
        }
    }

    // MARK: From the top

    func testTextBeginsAtTheTop() throws {
        for row in try rows(in: open("rows-top")) {
            let name = try XCTUnwrap(row.texts.first).frame
            let note = try XCTUnwrap(row.texts.last).frame
            XCTAssertEqual(name.minY, 15, accuracy: 0.5, "\(row): the name")
            XCTAssertEqual(note.minY - name.maxY, 4, accuracy: 0.5, "\(row): the note")
            XCTAssertEqual(row.cell.height, max(75, note.maxY + 15), accuracy: 0.7, "\(row): height")
        }
    }

    func testPictureBeginsWhereTheTextDoes() throws {
        for row in try rows(in: open("rows-top")) {
            let picture = try XCTUnwrap(row["moon.stars"] ?? row["hammer"] ?? row["leaf"], "\(row)")
            XCTAssertEqual(picture.midY - half, try XCTUnwrap(row.texts.first).frame.minY, accuracy: 1, "\(row)")
            guard let dot = row["未讀"] else { continue }
            XCTAssertEqual(dot.midY, picture.midY, accuracy: 1, "\(row): the dot belongs to the picture")
        }
    }

    /// A symbol as high as a line stands beside the first one.
    func testSymbolStandsOnTheFirstLine() throws {
        let rows = try rows(in: open("rows-kinds"))
        let row = try XCTUnwrap(rows.first)
        let (symbol, name) = (try XCTUnwrap(row["bell"]), try XCTUnwrap(row.texts.first).frame)
        XCTAssertGreaterThan(name.height, 30, "The name has two lines")
        XCTAssertEqual(symbol.midY, name.minY + 10.2, accuracy: 1, "\(row)")
    }

    func testWhatIsReadStandsOnTheFirstLine() throws {
        let rows = try rows(in: open("rows-top"))
        for row in rows {
            let name = try XCTUnwrap(row.texts.first).frame
            let arrow = try XCTUnwrap(row["chevron.forward"], "\(row): arrow")
            let time = try XCTUnwrap(row.texts.dropFirst().first).frame
            XCTAssertEqual(arrow.midY, name.midY, accuracy: 0.5, "\(row): arrow")
            XCTAssertEqual(time.midY, name.midY, accuracy: 2, "\(row): time")
            XCTAssertLessThan(time.maxX, arrow.minX, "\(row): the time ends before the arrow")
            let note = try XCTUnwrap(row.texts.last).frame
            if note.height > 30 {
                XCTAssertGreaterThan(note.maxX, time.minX, "\(row): the note runs below the time")
                XCTAssertGreaterThan(note.minY, arrow.maxY, "\(row): the note runs below time and arrow")
            }
        }
        // A line ends where a word does, so not every note is as wide as it could be.
        let ends = rows.compactMap { row in row.texts.last.map { $0.frame.maxX - (row.cell.width - 42) } }
        XCTAssertGreaterThan(ends.max() ?? 0, 0, "A note has the room below the arrow as well: \(rows)")
        let page = try open("rows-long")
        let long = try self.rows(in: page)
        page.swipeUp()
        let end = try self.rows(in: page) { $0.last?["trash"] != nil }
        XCTAssertNotNil(end.last?["trash"], "The end of the page: \(end)")
        var arrows = 0
        for row in long + end {
            for name in ["週六", "chevron.forward"] {
                guard let thing = row[name] else { continue }
                // Beside a name that needs the whole width iOS has no room for the value, and puts it below.
                if name == "週六", let title = row.texts.first?.frame, thing.minY >= title.maxY { continue }
                arrows += name == "週六" ? 0 : 1
                XCTAssertEqual(thing.midY, 25.2, accuracy: 1, "\(name) in a row of iOS, \(row)")
            }
        }
        XCTAssertGreaterThan(arrows, 1, "Behind a symbol, and behind a value")
    }

    /// Only an arrow gives a note more room. What is free before a row that begins further in, such as a reply, does
    /// not, and neither does the switch of iOS beside a row.
    func testRowFurtherInKeepsItsWords() throws {
        let rows = try rows(in: open("rows-further-in"))
        guard rows.count == 4 else { return XCTFail("4 rows expected: \(rows)") }
        XCTAssertNotNil(rows[2]["chevron.forward"], "\(rows[2]): arrow")
        for (row, indent) in zip(rows, [0.0, 60, 60, 0]) {
            let note = try XCTUnwrap(row.texts.last).frame
            XCTAssertGreaterThan(note.height, 30, "\(row): the note has several lines")
            XCTAssertEqual(note.minX, 20 + 45 + 16 + indent, accuracy: 0.5, "\(row): the note begins below the name")
            XCTAssertLessThanOrEqual(note.maxX, row.cell.width - 20 + 0.5, "\(row): the note ends inside the row")
        }
        // Without an arrow there is only the edge of the list to stop at: less than a letter is left.
        for row in rows.prefix(2) {
            let note = try XCTUnwrap(row.texts.last).frame
            XCTAssertGreaterThan(note.maxX, row.cell.width - 20 - 18, "\(row): the note is as wide as it can be")
        }
        let toggle = try XCTUnwrap(rows[3]["switch"], "\(rows[3])")
        XCTAssertLessThan(try XCTUnwrap(rows[3].texts.last).frame.maxX, toggle.minX, "\(rows[3]): beside the switch")
    }

    func testWhatIsTouchedStandsBesideThePicture() throws {
        let rows = try rows(in: open("rows-kinds"))
        guard rows.count == 4 else { return XCTFail("4 rows expected: \(rows)") }
        let answer = try XCTUnwrap(rows[1]["回覆"])
        XCTAssertEqual(answer.midY, try XCTUnwrap(rows[1]["hammer"]).midY, accuracy: 1, "At the middle of the picture")
        let longer = try XCTUnwrap(rows[2]["延長"])
        XCTAssertEqual(longer.midY, try XCTUnwrap(rows[2].texts.first).frame.midY, accuracy: 0.5, "Without a picture")
        for (index, row) in try self.rows(in: open("rows-long")).enumerated() {
            guard let toggle = row["switch"] else { continue }
            XCTAssertEqual(toggle.midY, 25.2, accuracy: 1, "Row \(index) of iOS: switch")
        }
    }

    /// Circle, minus and grip at the middle of the picture. What was at the end goes, and nothing moves up or down.
    func testEditing() throws {
        for (scene, mark) in [("rows-edit", "circle"), ("rows-top", "minus.circle.fill")] {
            let app = try open(scene)
            let before = try rows(in: app)
            app.navigationBars.buttons["編輯"].firstMatch.tap()
            let after = try rows(in: app, once: { $0.allSatisfy(\.hasGrip) })
            XCTAssertEqual(after.count, before.count, scene)
            for (before, after) in zip(before, after) {
                let place = "\(scene), \(after)"
                let symbols = ["moon.stars", "hammer", "leaf"]
                let picture = try XCTUnwrap(symbols.compactMap { after[$0] }.first, place)
                let old = try XCTUnwrap(symbols.compactMap { before[$0] }.first, place)
                XCTAssertEqual(picture.midY, old.midY, accuracy: 0.5, "\(place): the picture stays")
                let names = (before.texts.first?.frame.minY ?? 0, after.texts.first?.frame.minY ?? 1)
                XCTAssertEqual(names.0, names.1, accuracy: 0.5, "\(place): the name stays")
                for mark in [mark, "line.horizontal.3"] {
                    let thing = try XCTUnwrap(after[mark], "\(place): \(mark)")
                    XCTAssertEqual(thing.midY, picture.midY, accuracy: 1, "\(place): \(mark)")
                }
                XCTAssertEqual(after.texts.count, 2, "\(place): the time goes")
                XCTAssertNotNil(after["chevron.forward"], "\(place): the arrow is of iOS and stays")
                let end = try XCTUnwrap(after.texts.last, place).frame.maxY + 15
                XCTAssertEqual(after.cell.height, max(75, end), accuracy: 0.7, "\(place): as high as its words")
            }
            try XCTUnwrap(app.navigationBars.buttons.allElementsBoundByIndex.last).tap()
            let again = try rows(in: app) { rows in !rows.contains(where: \.hasGrip) }
            for (before, again) in zip(before, again) {
                XCTAssertEqual(before.things.map(\.name).sorted(), again.things.map(\.name).sorted(), "As before")
                XCTAssertEqual(before.cell.height, again.cell.height, accuracy: 0.5, "As before")
            }
        }
    }

    /// Nobody is asked before a row goes, so the title bar brings it back to its place: Alert.spec.md.
    func testDeletedRowComesBack() throws {
        let app = try open("rows-top"), name = "週末木工班"
        let before = try rows(in: app).map { $0.texts.first?.name }
        let row = app.cells.containing(.staticText, identifier: name).firstMatch
        // Not `swipeLeft()`: a swipe across the whole row deletes it at once.
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        let end = start.withOffset(CGVector(dx: -150, dy: 0))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
        app.buttons["刪除"].firstMatch.tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5), "The row is still there")
        let undo = app.buttons["還原刪除"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "It went without a question, and nothing takes that back")
        undo.tap()
        XCTAssertEqual(try rows(in: app) { $0.count == before.count }.map { $0.texts.first?.name }, before)
    }

    /// iOS lays a row out again when it has been moved, deleted or given another width. The marks stay where they were.
    func testMarksStayWhenARowIsMoved() throws {
        let app = try open("rows-edit")
        app.navigationBars.buttons["編輯"].firstMatch.tap()
        let before = try rows(in: app, once: { $0.allSatisfy(\.hasGrip) })
        guard before.count >= 3 else { return XCTFail("3 rows expected: \(before)") }
        let grip = try XCTUnwrap(before[2]["line.horizontal.3"], "\(before[2])")
        XCTAssertGreaterThan(before[2].cell.height / 2 - grip.midY, 5, "In this row the middle is somewhere else")
        let (name, width) = (before[2].texts.first?.name, before[2].cell.width)
        var after = before
        // The finger lets go inside of the first row: on the large title above it iOS leaves the row where it was, in a
        // list without any row of ours as well. Now and then iOS does not take the first finger.
        for go in 1...3 where after.first?.texts.first?.name != name {
            let row = try XCTUnwrap(after.first { $0.texts.first?.name == name }, "\(after)")
            func point(_ y: CGFloat) -> XCUICoordinate {
                app.window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: row.cell.minX + grip.midX, dy: y))
            }
            point(row.cell.minY + grip.midY).press(
                forDuration: 0.6, thenDragTo: point(after[0].cell.minY + 10), withVelocity: .slow,
                thenHoldForDuration: 0.6
            )
            after = try rows(in: app) { $0.first?.texts.first?.name == name }
            print("ROWS moved, go \(go): \(after.map { "\($0.texts.first?.name ?? "") \($0.cell)" })")
        }
        XCTAssertEqual(after.first?.texts.first?.name, name, "It is the first now")
        layOnItsSide(app)
        let lying = try rows(in: app) { ($0.first?.cell.width ?? 0) > width + 1 }
        app.putUpright()
        let upright = try rows(in: app) { $0.first?.cell.width == width }
        for (moment, rows) in [("moved", after), ("lying", lying), ("upright", upright)] {
            for row in rows {
                let picture = try XCTUnwrap(row["moon.stars"] ?? row["hammer"] ?? row["leaf"], "\(row)")
                for mark in ["circle", "line.horizontal.3"] {
                    let thing = try XCTUnwrap(row[mark], "\(moment), \(row): \(mark)")
                    XCTAssertEqual(thing.midY, picture.midY, accuracy: 1, "\(moment), \(row): \(mark)")
                }
            }
        }
    }

    /// Trial: a finger moves the rows of iOS alone and of ours. Nothing of iOS is changed or listened to.
    func testTrialDrag() throws {
        try XCTSkipUnless(try ScreenRecorder.isWanted("layout-drag"), "Not this run")
        let recorder = try ScreenRecorder("layout-drag", scene: "drag/ios")
        var faults = ["ios": 0, "ours": 0], right = faults
        func move(_ kind: String, pages: Int, fingers: Int) {
            let said = moves(kind, pages: pages, fingers: fingers, with: recorder)
            faults[kind, default: 0] += said.faults
            right[kind, default: 0] += said.right
        }
        for kind in ["ios", "ours"] { move(kind, pages: 1, fingers: 10) }
        // It was the second finger after the page had opened.
        for kind in ["ours", "ios"] where faults[kind] == 0 { move(kind, pages: 8, fingers: 2) }
        print("DRAG faults \(faults), rows that went where the finger let go \(right)")
        switch (faults["ios"] ?? 0, faults["ours"] ?? 0) {
        case (0, 0) where right.values.contains { $0 < 10 }: print("DRAG proves nothing, the rows did not move")
        case (0, 0): print("DRAG none crashed")
        case (0, _): print("DRAG only ours")
        case (_, 0): print("DRAG iOS alone")
        default: print("DRAG iOS too")
        }
    }

    /// Trial: only when ours failed and those of iOS did not. Ours without one part at a time.
    func testTrialDragParts() throws {
        try XCTSkipUnless(try ScreenRecorder.isWanted("layout-drag-parts"), "Not this run")
        let start = Date.now, recorder = try ScreenRecorder("layout-drag-parts", scene: "drag/ios")
        for kind in ["noHeight", "noWhileMoved", "noReader", "noMarks", "noGrip", "noArrow", "noSpec"]
        where Date.now.timeIntervalSince(start) < 1_300 {
            _ = moves(kind, pages: 1, fingers: 10, with: recorder)
            _ = moves(kind, pages: 4, fingers: 2, with: recorder)
        }
    }

    /// How often something was wrong, and how often a row went where the finger let go.
    private func moves(
        _ kind: String, pages: Int, fingers: Int, with recorder: ScreenRecorder
    ) -> (faults: Int, right: Int) {
        var all: [String] = []
        for page in 1...pages {
            let said = drag(kind == "ours" ? "Layout/rows-edit" : "drag/\(kind)", fingers: fingers, with: recorder)
            print("DRAG \(kind), page \(page): \(said)")
            all += said
        }
        let (faults, right) = (all.filter { $0.hasPrefix("FAULT") }.count, all.filter { $0.hasSuffix(": right") }.count)
        print("DRAG \(kind), \(pages) pages: \(faults) faults of \(all.count) fingers, \(right) right")
        return (faults, right)
    }

    /// What became of each finger. After a fault the page is no longer as it should be, so that is the last.
    private func drag(_ scene: String, fingers: Int, with recorder: ScreenRecorder) -> [String] {
        func isWhole(_ rows: [Row]) -> Bool {
            zip(rows, rows.dropFirst()).allSatisfy { abs($1.cell.minY - $0.cell.maxY) < 1 }
        }
        func names(_ rows: [Row]) -> [String] { rows.map { $0.texts.first?.name ?? "-" } }
        func sorted(_ rows: [Row]) -> [Row] { rows.sorted { $0.cell.minY < $1.cell.minY } }
        let app = recorder.app
        var said: [String] = []
        do {
            try recorder.restart(scene: scene)
            app.navigationBars.buttons["編輯"].firstMatch.tap()
            var before = sorted(try rows(in: app) { $0.count == 3 && $0.allSatisfy(\.hasGrip) && isWhole(sorted($0)) })
            guard before.count == 3, isWhole(before) else { return ["not ready: \(before.map(\.cell))"] }
            // To the top, to the bottom, and into the middle from both sides.
            let ways = [(2, 0), (0, 2), (1, 0), (1, 2), (2, 1), (0, 1)]
            for finger in 0..<fingers {
                let (from, to) = ways[finger % ways.count]
                guard let grip = before[from]["line.horizontal.3"] else { return said + ["no grip"] }
                let x = before[from].cell.minX + grip.midX, goal = before[to].cell
                let point = { (y: CGFloat) in
                    app.window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
                }
                point(before[from].cell.minY + grip.midY).press(
                    forDuration: 0.6, thenDragTo: point(to < from ? goal.minY + 10 : goal.maxY - 10), withVelocity: .slow,
                    thenHoldForDuration: 0.6
                )
                pause(0.5)
                guard app.state == .runningForeground else { return said + ["FAULT the app is gone, \(from) to \(to)"] }
                let after = sorted(try rows(in: app) { $0.count == 3 && isWhole(sorted($0)) })
                let (moved, old, new) = (names(before)[from], names(before), names(after))
                let places = after.map { "\($0.texts.first?.name ?? "-") \($0.cell.minY)+\($0.cell.height)" }
                guard after.count == 3, Set(new) == Set(old), isWhole(after), new.filter({ $0 != moved }) == old.filter({ $0 != moved })
                else { return said + ["FAULT \(from) to \(to): \(old) is \(places)"] }
                let now = new.firstIndex(of: moved) ?? -1
                said.append("\(from) to \(to): \(now == to ? "right" : now == from ? "stays" : "at \(now)")")
                before = after
            }
        } catch {
            guard app.state != .runningForeground else { return said + ["not read: \(error)"] }
            said.append("FAULT the app is gone: \(error)")
        }
        return said
    }

    /// What a menu in such a list offers is drawn by iOS, with the tick of a switch: as in a list without our rows.
    func testMenusStay() throws {
        var menus: [[String]] = []
        for scene in ["rows-swipe-ios", "rows-swipe"] {
            let app = try open(scene)
            // While the actions of a row are open, the first tap only closes them. In the row of iOS the menu opens at
            // its symbol and its words, and not in the middle of the row.
            let (more, copy) = (app.buttons["更多"].firstMatch, app.buttons["複製"].firstMatch)
            for _ in 0..<3 where !copy.exists {
                more.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
                    .withOffset(CGVector(dx: 32, dy: 0)).tap()
                _ = copy.waitForExistence(timeout: 5)
            }
            XCTAssertTrue(copy.exists, scene)
            var last: [String] = []
            for _ in 0..<20 {
                let now = ["複製", "提醒"].map { name in
                    let item = app.descendants(matching: .any)[name].firstMatch
                    guard item.exists else { return "\(name) is not there" }
                    let value = item.value.map { "\($0)" } ?? "-"
                    return "\(name) \(item.elementType.rawValue) \(item.frame.size) \(item.isSelected) \(value)"
                }
                if now == last { break }
                last = now
                pause(0.3)
            }
            print("ROWS menu \(scene): \(last)")
            menus.append(last)
        }
        XCTAssertEqual(menus[1], menus[0])
    }

    func testLargestText() throws {
        let recorder = try recorder("rows-largest")
        try recorder.restart(.largest)
        let rows = try rows(in: recorder.app)
        guard rows.count >= 3 else { return XCTFail("3 rows expected: \(rows)") }
        let group = rows[0]
        XCTAssertNil(group["leaf"], "The picture of a group is left out")
        let words = group.texts.map(\.name)
        XCTAssertEqual(words.count, 3, "The name, the time and the note: \(words)")
        XCTAssertEqual([words.first, words.last], ["屋頂菜園", "澆水"])
        // The phone says whether it is 上午9:12 or 9:12.
        XCTAssertTrue(words.count > 1 && words[1].contains("9:12"), "The time comes right below the name: \(words)")
        let left = Set(group.texts.map { $0.frame.minX.rounded() })
        XCTAssertEqual(left.count, 1, "One below the other: \(group)")
        let line = try XCTUnwrap(group.texts.first).frame
        XCTAssertEqual(try XCTUnwrap(group["chevron.forward"]).midY, line.midY, accuracy: 1.5, "The arrow")
        let (symbol, name) = (try XCTUnwrap(rows[1]["bell"]), try XCTUnwrap(rows[1].texts.first).frame)
        XCTAssertEqual(symbol.midY, name.midY, accuracy: 2, "A symbol stays beside the first line")
        XCTAssertLessThan(symbol.maxX, name.minX, "A symbol stays beside the first line")
        let title = try XCTUnwrap(rows[2].texts.first).frame
        XCTAssertEqual(title.minX, 20 + 64 + 16, accuracy: 1, "A photo stays beside the text, as in Settings: \(rows[2])")
        XCTAssertLessThan(title.minY, 20, "A photo stays beside the text, as in Settings: \(rows[2])")
    }

    /// The same page mirrored: as high, and as far from the other side.
    func testRightToLeft() throws {
        let rows = try rows(in: open("rows-top"))
        let mirrored = try self.rows(in: open("rows-top-rtl"))
        XCTAssertEqual(mirrored.count, rows.count)
        for (row, mirrored) in zip(rows, mirrored) {
            XCTAssertEqual(mirrored.cell.height, row.cell.height, accuracy: 0.5, "\(row)")
            // The arrow points the other way and may have another name.
            for thing in row.things where thing.name != "chevron.forward" {
                let same = try XCTUnwrap(mirrored[thing.name], "\(mirrored): \(thing.name)")
                XCTAssertEqual(same.midY, thing.frame.midY, accuracy: 1, "\(row): \(thing.name)")
                XCTAssertEqual(row.cell.width - same.midX, thing.frame.midX, accuracy: 1, "\(row): \(thing.name)")
            }
            let arrows = mirrored.things.filter { $0.name.hasPrefix("chevron") }
            XCTAssertEqual(try XCTUnwrap(arrows.first).frame.midY, 25.2, accuracy: 1, "\(mirrored): arrow")
        }
    }

    /// The first row with a time is the 20th, and a note comes later. In no frame has an arrow stood anywhere else.
    func testNothingJumps() throws {
        let app = try open("rows-late")
        XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: 10))
        app.buttons["說明來了"].firstMatch.tap()
        for _ in 0..<3 { app.window.swipeUp(velocity: .slow) }
        for _ in 0..<3 { app.window.swipeDown(velocity: .slow) }
        app.buttons["量"].firstMatch.tap()
        let text = app.staticTexts["arrow-places"].firstMatch.label
        print("ROWS late \(text)")
        let rows = text.split(separator: " ").map { $0.split(separator: ":") }.filter { $0.count == 2 }
        XCTAssertGreaterThan(rows.count, 20, "It was scrolled to the first row with a time")
        for row in rows {
            let places = row[1].split(separator: ",").compactMap { Double($0) }
            for place in places { XCTAssertEqual(place, 252, accuracy: 6, "Row \(row[0]): \(places)") }
        }
    }

    /// What is open at midnight says 「今天」 of the new day.
    func testDayBeginsWhileAPageIsOpen() throws {
        let midnight = try open("rows-late").buttons["midnight"].firstMatch
        XCTAssertTrue(midnight.waitForExistence(timeout: 10))
        let before = midnight.label
        pause(2)
        XCTAssertEqual(midnight.label, before, "Nothing else draws it again")
        midnight.tap()
        XCTAssertTrue(becomesTrue { midnight.label != before }, "It is still \(before)")
    }

    // MARK: -

    private struct Thing: Equatable {
        let name: String
        /// From the upper left corner of the row.
        let frame: CGRect
        let isText: Bool
        let isPicture: Bool
    }

    private struct Row: Equatable, CustomStringConvertible {
        let cell: CGRect
        /// Texts, and symbols by their names.
        var things: [Thing] = []

        /// The first line from left to right, and then what is below it.
        var texts: [Thing] {
            let texts = things.filter(\.isText)
            let top = texts.map(\.frame.minY).min() ?? 0
            func order(_ thing: Thing) -> (CGFloat, CGFloat) {
                (thing.frame.minY < top + 8 ? top : thing.frame.minY, thing.frame.minX)
            }
            return texts.sorted { order($0) < order($1) }
        }

        /// Where the first of its texts begins.
        var start: CGFloat { texts.map(\.frame.minX).min() ?? 0 }

        var lineHeight: CGFloat { texts.first?.frame.height ?? 0 }

        var hasGrip: Bool { self["line.horizontal.3"] != nil }

        /// What a row says as a whole is no part of it: other things lie in it.
        mutating func leaveOutWholes() {
            let all = things
            things.removeAll { whole in
                !whole.isPicture && all.contains {
                    $0.frame.width * $0.frame.height < whole.frame.width * whole.frame.height * 0.9
                        && whole.frame.insetBy(dx: -0.5, dy: -0.5).contains($0.frame)
                }
            }
        }

        subscript(_ name: String) -> CGRect? { things.last { $0.name == name }?.frame }

        var description: String {
            "\(Int(cell.height)): " + things.map { "\($0.name.prefix(8)) \($0.frame)" }.joined(separator: ", ")
        }
    }

    private func recorder(_ scene: String) throws -> ScreenRecorder {
        try skipUnlessWanted("layout-\(scene)", in: "Layout")
        return try ScreenRecorder("layout-\(scene)-measured", scene: "Layout/\(scene)")
    }

    private func open(_ scene: String) throws -> XCUIApplication { try recorder(scene).app }

    /// The rows that are on the screen as a whole, once they are what the test waits for and stand still.
    private func rows(in app: XCUIApplication, once isReady: ([Row]) -> Bool = { _ in true }) throws -> [Row] {
        XCTAssertTrue(app.cells.firstMatch.waitForExistence(timeout: 10))
        var last: [Row] = []
        let end = Date(timeIntervalSinceNow: 15)
        while Date.now < end {
            let rows = try rowsNow(in: app)
            if !rows.isEmpty, rows == last, isReady(rows) { return rows }
            last = rows
            pause(0.3)
        }
        return last
    }

    private func rowsNow(in app: XCUIApplication) throws -> [Row] {
        var rows: [Row] = []
        func look(at element: any XCUIElementSnapshot, in cell: CGRect?) {
            var cell = cell
            if element.elementType == .cell {
                cell = element.frame
                rows.append(Row(cell: element.frame))
            }
            if let cell, element.frame.width < cell.width - 1, !element.frame.isEmpty {
                let name = switch element.elementType {
                case .image: element.identifier.isEmpty ? element.label : element.identifier
                case .switch, .toggle: "switch"
                default: element.label
                }
                if !name.isEmpty {
                    let frame = element.frame.offsetBy(dx: -cell.minX, dy: -cell.minY)
                    let (isText, isPicture) = (element.elementType == .staticText, element.elementType == .image)
                    rows[rows.count - 1].things.append(
                        Thing(name: name, frame: frame, isText: isText, isPicture: isPicture)
                    )
                }
            }
            element.children.forEach { look(at: $0, in: cell) }
        }
        look(at: try app.collectionViews.firstMatch.snapshot(), in: nil)
        for index in rows.indices { rows[index].leaveOutWholes() }
        let bottom = app.window.frame.maxY
        return rows.filter { !$0.things.isEmpty && $0.cell.maxY < bottom }
    }
}
