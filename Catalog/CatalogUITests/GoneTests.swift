import SpecRecorderTesting
import XCTest

/// TRIAL: several rows at once with the keyboard, and two columns in which people choose several rows.
@MainActor
final class GoneTests: XCTestCase {
    func testKeyboard() throws {
        try skipUnlessWanted("keyboard-ways", in: "none", devices: ["ipad"], iphone: false)
        let recorder = try ScreenRecorder("keyboard-ways", scene: "List/reports"), app = recorder.app
        for way in ["plain", "keep"] {
            for acts in ["tap", "click"] {
                app.terminate()
                app.launchEnvironment["WAY"] = way
                try recorder.restart()
                let opened = app.row("大門關不緊"), row = app.row("水管漏水"), last = app.row("冷氣在滴水")
                guard opened.waitForExistence(timeout: 20) else { print("TRIAL keyboard \(way): no list"); continue }
                opened.tap()
                pause(1)
                func say(_ moment: String) {
                    pause(1.5)
                    let bars = app.navigationBars.allElementsBoundByIndex.map(\.identifier)
                    print("TRIAL keyboard \(way) \(acts) \(moment): \(bars), done \(app.buttons["完成"].firstMatch.exists)")
                    try? recorder.shoot("\(way)-\(acts)-\(moment)")
                }
                func add(_ element: XCUIElement) {
                    XCUIElement.perform(withKeyModifiers: .command) { if acts == "tap" { element.tap() } else { element.click() } }
                }
                add(row)
                say("1-second")
                add(last)
                say("2-third")
                last.tap()
                say("3-one-less")
            }
        }
    }

    func testTwoColumns() throws {
        try skipUnlessWanted("two-columns", in: "none", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("two-columns", scene: "List/reports"), app = recorder.app
        for taps in [true, false] {
            app.terminate()
            app.launchEnvironment["WAY"] = "two"
            try recorder.restart()
            let opened = app.row("大門關不緊"), row = app.row("水管漏水"), last = app.row("冷氣在滴水")
            guard opened.waitForExistence(timeout: 20) else { print("TRIAL two \(taps): no list"); continue }
            func say(_ moment: String) {
                pause(1.5)
                let bars = app.navigationBars.allElementsBoundByIndex.map(\.identifier)
                let page = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '開著的是'")).firstMatch
                print("TRIAL two \(taps) \(moment): \(bars), list \(row.exists && row.isHittable), page \(page.exists && page.isHittable)")
                try? recorder.shoot("\(taps)-\(moment)")
            }
            if taps { opened.tap() }
            pause(1)
            app.buttons["編輯"].firstMatch.tap()
            for one in [row, last] { one.tap() }
            say("1-chosen")
            try recorder.turnHinge(to: 0)
            say("2-folded")
            if !row.exists || !row.isHittable { app.back.tap() }
            say("3-list")
            row.tap()
            say("4-one-less")
            last.tap()
            say("5-none")
            for one in [row, last] { one.tap() }
            say("6-both-again")
            try recorder.turnHinge(to: 180)
            say("7-opened")
            app.buttons["完成"].firstMatch.tap()
            say("8-done")
        }
    }
}
