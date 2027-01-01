import SpecRecorderTesting
import XCTest

/// Only on a Mac, never pushed. It fails on nothing and prints one line for each way.
@MainActor
final class TrialPlaceTests: XCTestCase {
    func testWhereANameStands() throws {
        continueAfterFailure = true
        let isWanted = try ScreenRecorder.isWanted("itemheader-trial", in: "ItemHeader", devices: ["ipad", "duo"])
        try XCTSkipUnless(isWanted, "This run does not record it")
        let words = "週三傍晚借的投影機少了一條電源線，麻煩先不要借給別人，等找到了再通知大家一起來拿。"
        for way in ["title", "envs", "envsection", "inset", "insetsection", "envlist", "bottom0", "footer"] {
            let recorder = try ScreenRecorder("itemheader-trial-\(way)", scene: "ItemHeader/trial-\(way)")
            let app = recorder.app
            let types = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
            let name = app.descendants(matching: .any)
                .matching(NSPredicate(format: "elementType IN %@", types)).firstMatch
            guard name.waitForExistence(timeout: 20) else {
                XCTFail("\(way): no name: \(app.debugDescription)")
                continue
            }
            let bar = app.navigationBars.firstMatch
            let edge = bar.exists ? bar.frame.maxY : 0
            let card = app.cells.containing(.staticText, identifier: "集合地點").firstMatch.frame
            let (top, below) = (name.frame.minY - edge, card.minY - name.frame.maxY)
            print("TRIAL \(way): \(top) below the bar, card \(below) below, name \(name.frame), card \(card)")
            try recorder.shoot("place")
            guard ["title", "footer", "envs"].contains(way) else { continue }
            name.tap()
            app.typeText(words)
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
            let kept = (name.value as? String ?? "").filter { words.contains($0) }.count
            print("TRIAL \(way): kept \(kept) of \(words.count), keyboard \(app.keyboards.firstMatch.exists)")
        }
    }
    func testLinesAfterFolding() throws {
        continueAfterFailure = true
        let isWanted = try ScreenRecorder.isWanted("itemheader-trial", in: "ItemHeader", devices: ["duo"], iphone: false)
        try XCTSkipUnless(isWanted, "This run does not record it")
        for way in ["name", "name-fixed", "name-head", "name-fixed-head", "name-long", "name-fixed-head-long"] {
            let recorder = try ScreenRecorder("itemheader-trial-\(way)", scene: "ItemHeader/trial-\(way)")
            let types = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
            let name = recorder.app.descendants(matching: .any)
                .matching(NSPredicate(format: "label == %@ AND elementType IN %@", "標題", types)).firstMatch
            XCTAssertTrue(name.waitForExistence(timeout: 20), recorder.app.debugDescription)
            if !way.hasSuffix("long") { name.write("和堆肥工作坊，帶一盆自己種的香草回家", at: CGVector(dx: 0.97, dy: 0.97)) }
            let open = name.frame
            try recorder.turnHinge(to: 0)
            let folded = name.frame
            try recorder.turnHinge(to: 180)
            let again = name.frame
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 2))
            print("TRIAL \(way): open \(open), folded \(folded), open again \(again), later \(name.frame)")
        }
    }
    func testOften() throws {
        continueAfterFailure = true
        for (name, scene) in [("itemheader-often-plain", "IOSFaults/writing-in-title"), ("itemheader-often-nobar", "ItemHeader/trial-nobar")] {
            guard try ScreenRecorder.isWanted(name) else { continue }
            let lost = try ScreenRecorder(name, scene: scene).timesWithoutKeyboard(of: 20)
            print("TRIAL often \(name): lost in \(lost.count) of 20: \(lost)")
        }
    }
    func testWhereRowsEnd() throws {
        continueAfterFailure = true
        let isWanted = try ScreenRecorder.isWanted("itemheader-rows", in: "ItemHeader", devices: ["duo", "duo-folded"], iphone: false)
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("itemheader-trial-rows", scene: "ItemHeader/trial-rows")
        XCTAssertTrue(recorder.app.buttons["plain 1"].waitForExistence(timeout: 20))
        for way in ["plain", "pixel", "clipped", "beside", "safe"] {
            let rows = recorder.app.scrollViews.containing(NSPredicate(format: "label == %@", "\(way) 1"))
            print("TRIAL rows \(way): \(rows.allElementsBoundByIndex.map { $0.frame })")
        }
        try recorder.shoot("rows")
        let filters = try ScreenRecorder("itemheader-trial-filters", scene: "FilterBar/editor"), app = filters.app
        defer { XCUIDevice.shared.orientation = .portrait }
        let turns: [(String, UIDeviceOrientation)] = [
            ("upright", .portrait), ("left", .landscapeLeft), ("right", .landscapeRight), ("down", .portraitUpsideDown),
        ]
        for (name, orientation) in turns {
            XCUIDevice.shared.orientation = orientation
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 4))
            let rows = app.scrollViews.containing(NSPredicate(format: "label == %@", "可借用"))
            let places = rows.allElementsBoundByIndex.map { $0.frame }
            print("TRIAL turned \(name): window \(app.windows.firstMatch.frame), rows \(places), card \(app.cells.firstMatch.frame)")
            try filters.shoot("turned-\(name)")
        }
    }
}
