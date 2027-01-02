import SpecRecorderTesting
import XCTest

/// A page with something of its own at the bottom, in an app with tabs: TabBar.spec.md.
@MainActor
final class TabsAtBottomTests: XCTestCase {
    /// An open iPhone Duo that is held upright is as wide as an iPad, and has the tabs at the bottom all the same.
    func testFieldTakesThePlaceOfTheTabs() throws {
        continueAfterFailure = false
        let name = "layout-field-in-tabs"
        try skipUnlessWanted(name, in: "Layout", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("\(name)-upright", scene: "Layout/field-in-tabs")
        let app = recorder.app
        let photo = app.buttons["加入照片"].firstMatch
        let other = app.buttons["課程"].firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 20), app.debugDescription)
        XCTAssertTrue(other.exists && other.isHittable, "At the side the tabs stay")
        try recorder.turn(isWide: false)
        XCTAssertTrue(photo.waitForExistence(timeout: 10) && photo.isHittable, "The field is not there")
        XCTAssertFalse(other.exists && other.isHittable, "The tabs stand below the field")
        try recorder.shoot("field")
        // On the page before they are back.
        app.back.tap()
        XCTAssertTrue(other.waitForExistence(timeout: 10) && other.isHittable, "The tabs do not come back")
        try recorder.shoot("list")
        try recorder.finish()
    }

    /// The words above the tabs grow with every size up to the largest that is no accessibility size, and iOS keeps its
    /// row as high as it was: does all of them fit? They may not end before, because iOS shows them large to somebody who
    /// holds them only from the next size on: "it's only enabled for the Accessibility text sizes",
    /// https://developer.apple.com/videos/play/wwdc2019/261/
    func testWordsOfAccessoryGrow() throws {
        continueAfterFailure = true
        let name = "tabbar-accessory-sizes"
        try skipUnlessWanted(name, in: "TabBar")
        let recorder = try ScreenRecorder("\(name)-measured", scene: "TabBar/accessory-sizes"), app = recorder.app
        let next = app.buttons["下一個字級"].firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 20), app.debugDescription)
        var last = CGSize.zero
        for size in ["large", "xLarge", "xxLarge", "xxxLarge", "accessibility1"] {
            let (words, row) = try accessory(in: app)
            print("ACCESSORY \(size): words \(words), row \(row)")
            assertFits(words, in: row, size)
            if size == "accessibility1" {
                XCTAssertEqual(words.height, last.height, accuracy: 0.5, "\(size): larger words have no place")
            } else {
                XCTAssertGreaterThan(words.height, last.height + 0.5, "\(size): the words are no larger")
                // Words that iOS cuts short are no wider.
                XCTAssertGreaterThan(words.width, last.width + 0.5, "\(size): the words are no wider")
            }
            last = words.size
            if size != "accessibility1" { next.tap() }
        }
        // Scrolled, the tabs become small and the row stands between them.
        app.window.swipeUp()
        let (words, row) = try accessory(in: app)
        print("ACCESSORY scrolled: words \(words), row \(row)")
        assertFits(words, in: row, "scrolled")
        // With the largest text, the page that shows what is broken in iOS has the same words with the same limit.
        try recorder.restart(.largest, scene: "IOSFaults/tab-accessory-ours")
        let (same, _) = try accessory(in: app)
        XCTAssertEqual(same.height, last.height, accuracy: 0.5, "iosfaults-tab-accessory-ours")
    }

    /// Where the words of the audio guide stand, and the row that iOS draws around them.
    private func accessory(in app: XCUIApplication) throws -> (words: CGRect, row: CGRect) {
        let guide = "語音導覽：認識月球"
        XCTAssertTrue(app.staticTexts[guide].firstMatch.waitForExistence(timeout: 20), app.debugDescription)
        let isGuide = { (one: any XCUIElementSnapshot) in one.elementType == .staticText && one.label == guide }
        let row = try XCTUnwrap(app.standing().first { $0.children.contains(where: isGuide) }, app.debugDescription)
        return (try XCTUnwrap(row.children.first(where: isGuide)).frame, row.frame)
    }

    private func assertFits(_ words: CGRect, in row: CGRect, _ size: String) {
        XCTAssertGreaterThanOrEqual(words.minY, row.minY, "\(size): cut off above")
        XCTAssertLessThanOrEqual(words.maxY, row.maxY, "\(size): cut off below")
    }
}
