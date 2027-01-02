import SpecRecorderTesting
import XCTest

/// What `PhotosPicker` takes from iOS, compared with iOS itself, and what `Photo` keeps in place.
@MainActor
final class NativePhotoTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    /// The place of a photo is as large while it loads as with the picture, and as large without one as when it failed.
    func testWordsBelowAPhotoStayInPlace() throws {
        try skipUnlessWanted("photo-states", in: "Photo")
        let app = try ScreenRecorder("photo-states-test", scene: "Photo/states").app
        XCTAssertTrue(app.buttons["Photo.retry"].firstMatch.waitForExistence(timeout: 20), "No photo has failed")
        XCTAssertTrue(photo("木工坊的工作桌", "正在載入照片", in: app).exists, "VoiceOver says which photo is still loading")
        for (one, beside) in [("正在載入", "照片來了"), ("沒有照片", "無法載入")] {
            let tops = [one, beside].map { app.staticTexts[$0].firstMatch.frame.minY }
            XCTAssertEqual(tops[0], tops[1], accuracy: 0.4, "\(one), \(beside)")
        }
    }

    /// A photo that failed says so and can be tried again wherever that fits, without the symbol of iOS if that has no
    /// room. With the largest text not even the words have it: a small place stays empty, but not for VoiceOver.
    func testFailedPhotoStaysEmptyWhereItsWordsDoNotFit() throws {
        try skipUnlessWanted("photo-states", in: "Photo")
        let recorder = try ScreenRecorder("photo-empty-test", scene: "Photo/states")
        let small = recorder.app.otherElements["東館的工具牆"], large = recorder.app.otherElements["屋頂菜園"]
        for place in [small, large] {
            XCTAssertTrue(place.waitForExistence(timeout: 20), "VoiceOver says which photo is missing")
            XCTAssertTrue(place.staticTexts["無法載入照片"].exists, "The words have room: \(place.debugDescription)")
            XCTAssertTrue(place.buttons["Photo.retry"].exists)
        }
        XCTAssertTrue(large.images.firstMatch.exists, "The symbol has room")
        try recorder.restart(.largest, scene: "Photo/states")
        XCTAssertTrue(photo("東館的工具牆", "無法載入照片", in: recorder.app).waitForExistence(timeout: 20))
        XCTAssertFalse(small.exists, "The words do not fit")
    }

    /// Nobody can try again where the place only stays empty. So the photo loads again when its page comes back and
    /// when it is scrolled back. `onNetworkReturn` loads it when the network is back, and has its own tests.
    func testFailedPhotoLoadsAgainWhenItComesBack() throws {
        try skipUnlessWanted("photo-states", in: "Photo")
        let recorder = try ScreenRecorder("photo-late-test", scene: "Photo/late")
        let app = recorder.app
        let names = ["東館的工具牆", "工作坊的海報"]
        let ways: [(String, () -> Void)] = [
            ("another page", {
                self.tap("下一頁", in: app)
                XCTAssertTrue(app.staticTexts["下一頁的內容"].waitForExistence(timeout: 10))
                app.navigationBars.buttons.firstMatch.tap()
            }),
            ("scrolling", {
                for _ in 0..<4 { app.window.swipeUp() }
                let first = app.images[names[0]].firstMatch
                for _ in 0..<8 where !(first.exists && first.isHittable) { app.window.swipeDown() }
            }),
        ]
        for (way, leave) in ways {
            try recorder.restart(scene: "Photo/late")
            for name in names {
                let failed = photo(name, "無法載入照片", in: app)
                XCTAssertTrue(failed.waitForExistence(timeout: 10), "\(name) does not fail: \(app.debugDescription)")
            }
            XCTAssertTrue(photo("等不到的照片", "正在載入照片", in: app).waitForExistence(timeout: 10))
            tap("連上網路", in: app)
            leave()
            for name in names {
                let failed = photo(name, "無法載入照片", in: app)
                XCTAssertTrue(failed.waitForNonExistence(timeout: 10), "\(name) is not back after \(way)")
                let isThere = app.descendants(matching: .any)[name].firstMatch.exists
                XCTAssertTrue(isThere, "\(name) is gone after \(way)")
            }
            XCTAssertTrue(photo("等不到的照片", "正在載入照片", in: app).waitForExistence(timeout: 10), "It waits no more: \(way)")
            print("LATE a file that is gone: \(photo("刪掉的照片", "無法載入照片", in: app).exists)")
            print("LATE \(way), \(app.staticTexts["iOS alone: failed"].exists ? "iOS alone does nothing" : "iOS alone too")")
        }
    }

    private func photo(_ name: String, _ state: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ AND value == %@", name, state)).firstMatch
    }

    /// Files at the top, then photos, as in Apple's picture of the menu of Notes: where the menu opens downwards, and
    /// where it opens upwards. The simulator has no Notes, and no camera.
    func testMenuHasTheOrderOfNotes() throws {
        try skipUnlessWanted("photospicker-menu", in: "PhotosPicker")
        let notes = [
            Entry(label: "附加檔案", symbol: "document"), Entry(label: "選擇照片", symbol: "photo.on.rectangle"),
        ]
        let recorder = try ScreenRecorder("photospicker-menu-test", scene: "PhotosPicker/menu")
        for scene in ["PhotosPicker/menu", "PhotosPicker/message"] {
            try recorder.restart(scene: scene)
            tap("加入照片", in: recorder.app)
            let ours = try entries(in: recorder.app)
            print("MENU \(scene) \(ours)")
            XCTAssertEqual(ours, notes, scene)
        }
    }

    /// Beside, above and below the words too, on 44 of the 52 points of the row. The menu of iOS alone answers only on
    /// them.
    func testMenuOpensFromTheWholeRow() throws {
        try skipUnlessWanted("photospicker-menu", in: "PhotosPicker")
        let recorder = try ScreenRecorder("photospicker-row-test", scene: "PhotosPicker/menu")
        for (x, y) in [(0.9, 0.5), (0.2, 0.15), (0.2, 0.85)] {
            try recorder.restart(scene: "PhotosPicker/menu")
            let row = recorder.app.cells.containing(.button, identifier: "加入照片").firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 10))
            row.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
            let choice = recorder.app.buttons["選擇照片"].firstMatch
            XCTAssertTrue(choice.waitForExistence(timeout: 10), "The row does nothing at \(x), \(y)")
        }
    }

    /// iOS says how many can be chosen, and does not take one more.
    func testPhotoPickerStopsAtTheLimit() throws {
        try skipUnlessWanted("photospicker-menu", in: "PhotosPicker")
        PhotoLibrary.fill()
        let recorder = try ScreenRecorder("photospicker-limit-test", scene: "PhotosPicker/menu")
        let app = recorder.app
        tap("加入照片", in: app)
        tap("選擇照片", in: app)
        let photos = PhotoLibrary.choices(in: app)
        XCTAssertTrue(app.staticTexts["選取最多5張照片。"].exists)
        XCTAssertGreaterThan(photos.count, 5)
        for index in 0..<6 { photos.element(boundBy: index).tap() }
        app.buttons.matching(NSPredicate(format: "label IN {'加入', 'Add', '完成', 'Done'}")).firstMatch.tap()
        let row = app.buttons["加入照片"].firstMatch
        XCTAssertTrue(row.wait(for: \.isEnabled, toEqual: false, timeout: 30), "Five are there, and it takes more")
        XCTAssertTrue(app.staticTexts["選取最多5張照片。"].exists)
    }

    private struct Entry: Equatable {
        let label: String
        let symbol: String
    }

    private func entries(in app: XCUIApplication) throws -> [Entry] {
        // A form is a collection view as well, and has the button that opened the menu.
        let menu = app.collectionViews.containing(.button, identifier: "選擇照片").firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "There is no menu")
        let rows = menu.buttons
        return rows.allElementsBoundByIndex
            .sorted { $0.frame.minY < $1.frame.minY }
            .map { Entry(label: $0.label, symbol: $0.images.firstMatch.identifier) }
    }

    private func tap(_ label: String, in app: XCUIApplication) {
        let button = app.buttons[label].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 10), "There is no button \(label)")
        button.tap()
    }
}
