import SpecRecorderTesting
import XCTest

/// TRIAL: the page that somebody opened on the large display is deleted there, and then they fold the phone.
@MainActor
final class GoneTests: XCTestCase {
    func testGone() throws {
        try skipUnlessWanted("gone-ways", in: "none", devices: ["duo"], iphone: false)
        let recorder = try ScreenRecorder("gone-ways", scene: "List/reports"), app = recorder.app
        for way in ["none", "next", "late", "groups", "pure"] {
            app.terminate()
            app.launchEnvironment["GONE"] = way
            try recorder.restart()
            let opened = app.row("大門關不緊"), row = app.row("水管漏水"), delete = app.buttons.matching(identifier: "刪除通報")
            let nothing = app.staticTexts["未選取通報"].firstMatch
            func say(_ moment: String) {
                pause(1.5)
                print("TRIAL gone \(way) \(moment): list \(row.exists && row.isHittable), empty page \(nothing.exists && nothing.isHittable), row \(opened.exists)")
                try? recorder.shoot("\(way)-\(moment)")
            }
            guard opened.waitForExistence(timeout: 20) else { print("TRIAL gone \(way): no list \(app.debugDescription)"); continue }
            opened.tap()
            pause(1)
            guard delete.firstMatch.waitForExistence(timeout: 5) else { print("TRIAL gone \(way): no button"); continue }
            delete.firstMatch.tap()
            if way != "pure" {
                pause(1)
                delete.onTop.tap()
            }
            say("1-deleted")
            try recorder.turnHinge(to: 0)
            say("2-folded")
            try recorder.turnHinge(to: 180)
            say("3-opened")
            try recorder.turnHinge(to: 0)
            say("4-folded")
            try recorder.turnHinge(to: 180)
        }
    }
}
