import SpecRecorderTesting
import XCTest

/// Trial: why a list goes on by itself after a finger that rested, and whether iOS tells of a tap on the open row.
@MainActor
final class TrialTests: XCTestCase {
    private let log = FileManager.default.temporaryDirectory.appending(path: "trial-log.txt")

    override func setUp() async throws {
        continueAfterFailure = true
    }

    /// The steps of ItemHeaderTests.testPageStaysUnderTheFinger on both of its pages and on one of iOS alone, in turn. Then
    /// that of iOS alone with a main thread that is busy.
    func testFinger() throws {
        try XCTSkipUnless(ScreenRecorder.isWanted("trial-finger", devices: ["duo"], iphone: false), "Not this run")
        let recorder = try ScreenRecorder("trial-finger", scene: "trial/finger/ios")
        let pages = ["ios": "集合地點", "ItemHeader/write": "集合地點", "ItemHeader/thing": "取件地點"]
        for round in 1...4 {
            for page in ["ios", "ItemHeader/write", "ItemHeader/thing"] {
                try walk("trial/finger/" + page, by: pages[page] ?? "", round, in: recorder)
            }
        }
        for busy in ["busy-hold", "busy-drag"] { try walk("trial/\(busy)/ios", by: "集合地點", 1, in: recorder) }
        try recorder.finish()
    }

    private func walk(_ scene: String, by text: String, _ round: Int, in recorder: ScreenRecorder) throws {
        try recorder.restart(scene: scene)
        let app = recorder.app, row = app.staticTexts[text].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 20), app.debugDescription)
        let top = row.frame.minY
        var place = top, steps: [CGFloat] = []
        func move(by distance: CGFloat) {
            let finger = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let start = ProcessInfo.processInfo.systemUptime
            finger.press(
                forDuration: 0.05, thenDragTo: finger.withOffset(CGVector(dx: 0, dy: distance)), withVelocity: .slow,
                thenHoldForDuration: 1
            )
            let end = ProcessInfo.processInfo.systemUptime
            pause(0.5)
            let new = row.frame.minY
            steps.append(distance < 0 ? place - new : new - place)
            place = new
            print("TRIAL \(scene) \(round), step \(steps.count) by \(distance), \(start) to \(end): \(steps[steps.count - 1])")
        }
        for _ in 0..<6 { move(by: -30) }
        for _ in 0..<16 where abs(place - top) > 1 { move(by: 30) }
        print("TRIAL \(scene) \(round): \(steps)")
        tellLog(scene)
    }

    /// The row that opened by itself is tapped beside its page, then another one twice. On an iPhone Duo also where one page
    /// comes after the other.
    func testSelection() throws {
        try XCTSkipUnless(ScreenRecorder.isWanted("trial-selection", devices: ["ipad", "duo"], iphone: false), "Not this run")
        let recorder = try ScreenRecorder("trial-selection", scene: "trial/selection-set")
        let isDuo = ProcessInfo.processInfo.environment["RECORDING_DEVICE"] == "duo"
        for scene in ["trial/selection-set", "trial/selection-one", "List/reports"] {
            let isOurs = scene == "List/reports"
            try recorder.restart(scene: scene)
            tap(isOurs ? "冷氣在滴水" : "列1", "\(scene) wide, open already", in: recorder.app)
            tap(isOurs ? "大門關不緊" : "列2", "\(scene) wide, another", in: recorder.app)
            tap(isOurs ? "大門關不緊" : "列2", "\(scene) wide, the same again", in: recorder.app)
            guard isDuo else { continue }
            try recorder.restart(scene: scene)
            pause(2)
            try recorder.turnHinge(to: 0)
            pause(2)
            tap(isOurs ? "冷氣在滴水" : "列1", "\(scene) narrow, open already", in: recorder.app)
            let page = recorder.app.staticTexts[isOurs ? "水滴在小說那一排的書架上，先用水桶接著。" : "頁1"].firstMatch
            print("TRIAL \(scene) narrow: the page is there \(page.exists && page.isHittable)")
            try recorder.turnHinge(to: 180)
            pause(2)
            try recorder.turnHinge(to: 0)
            pause(2)
            print("TRIAL \(scene) narrow again: the page is there \(page.exists && page.isHittable)")
            try recorder.turnHinge(to: 180)
            tellLog("\(scene) open again")
        }
        try recorder.finish()
    }

    private func tap(_ words: String, _ moment: String, in app: XCUIApplication) {
        let row = app.row(words)
        XCTAssertTrue(row.waitForExistence(timeout: 20), app.debugDescription)
        pause(1)
        tellLog("before \(moment)")
        row.tap()
        pause(1.5)
        tellLog(moment)
    }

    /// What the app has written since the last time.
    private func tellLog(_ moment: String) {
        pause(0.5)
        print("TRIAL \(moment):")
        let text = (try? String(contentsOf: log, encoding: .utf8)) ?? ""
        for line in text.split(separator: "\n") { print("LOG " + line) }
        try? FileManager.default.removeItem(at: log)
    }
}
