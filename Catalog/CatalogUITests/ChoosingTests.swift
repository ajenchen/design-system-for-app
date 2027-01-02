import SpecRecorderTesting
import XCTest

/// What happens when people choose in a list or in the row of filters above it.
@MainActor
final class ChoosingTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// The line that iOS draws in the bar has to be there on every screen, not only on an iPhone: `LimitNote.swift`.
    func testLimitStandsAboveTheTitle() throws {
        let app = try start("limit", of: "SelectionList", devices: ["ipad", "duo", "duo-folded"])
        let bar = app.navigationBars.firstMatch
        let note = bar.staticTexts["選取最多2個。"], title = bar.staticTexts["SelectionList"]
        XCTAssertTrue(note.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(note.isHittable, "Something covers how many are possible")
        XCTAssertLessThanOrEqual(note.frame.maxY, title.frame.minY + 1, "It is not above the title")
    }

    func testNothingMoreCanBeChosenAtTheLimit() throws {
        let app = try start("limit", of: "PeoplePicker", devices: ["ipad", "duo", "duo-folded"])
        let count = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "最多")).firstMatch
        let chosen = choice("唐語宸", in: app), other = choice("葉沐恩", in: app)
        XCTAssertTrue(chosen.waitForExistence(timeout: 10))
        XCTAssertTrue(app.navigationBars.staticTexts[count.label].exists, "The title bar says how many are possible")
        XCTAssertTrue(app.navigationBars.staticTexts["借用保證人"].exists, "The title stays, as in Contacts")
        XCTAssertTrue(chosen.isSelected, app.debugDescription)
        other.tap()
        XCTAssertTrue(becomesTrue { !other.isSelected }, "Two of two are chosen, so no mark stays")
        chosen.tap()
        XCTAssertTrue(becomesTrue { !chosen.isSelected }, "What is chosen can be taken back")
        other.tap()
        XCTAssertTrue(becomesTrue { other.isSelected }, "There is room again")
        chosen.tap()
        XCTAssertTrue(becomesTrue { !chosen.isSelected }, "Two of two are chosen again")
        app.search.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(becomesTrue { count.exists && count.isHittable }, "It still says so while people search")
    }

    /// As in the contact picker of iOS: the mark stays, so the names stand below each other, and a tap does nothing.
    func testWhatCannotBeChosenKeepsItsMark() throws {
        let app = try start("several", of: "PeoplePicker")
        let gone = choice("江季恩", in: app), other = choice("方雅雲", in: app)
        XCTAssertTrue(gone.waitForExistence(timeout: 10))
        let names = ["江季恩", "方雅雲"].map { app.staticTexts[$0].firstMatch.frame.minX }
        XCTAssertEqual(names[0], names[1], accuracy: 0.5)
        XCTAssertFalse(row("江季恩", in: app).isEnabled, "VoiceOver hears a button that is turned off")
        gone.tap()
        other.tap()
        XCTAssertTrue(becomesTrue { other.isSelected }, app.debugDescription)
        XCTAssertFalse(gone.isSelected)
    }

    /// The drill was chosen before it broke.
    func testWhatIsChosenCanAlwaysBeTakenOut() throws {
        let app = try start("unavailable", of: "SelectionList")
        let drill = choice("充電電鑽", in: app)
        XCTAssertTrue(drill.waitForExistence(timeout: 10))
        XCTAssertTrue(drill.isSelected, app.debugDescription)
        drill.tap()
        XCTAssertTrue(becomesTrue { !drill.isSelected })
        drill.tap()
        XCTAssertFalse(becomesTrue { drill.isSelected }, "Now it is like the others that cannot be chosen")
    }

    /// Who was chosen earlier counts, so they are there also when the list does not have them any more.
    func testWhoIsNotInTheListCanBeTakenOut() throws {
        let person = choice("游子晴", in: try start("missing", of: "PeoplePicker"))
        XCTAssertTrue(person.waitForExistence(timeout: 10))
        XCTAssertTrue(person.isSelected)
        person.tap()
        XCTAssertTrue(becomesTrue { !person.isSelected })
    }

    /// The level itself cannot be chosen, so its name leads to what is in it.
    func testSearchShowsWhatIsInsideALevel() throws {
        let app = try start("near-end", of: "SelectionList")
        search("屋頂", in: app)
        let garden = row("菜園", in: app)
        XCTAssertTrue(garden.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(row("屋頂", in: app).exists)
        XCTAssertFalse(row("大禮堂", in: app).exists)
        garden.tap()
        XCTAssertTrue(becomesTrue { garden.isSelected })
    }

    /// The server suggests three events, and the one that was found is none of them.
    func testWhatWasFoundCanStillBeTakenOut() throws {
        let app = try start("found", of: "FilterEditor")
        let rule = app.row("快速過濾")
        XCTAssertTrue(rule.waitForExistence(timeout: 10))
        rule.tap()
        let suggested = row("屋頂觀星夜", in: app), found = row("親子木工課", in: app)
        XCTAssertTrue(suggested.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(found.exists)
        search("親子", in: app)
        XCTAssertTrue(found.waitForExistence(timeout: 5), app.debugDescription)
        found.tap()
        XCTAssertTrue(becomesTrue { found.isSelected })
        app.cancel()
        XCTAssertTrue(suggested.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(found.isSelected, "It stands with the suggestions")
        found.tap()
        XCTAssertTrue(becomesTrue { !found.isSelected })
    }

    /// A list on a page of its own goes back when somebody chooses, and a keyboard that was closed before stays closed.
    /// Whoever was still writing gets it back from iOS.
    func testChoosingGoesBack() throws {
        let app = try start("pushed", of: "SelectionList")
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 20), "People came to write")
        let name = app.textFields.firstMatch
        // As people do, who write on a keyboard that they see: what comes before it stands may be lost.
        _ = try app.standing()
        name.typeText("工具盤點")
        XCTAssertTrue(becomesTrue { name.value as? String == "工具盤點" }, "The field has \(name.value ?? "nothing")")
        name.typeText("\n")
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 10), "The return key closes it")
        let link = app.button(beginningWith: "資料夾")
        XCTAssertTrue(link.waitForExistence(timeout: 10), app.debugDescription)
        link.tap()
        let folder = row("表單", in: app)
        XCTAssertTrue(folder.waitForExistence(timeout: 10), app.debugDescription)
        folder.tap()
        let chosen = app.buttons.matching(
            NSPredicate(format: "label BEGINSWITH '資料夾' AND label CONTAINS '表單'")
        ).firstMatch
        XCTAssertTrue(chosen.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertFalse(keyboard.waitForExistence(timeout: 3), "It was closed before")
    }

    /// Only an arrow closes a level. The row that was chosen does not go away under the finger, and what was found in a
    /// search stands in its level afterwards.
    func testAChoiceClosesNoLevel() throws {
        let app = try start("levels", of: "SelectionList")
        let chosen = row("春季工作坊", in: app), other = row("表單", in: app), found = row("木工坊", in: app)
        XCTAssertTrue(chosen.waitForExistence(timeout: 10))
        XCTAssertFalse(found.exists, "Its level is closed")
        other.tap()
        XCTAssertTrue(becomesTrue { other.isSelected && !chosen.isSelected }, app.debugDescription)
        XCTAssertFalse(chosen.waitForNonExistence(timeout: 2), "Its levels stay open")
        search("木工", in: app)
        XCTAssertTrue(found.waitForExistence(timeout: 5), app.debugDescription)
        found.tap()
        XCTAssertTrue(becomesTrue { found.isSelected })
        app.cancel()
        XCTAssertTrue(other.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(found.exists, "Its level is open now")
        XCTAssertTrue(chosen.exists, "and so are the ones from before")
    }

    /// The name, the note and the value: none of them stands out more than the name.
    func testAllWordsOfWhatCannotBeChosenArePale() throws {
        let app = try start("unavailable", of: "SelectionList")
        XCTAssertTrue(app.row(beginningWith: "投影機").waitForExistence(timeout: 10), app.debugDescription)
        let picture = try Picture(app.screenshot().image, width: app.window.frame.width)
        let contrast = { (word: String, name: String) in
            let text = app.row(beginningWith: name).staticTexts[word].firstMatch
            XCTAssertTrue(text.exists, "\(word) of \(name)")
            return picture.contrast(in: text.frame)
        }
        XCTAssertGreaterThan(contrast("無線麥克風", "無線麥克風"), 10)
        XCTAssertGreaterThan(contrast("活動中心", "無線麥克風"), 3)
        for word in ["投影機", "活動中心", "借出中"] { XCTAssertLessThan(contrast(word, "投影機"), 2, word) }
    }

    /// Whether people choose one or several, only the words of who cannot be chosen pale, as in the contact picker.
    func testWhoCannotBeChosenKeepsTheirPhoto() throws {
        for example in ["one", "several"] {
            let app = try start(example, of: "PeoplePicker")
            let row = app.row(beginningWith: "江季恩"), name = row.staticTexts["江季恩"].firstMatch
            XCTAssertTrue(name.waitForExistence(timeout: 10), app.debugDescription)
            let picture = try Picture(app.screenshot().image, width: app.window.frame.width)
            XCTAssertLessThan(picture.contrast(in: name.frame), 2, example)
            let front = row.frame.divided(atDistance: name.frame.minX - row.frame.minX, from: .minXEdge).slice
            XCTAssertGreaterThan(picture.contrast(in: front), 10, "The photo is pale: \(example)")
        }
    }

    /// Three ways to keep iOS from choosing a row, before and after a tap on each.
    func testRowsThatIOSDoesNotChoose() throws {
        try skipUnlessWanted("selectionlist-unavailable-ios", in: "SelectionList")
        let recorder = try ScreenRecorder(
            "selectionlist-unavailable-ios-touched", scene: "SelectionList/unavailable-ios"
        )
        for name in ["selectionDisabled", "disabled", "不收", "也可以選"] {
            let text = recorder.app.staticTexts[name].firstMatch
            XCTAssertTrue(text.waitForExistence(timeout: 10))
            text.tap()
            let isSelected = recorder.app.row(beginningWith: name).isSelected
            print("MARK \(name): \(isSelected) \(text.frame)")
            if name.hasSuffix("isabled") { XCTAssertFalse(isSelected, name) }
        }
        try recorder.shoot("touched")
        try recorder.finish()
    }

    /// Where a row that is a menu takes a touch, that of iOS and ours: on its words, from the edge down, and on the plus
    /// at its end. Beside the plus is the margin of the card, where a menu of iOS does not open either.
    func testWholeRowOpensTheMenu() throws {
        try skipUnlessWanted("filtereditor-empty", in: "FilterEditor")
        let recorder = try ScreenRecorder("filtereditor-empty-touch", scene: "FilterEditor/empty")
        let app = recorder.app
        var closed: [String] = []
        for (scene, label, item) in [
            ("IOSFaults/menu-disabled", "加入照片", "拍照"), ("FilterEditor/empty", "加入過濾條件", "狀態"),
        ] {
            for (x, y) in [(0.2, 2), (0.2, 5), (0.2, 10), (0.2, 26), (0.93, 26)] {
                try recorder.restart(scene: scene)
                let named = NSPredicate(format: "label BEGINSWITH %@", label)
                XCTAssertTrue(app.cells.containing(named).firstMatch.waitForExistence(timeout: 10))
                let row = app.cells.containing(named).allElementsBoundByIndex.last ?? app.cells.firstMatch
                let start = row.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0))
                start.withOffset(CGVector(dx: 0, dy: y)).tap()
                let isOpen = app.buttons[item].firstMatch.waitForExistence(timeout: 2)
                print("TOUCH \(scene) \(x) \(y): \(isOpen) \(row.frame)")
                if scene == "FilterEditor/empty", y >= 5, !isOpen { closed.append("\(x) \(y)") }
            }
        }
        XCTAssertEqual(closed, [], "44 of the 52 points of the row open the menu, from the first word to the plus")
    }

    /// The rows of iOS do all of it: add, take out after a question, and the rest of the form still works.
    func testPeopleInAFormAreAddedAndTakenOut() throws {
        let app = try start("in-form", of: "PeoplePicker")
        let add = app.buttons["加入一起籌備的人"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        let minus = app.images.matching(NSPredicate(format: "identifier == %@", "minus.circle.fill"))
        XCTAssertGreaterThan(minus.count, 0, app.debugDescription)
        minus.element(boundBy: minus.count / 2).tap()
        let delete = app.buttons["刪除"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(helper("林以澄", in: app).exists, "iOS asks first")
        delete.tap()
        XCTAssertTrue(helper("林以澄", in: app).waitForNonExistence(timeout: 5))
        add.tap()
        let other = app.row(beginningWith: "唐語宸")
        XCTAssertTrue(other.waitForExistence(timeout: 10))
        other.tap()
        app.buttons["完成"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["一起籌備的人"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(helper("唐語宸", in: app).exists, app.debugDescription)
        app.button(beginningWith: "種類").tap()
        let menuItem = app.buttons["實作"].firstMatch
        XCTAssertTrue(menuItem.waitForExistence(timeout: 5), "Other rows still open their menu")
    }

    func testNothingIsAChoiceToo() throws {
        let app = try start("none", of: "SelectionList")
        let none = row("無", in: app), place = row("攝影棚", in: app)
        XCTAssertTrue(none.waitForExistence(timeout: 10))
        XCTAssertTrue(none.isSelected)
        place.tap()
        XCTAssertTrue(becomesTrue { place.isSelected && !none.isSelected })
        none.tap()
        XCTAssertTrue(becomesTrue { none.isSelected && !place.isSelected })
    }

    /// The field goes when the list that comes cannot be searched, and what somebody typed meanwhile goes with it.
    func testNothingStaysAChoiceWhenTheSearchGoes() throws {
        let app = try start("arrives", of: "SelectionList")
        search("木", in: app)
        XCTAssertTrue(row("攝影棚", in: app).waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertFalse(app.searchFields.firstMatch.exists, app.debugDescription)
        XCTAssertTrue(row("無", in: app).exists, app.debugDescription)
    }

    func testFilterMenuSaysWhatIsChosen() throws {
        let app = try start("menu", of: "FilterBar")
        let menu = app.buttons["地點"].firstMatch, long = app.switches["一週以上"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        XCTAssertTrue(menu.staticTexts["地點"].exists, "Its name, while nothing is chosen")
        menu.tap()
        let choice = app.buttons["攝影棚"].firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 5))
        choice.tap()
        XCTAssertTrue(menu.staticTexts["攝影棚"].waitForExistence(timeout: 5), "The choice stands in place of the name")
        long.tap()
        XCTAssertTrue(becomesTrue { long.value as? String == "1" })
        menu.tap()
        app.buttons["任何"].firstMatch.tap()
        XCTAssertTrue(menu.staticTexts["地點"].waitForExistence(timeout: 5), "Its name again")
        long.tap()
        XCTAssertTrue(becomesTrue { long.value as? String == "0" })
    }

    func testFilterMenuStaysOpenForSeveralChoices() throws {
        let app = try start("several", of: "FilterBar")
        let menu = app.buttons["地點"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        menu.tap()
        for choice in ["東館櫃台", "攝影棚"] {
            XCTAssertTrue(app.buttons[choice].firstMatch.waitForExistence(timeout: 5), "It is closed before 「\(choice)」")
            app.buttons[choice].firstMatch.tap()
            pause(2)
        }
        app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
        XCTAssertTrue(menu.staticTexts["2個地點"].waitForExistence(timeout: 5), app.debugDescription)
    }

    /// Nothing is kept at that desk. The page says so, and offers the way back.
    func testFilterThatFindsNothingSaysSo() throws {
        let app = try start("several", of: "FilterBar")
        let menu = app.buttons["地點"].firstMatch, desk = app.buttons["西館櫃台"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        menu.tap()
        XCTAssertTrue(desk.waitForExistence(timeout: 5), app.debugDescription)
        desk.tap()
        app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
        XCTAssertTrue(app.staticTexts["沒有符合的器材"].waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["移除過濾條件"].firstMatch.tap()
        XCTAssertTrue(app.row(beginningWith: "投影機").waitForExistence(timeout: 5), app.debugDescription)
    }

    func testFiltersStayWhileTheListScrolls() throws {
        let app = try start("scrolled", of: "FilterBar")
        let menu = app.buttons["借用人"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        let place = menu.frame
        app.window.swipeDown()
        app.window.swipeUp()
        app.window.swipeUp()
        XCTAssertEqual(menu.frame, place)
        // A row behind the filters does not get the touch.
        menu.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["任何"].firstMatch.waitForExistence(timeout: 5), app.debugDescription)
    }

    /// The one with only a symbol is as high as those with words, and round.
    func testFiltersAreAsHighAsEachOther() throws {
        try skipUnlessWanted("filterbar-editor", in: "FilterBar")
        let recorder = try ScreenRecorder("filterbar-editor-test", scene: "FilterBar/editor"), app = recorder.app
        let all = ["過濾條件", "可借用", "地點", "一週以上"].map { app.descendants(matching: .any)[$0].firstMatch }
        for look in [ScreenRecorder.Look.largest, .standard] {
            try recorder.restart(look)
            XCTAssertTrue(all[0].waitForExistence(timeout: 10), app.debugDescription)
            for one in all.dropFirst() {
                XCTAssertEqual(all[0].frame.height, one.frame.height, accuracy: 0.4, "\(one.label), \(look)")
                XCTAssertEqual(all[0].frame.midY, one.frame.midY, accuracy: 0.4, "\(one.label), \(look)")
            }
            XCTAssertEqual(all[0].frame.width, all[0].frame.height, accuracy: 0.4, "\(look)")
        }
        all[0].tap()
        let page = app.navigationBars["過濾"]
        XCTAssertTrue(page.waitForExistence(timeout: 5), "A tap opens the page")
        page.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(page.waitForNonExistence(timeout: 5))
        XCTAssertFalse(becomesTrue { all[0].value as? String == "1" }, "Nothing was chosen there")
    }

    /// A field gets a card, a rule is filled in on its page, and only two fields can be combined. The switch turns all
    /// of them off, and a swipe takes a rule away, the last one with its card.
    func testConditionsArePutTogether() throws {
        let app = try start("empty", of: "FilterEditor")
        let add = app.buttons["加入過濾條件"].firstMatch, all = app.switches["過濾清單"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        XCTAssertFalse(all.exists, "Nothing to turn off")
        add.tap()
        app.buttons["狀態"].firstMatch.tap()
        let repair = app.staticTexts["維修中"].firstMatch
        XCTAssertTrue(repair.waitForExistence(timeout: 5), "The page of the new rule opens at once")
        repair.tap()
        app.button(beginningWith: "規則").tap()
        app.buttons["隱藏"].firstMatch.tap()
        app.navigationBars["狀態"].buttons.firstMatch.tap()
        let rule = app.row("隱藏：「維修中」")
        XCTAssertTrue(rule.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(all.exists)
        XCTAssertTrue(app.buttons["加入規則"].firstMatch.exists)
        let edit = app.buttons["編輯"].firstMatch.frame
        XCTAssertTrue(edit.width > 43.9 && edit.height > 43.9, "「編輯」 is too small for a finger: \(edit)")
        let match = app.button(beginningWith: "符合")
        XCTAssertFalse(match.exists, "One field")
        add.tap()
        app.buttons["有說明書"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["有說明書"].waitForExistence(timeout: 5))
        app.navigationBars["有說明書"].buttons.firstMatch.tap()
        XCTAssertTrue(match.waitForExistence(timeout: 5), "Two fields")
        delete(rule, in: app)
        XCTAssertTrue(match.waitForNonExistence(timeout: 5), "One field again")
        XCTAssertFalse(app.staticTexts["狀態"].firstMatch.exists, "The card goes with its last rule")
        XCTAssertTrue(all.exists)
    }

    /// A value that is gone still filters, so the rule says it until people choose again. A rule whose field is gone
    /// filters nothing and takes no place.
    func testRowSaysWhatIsGone() throws {
        let app = try start("gone", of: "FilterEditor")
        let place = app.row("顯示：「攝影棚」、1個已經不在的項目")
        XCTAssertTrue(place.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(app.row("顯示：1個已經不在的項目").exists, app.debugDescription)
        XCTAssertTrue(app.buttons["加入過濾條件"].firstMatch.isEnabled, "Two of three rules")
        place.tap()
        let library = row("圖書室", in: app)
        XCTAssertTrue(library.waitForExistence(timeout: 5))
        library.tap()
        app.navigationBars["地點"].buttons.firstMatch.tap()
        // In the order of the list, not of the taps.
        XCTAssertTrue(app.row("顯示：「圖書室」、「攝影棚」").waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(place.exists)
    }

    /// Two rules of one field are not both needed, whatever stands beside 「符合」. The card says so while it has two.
    func testOneOfSeveralRulesIsEnough() throws {
        let app = try start("values", of: "FilterEditor")
        let words = app.staticTexts.matching(NSPredicate(format: "label == %@", "符合其中一條規則即可。"))
        XCTAssertTrue(words.firstMatch.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertEqual(words.count, 1, "Only 「名稱」 has more than one rule")
        delete(app.row("包含「架」"), in: app, by: { $0.press(forDuration: 1) })
        XCTAssertTrue(words.firstMatch.waitForNonExistence(timeout: 5), "One rule is left")
    }

    /// With three of three rules nothing can be added. One less, and it can. A line always says how many there can be.
    func testNoMoreRulesThanTheLimit() throws {
        let app = try start("limit", of: "FilterEditor")
        let adding = ["加入規則", "加入過濾條件"].map { app.buttons[$0].firstMatch }
        let most = app.staticTexts["最多3條規則。"].firstMatch
        XCTAssertTrue(most.waitForExistence(timeout: 10), app.debugDescription)
        for one in adding { XCTAssertFalse(one.isEnabled, one.label) }
        let minus = app.images.matching(NSPredicate(format: "identifier == %@", "minus.circle.fill")).firstMatch
        delete(minus, in: app) {
            app.buttons["編輯"].firstMatch.tap()
            $0.tap()
        }
        for one in adding { XCTAssertTrue(becomesTrue { one.isEnabled }, one.label) }
        XCTAssertTrue(most.exists)
    }

    /// A tap opens the page and changes nothing. Only the conditions there do.
    func testFilterButtonStaysAsItIs() throws {
        try skipUnlessWanted("filtereditor-button", in: "FilterEditor")
        let recorder = try ScreenRecorder("filtereditor-button-test", scene: "FilterEditor/button")
        let app = recorder.app
        let button = app.navigationBars["器材"].buttons["過濾條件"].firstMatch, page = app.navigationBars["過濾"]
        XCTAssertTrue(button.waitForExistence(timeout: 10), app.debugDescription)
        XCTAssertTrue(button.isSelected, app.debugDescription)
        button.tap()
        XCTAssertTrue(page.waitForExistence(timeout: 5), "A tap opens the page")
        page.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(page.waitForNonExistence(timeout: 5))
        XCTAssertTrue(becomesTrue { button.isSelected }, "Its condition is still on")
        try recorder.shoot("closed")
        button.tap()
        let all = app.switches["過濾清單"].firstMatch
        XCTAssertTrue(all.waitForExistence(timeout: 5))
        // The middle of the row is no part of the switch.
        all.switches.firstMatch.tap()
        page.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(page.waitForNonExistence(timeout: 5))
        XCTAssertTrue(becomesTrue { !button.isSelected }, "The conditions are turned off")
        try recorder.shoot("off")
        button.tap()
        XCTAssertTrue(page.waitForExistence(timeout: 5))
        page.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(page.waitForNonExistence(timeout: 5))
        XCTAssertFalse(becomesTrue { button.isSelected }, "Still nothing")
        try recorder.shoot("off-closed")
        try recorder.finish()
    }

    /// The days of a filter are counted from the same day as the ones on the page: the projector comes back in two.
    func testFilterCountsFromTheDayOfThePage() throws {
        let app = try start("button", of: "FilterEditor")
        let button = app.navigationBars["器材"].buttons["過濾條件"].firstMatch, page = app.navigationBars["過濾"]
        XCTAssertTrue(button.waitForExistence(timeout: 10), app.debugDescription)
        button.tap()
        let rule = app.row("顯示：「可借用」")
        XCTAssertTrue(rule.waitForExistence(timeout: 5), app.debugDescription)
        delete(rule, in: app)
        XCTAssertTrue(rule.waitForNonExistence(timeout: 5), app.debugDescription)
        app.buttons["加入過濾條件"].firstMatch.tap()
        app.buttons["歸還日"].firstMatch.tap()
        let bar = app.navigationBars["歸還日"], days = app.buttons["相對範圍"].firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5), app.debugDescription)
        app.cells.buttons.matching(NSPredicate(format: "label BEGINSWITH '歸還日'")).firstMatch.tap()
        XCTAssertTrue(days.waitForExistence(timeout: 5), app.debugDescription)
        days.tap()
        XCTAssertTrue(app.button(beginningWith: "範圍").waitForExistence(timeout: 5), app.debugDescription)
        bar.buttons.firstMatch.tap()
        XCTAssertTrue(page.waitForExistence(timeout: 5), app.debugDescription)
        page.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(page.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.row(beginningWith: "投影機").waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(app.row(beginningWith: "三腳架").exists, "Nobody has it")
    }

    /// The page of the new rule comes with the first tap. The second one adds no other.
    func testTwoTapsAddOneRule() throws {
        let app = try start("typing", of: "FilterEditor")
        let add = app.buttons["加入規則"].firstMatch, bar = app.navigationBars["過濾"]
        XCTAssertTrue(add.waitForExistence(timeout: 10), app.debugDescription)
        let rules = app.images.matching(NSPredicate(format: "identifier == %@", "minus.circle.fill"))
        add.doubleTap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 5), "No page opens")
        app.navigationBars.firstMatch.buttons.firstMatch.tap()
        XCTAssertTrue(add.waitForExistence(timeout: 5), app.debugDescription)
        app.buttons["編輯"].firstMatch.tap()
        XCTAssertTrue(rules.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertEqual(rules.count, 2, app.debugDescription)
    }

    /// A swipe, a long press and the minus of 編輯 all delete, and a test uses each of them. A long swipe deletes at once.
    private func delete(
        _ rule: XCUIElement, in app: XCUIApplication, by way: (XCUIElement) -> Void = { $0.swipeLeft() }
    ) {
        way(rule)
        let button = app.buttons["刪除"].firstMatch
        if button.waitForExistence(timeout: 2) { button.tap() }
    }

    /// A person in the form. VoiceOver reads the minus and the name as one.
    private func helper(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label ENDSWITH %@", name)).firstMatch
    }

    private func start(_ example: String, of component: String, devices: [String]? = nil) throws -> XCUIApplication {
        let name = "\(component.lowercased())-\(example)"
        try skipUnlessWanted(name, in: component, devices: devices)
        return try ScreenRecorder("\(name)-test", scene: "\(component)/\(example)").app
    }

    /// Opens the search and writes into it once the keyboard is there: what is typed before that ends the test.
    private func search(_ words: String, in app: XCUIApplication) {
        app.search.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 20), app.debugDescription)
        app.searchFields.onTop.typeText(words)
    }

    /// The row, whether it can be chosen or not.
    private func choice(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.cells.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    private func row(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.cells.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }
}
