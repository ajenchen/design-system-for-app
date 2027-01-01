import SpecRecorderTesting
import XCTest

/// Temporary. It fails on nothing and prints lines that begin with `TRIAL`. Each half has a Mac of its own.
@MainActor
final class TrialTests: XCTestCase {
    /// How high a field is while and after the phone is folded and opened, in every way. `now` is what was there before.
    func testWaysToCountLines() throws {
        continueAfterFailure = true
        let isWanted = try ScreenRecorder.isWanted("itemheader-trial-fold", devices: ["duo"], iphone: false)
        try XCTSkipUnless(isWanted, "This run does not record it")
        // No picture is taken, and record.sh wants to read this.
        print("recorded itemheader-trial-fold-duo (only numbers)")
        let recorder = try ScreenRecorder("itemheader-trial-fold", scene: "ItemHeader/thing"), app = recorder.app
        let words = "和堆肥工作坊，帶一盆自己種的香草回家，下雨就改在木工坊做木箱。"
        for way in ["now", "later", "quiet", "still", "bare", "alone"] {
            for (page, name) in [("TextEditor", "給櫃台的備註"), ("Comment", "帶延長線，兩條。")] {
                let title = "\(way) \(page)"
                try recorder.restart(scene: "\(page)/trial-\(way)")
                let types = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
                let field = app.descendants(matching: .any).matching(
                    NSPredicate(format: "elementType IN %@ AND (label == %@ OR value BEGINSWITH %@)", types, name, name)
                ).firstMatch
                guard field.waitForExistence(timeout: 20) else {
                    print("TRIAL \(title): no field \(app.debugDescription)")
                    continue
                }
                func watch(_ moment: String, for seconds: TimeInterval) -> CGFloat {
                    let start = Date.now
                    var last = CGRect.zero
                    while Date.now < start + seconds {
                        let now = field.exists ? field.frame : .zero
                        let after = (Date.now.timeIntervalSince(start) * 100).rounded() / 100
                        if now != last { print("TRIAL \(title), \(moment) +\(after): \(now)") }
                        last = now
                        pause(0.1)
                    }
                    return last.height
                }
                field.write(words, at: CGVector(dx: 0.97, dy: 0.97))
                let open = watch("open at first", for: 1.5)
                tellTrial(title, in: app)
                try recorder.turnHinge(to: 0)
                let folded = watch("folded", for: 2)
                try recorder.turnHinge(to: 180)
                let again = watch("open again", for: 3)
                let isWriting = app.keyboards.firstMatch.exists
                tellTrial(title, in: app)
                let verdict = abs(again - open) <= 1 ? "RIGHT" : "WRONG"
                print("TRIAL \(title) \(verdict): \(open), folded \(folded), again \(again), keyboard \(isWriting)")
                if isWriting { app.typeText("好") }
                let later = watch("written", for: 1), value = field.value as? String ?? "gone"
                print("TRIAL \(title), one letter later \(later): \(value.suffix(4))")
            }
        }
    }

    /// Who moves the list when the bar goes: the finger, the list by itself, or iOS that leaves room for the bar.
    func testWhoMovesTheList() throws {
        continueAfterFailure = true
        let isWanted = try ScreenRecorder.isWanted("itemheader-thing", devices: ["duo"], iphone: false)
        try XCTSkipUnless(isWanted, "This run does not record it")
        let recorder = try ScreenRecorder("itemheader-trial-finger", scene: "ItemHeader/thing"), app = recorder.app
        let rests: [TimeInterval] = [0.3, 1, 0.3]
        let pages: [(String, TimeInterval)] = ["ours", "ios", "page"].flatMap { page in rests.map { (page, $0) } }
        for (number, (page, rest)) in pages.enumerated() {
            let title = "\(page) \(number) rests \(rest)"
            try recorder.restart(scene: "ItemHeader/trial-\(page)")
            let row = app.staticTexts["集合地點"].firstMatch, bar = app.navigationBars.firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 20))
            pause(1)
            tellTrial(title, in: app)
            let finger = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
            for distance in [-30, -30, -30, -30, 30, 30] as [CGFloat] {
                let end = finger.withOffset(CGVector(dx: 0, dy: distance))
                finger.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: rest)
                pause(0.5)
                let names = app.navigationBars.staticTexts.allElementsBoundByIndex.map(\.frame)
                let place = bar.exists ? bar.frame : .zero
                print("TRIAL \(title) \(distance): row \(row.frame.minY), bar \(place), names \(names)")
                tellTrial(title, in: app)
            }
        }
    }

    /// What iOS tells of the name in the bar, and whether the bar stays: with an empty place (`page`), without a title
    /// (`removed`), and with both.
    func testWhatTheBarTells() throws {
        continueAfterFailure = true
        let isWanted = try ScreenRecorder.isWanted("itemheader-trial-name", devices: ["ipad", "duo"])
        try XCTSkipUnless(isWanted, "This run does not record it")
        print("recorded itemheader-trial-name (only numbers)")
        let recorder = try ScreenRecorder("itemheader-trial-name", scene: "ItemHeader/thing"), app = recorder.app
        for page in ["page", "removed", "both"] {
            try recorder.restart(scene: "ItemHeader/trial-\(page)")
            let row = app.staticTexts["集合地點"].firstMatch, bar = app.navigationBars.firstMatch
            func tell(_ moment: String) {
                pause(1.5)
                let names = app.navigationBars.staticTexts.allElementsBoundByIndex.map { "\($0.label) \($0.frame)" }
                let place = row.exists ? row.frame.minY : -1
                print("TRIAL name \(page), \(moment): bar \(bar.exists ? bar.frame : .zero), row \(place), names \(names)")
            }
            XCTAssertTrue(row.waitForExistence(timeout: 20))
            tell("at rest")
            app.window.swipeUp(velocity: .fast)
            tell("scrolled")
            let finger = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.4))
            let end = finger.withOffset(CGVector(dx: 0, dy: 60))
            finger.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 1)
            tell("a little back")
            app.window.swipeDown(velocity: .fast)
            app.window.swipeDown(velocity: .fast)
            tell("at the top again")
        }
    }

    private func tellTrial(_ title: String, in app: XCUIApplication) {
        let button = app.buttons["trial"].firstMatch
        guard button.exists, button.isHittable else { return print("TRIAL \(title): no button") }
        button.tap()
        for line in (button.value as? String ?? "").components(separatedBy: " ¦ ") { print("TRIAL \(title) | \(line)") }
    }
}
