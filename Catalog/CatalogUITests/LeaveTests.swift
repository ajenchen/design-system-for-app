import SpecRecorderTesting
import XCTest

/// TRIAL: on a folded iPhone Duo somebody deletes the page that lies on the list while they choose rows. Which way shows the list?
@MainActor
final class LeaveTests: XCTestCase {
    func testLeave() throws {
        try skipUnlessWanted("leave", in: "none", devices: ["duo"], iphone: false)
        continueAfterFailure = true
        let recorder = try ScreenRecorder("leave", scene: "List/reports"), app = recorder.app
        let arguments = app.launchArguments
        for way in [0, 5, 2, 1, 4, 3, 6, 7] {
            for (moment, chooses, folds) in [("small", true, true), ("large", true, false), ("plain", false, true)] {
                if moment == "plain", way != 0, way != 5 { continue }
                let name = "way \(way) \(moment)"
                try recorder.turnHinge(to: 180)
                app.terminate()
                app.launchArguments = arguments + ["-way", "\(way)"]
                try recorder.restart()
                let opened = app.row("大門關不緊"), row = app.row("水管漏水"), other = app.row("樓梯的燈一直閃")
                func say(_ step: String) {
                    pause(1)
                    let bars = app.navigationBars.allElementsBoundByIndex.map(\.identifier)
                    let log = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'log '")).firstMatch
                    let sees = row.exists && row.isHittable, isEmpty = app.staticTexts["未選取通報"].exists
                    print("TRIAL \(name) \(step): list \(sees), empty page \(isEmpty), \(bars), \(log.exists ? log.label : "no log")")
                    try? recorder.shoot("\(way)-\(moment)-\(step)")
                }
                guard opened.waitForExistence(timeout: 20) else { print("TRIAL \(name): no list"); continue }
                opened.tap()
                pause(1)
                if chooses {
                    app.buttons["編輯"].firstMatch.tap()
                    row.tap()
                    pause(1)
                }
                if folds { try recorder.turnHinge(to: 0) }
                let delete = app.buttons.matching(identifier: "刪除通報")
                guard becomesTrue(every: 0.5, { delete.firstMatch.exists && delete.firstMatch.isHittable }) else {
                    say("no-button")
                    continue
                }
                delete.firstMatch.tap()
                _ = app.staticTexts["要刪除這筆通報嗎？"].waitForExistence(timeout: 5)
                delete.onTop.tap()
                if !folds {
                    pause(1.5)
                    try recorder.turnHinge(to: 0)
                }
                pause(2)
                say("1-deleted")
                if !(row.exists && row.isHittable) {
                    let back = app.buttons["BackButton"].firstMatch
                    if back.exists { back.tap() }
                    say("1b-back")
                }
                guard chooses, row.exists, row.isHittable else { continue }
                row.tap()
                say("2-taken-back")
                row.tap()
                say("3-chosen")
                other.tap()
                say("4-two")
                let done = app.buttons["完成"].firstMatch
                if done.exists { done.tap() }
                say("5-done")
                if row.exists, row.isHittable { row.tap() }
                say("6-opened")
            }
        }
    }
}
