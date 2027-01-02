import SpecRecorderTesting
import XCTest

/// TRIAL: what each way does when somebody who is choosing rows folds an iPhone Duo.
@MainActor
final class ChoosingWaysTests: XCTestCase {
    func testWay0() throws { try look("0") }
    func testWay1() throws { try look("1") }
    func testWay2() throws { try look("2") }
    func testWay3() throws { try look("3") }
    func testWay4() throws { try look("4") }
    func testWay5() throws { try look("5") }

    private func look(_ way: String) throws {
        try skipUnlessWanted("choosing-ways-\(way)", in: "none", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("choosing-ways-\(way)", scene: "List/reports"), app = recorder.app
        app.terminate()
        app.launchEnvironment["WAY"] = way
        try recorder.restart()
        let edit = app.buttons["編輯"].firstMatch, done = app.buttons["完成"].firstMatch
        let bar = app.navigationBars["已選取1件"].firstMatch
        let row = app.row("水管漏水"), opened = app.row("大門關不緊")
        let page = app.staticTexts["要用力推才扣得上，晚上會被風吹開。"].firstMatch
        func say(_ moment: String) {
            pause(1.5)
            let log = app.staticTexts["trial-log"].firstMatch
            print("TRIAL way \(way) \(moment): row \(row.exists && row.isHittable), chosen \(bar.exists), page \(page.exists && page.isHittable)"
                + " | \(log.exists ? log.label : "no log")")
            if moment == "5 folded" { try? recorder.shoot("folded") }
        }
        func turn(_ angle: Double, _ moment: String) throws {
            try recorder.turnHinge(to: angle)
            say(moment)
        }
        func tap(_ one: XCUIElement, _ moment: String) {
            guard one.exists, one.isHittable else { return print("TRIAL way \(way) \(moment): cannot be tapped") }
            one.tap()
            say(moment)
        }
        XCTAssertTrue(opened.waitForExistence(timeout: 20), app.debugDescription)
        say("1 start")
        tap(opened, "2 opened")
        tap(edit, "3 edit")
        tap(row, "4 chosen")
        try turn(0, "5 folded")
        try turn(180, "6 open again")
        try turn(0, "7 folded again")
        tap(done, "8 done")
        tap(opened, "9 tapped the open row")
        tap(app.back, "a back")
        tap(edit, "b edit folded")
        tap(row, "c chosen folded")
        try turn(180, "d opened choosing")
        try turn(0, "e folded choosing")
        try turn(180, "f open at last")
        tap(done, "g done open")
        try turn(0, "h folded with a page")
    }
}
