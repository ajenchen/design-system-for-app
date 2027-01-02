import SpecRecorderTesting
import XCTest

/// TRIAL: a page on a small display that has lost what it shows goes back to the list by itself, and nothing else does.
@MainActor
final class EmptyPageTests: XCTestCase {
    private var app: XCUIApplication!
    private var recorder: ScreenRecorder!

    func testEmptyPageGoes() throws {
        try skipUnlessWanted("empty-page", in: "none", devices: ["duo"])
        continueAfterFailure = true
        recorder = try ScreenRecorder("empty-page", scene: "List/reports")
        app = recorder.app
        let arguments = app.launchArguments, isDuo = ProcessInfo.processInfo.environment["RECORDING_DEVICE"]?.hasPrefix("duo") == true
        let duo = ["small", "none", "large", "large-by-itself", "plain-large", "plain-small", "back", "vanish", "vanish-choosing"]
        for way in isDuo ? [5, 6, 9, 8] : [5, 9, 8, 0] {
            for moment in isDuo ? duo : ["back", "plain-small", "vanish"] {
                if way == 6, !moment.hasPrefix("large") { continue }
                app.terminate()
                app.launchArguments = arguments + ["-way", "\(way)"]
                if isDuo { try recorder.turnHinge(to: 180) }
                try recorder.restart()
                try walk(moment, way: way, isDuo: isDuo)
            }
        }
    }

    private func say(_ name: String) {
        pause(1)
        let bars = app.navigationBars.allElementsBoundByIndex.map(\.identifier)
        let log = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'log '")).firstMatch
        let row = app.row("水管漏水"), sees = row.exists && row.isHittable
        let isEmpty = app.staticTexts["未選取通報"].exists, groups = app.staticTexts["已處理"].exists && !sees
        print("TRIAL \(name): list \(sees), empty page \(isEmpty), groups \(groups), \(bars), \(log.exists ? log.label : "no log")")
        try? recorder.shoot(name.replacing(" ", with: "-"))
    }

    private func walk(_ moment: String, way: Int, isDuo: Bool) throws {
        let name = "way\(way) \(moment)", opened = app.row("大門關不緊"), row = app.row("水管漏水"), other = app.row("樓梯的燈一直閃")
        let chooses = ["small", "none", "large", "large-by-itself", "vanish-choosing"].contains(moment)
        guard opened.waitForExistence(timeout: 20) else { return print("TRIAL \(name): no list") }
        if moment != "large-by-itself" { opened.tap() }
        pause(1)
        if chooses {
            app.buttons["編輯"].firstMatch.tap()
            if moment != "none" { row.tap() }
            pause(1)
        }
        let isLarge = moment.contains("large")
        if isDuo, !isLarge { try recorder.turnHinge(to: 0) }
        if moment == "back" {
            say(name + " 0-page")
            app.back.tap()
            say(name + " 1-back")
            if other.exists, other.isHittable { other.tap() }
            say(name + " 2-opened")
            app.back.tap()
            return say(name + " 3-back")
        }
        if moment.hasPrefix("vanish") {
            app.buttons["TRIAL"].firstMatch.tap()
        } else {
            let delete = app.buttons.matching(identifier: "刪除通報")
            guard becomesTrue(every: 0.5, { delete.firstMatch.exists && delete.firstMatch.isHittable }) else { return say(name + " no-button") }
            delete.firstMatch.tap()
            _ = app.staticTexts["要刪除這筆通報嗎？"].waitForExistence(timeout: 5)
            delete.onTop.tap()
        }
        if isDuo, isLarge {
            pause(1.5)
            try recorder.turnHinge(to: 0)
        }
        pause(1.5)
        say(name + " 1-gone")
        if !(row.exists && row.isHittable) {
            let back = app.buttons["BackButton"].firstMatch
            if back.exists { back.tap() }
            say(name + " 1b-back")
        }
        guard row.exists, row.isHittable else { return }
        row.tap()
        say(name + " 2-tap")
        if chooses {
            row.tap()
            say(name + " 3-tap")
            row.tap()
            say(name + " 4-tap")
            let done = app.buttons["完成"].firstMatch
            if done.exists { done.tap() }
            pause(1)
            other.tap()
            say(name + " 5-opened")
        }
        if moment == "vanish-choosing" {
            try recorder.turnHinge(to: 180)
            say(name + " 6-large")
        }
    }
}
