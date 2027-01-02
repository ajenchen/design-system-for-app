import SpecRecorderTesting
import XCTest

/// Trial. What the apps of iOS show when somebody folds an iPhone Duo on which nobody has tapped a row yet, and whether a
/// tap on the row that is open counts as one.
@MainActor
final class FoldingTrialTests: XCTestCase {
    func testAppsOfIOS() throws {
        try skipUnlessWanted("folding-trial", in: "none", devices: ["duo"], iphone: false)
        continueAfterFailure = true
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        XCTExpectFailure("The apps of iOS may look different", options: options)
        let folder = URL(filePath: try XCTUnwrap(ProcessInfo.processInfo.environment["RECORDING_DIR"])).appending(path: "folding-trial")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        func keep(_ name: String, _ app: XCUIApplication) {
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appending(path: name + ".png"))
            let bars = app.navigationBars.allElementsBoundByIndex.map { "\($0.identifier) \($0.frame)" }
            print("TRIAL folding \(name): window \(app.windows.firstMatch.frame), bars \(bars)")
        }
        // The app of the recorder is not the one on the screen, so it cannot tell when the phone is folded.
        let hinge = folder.deletingLastPathComponent().deletingLastPathComponent().appending(path: "hinge-next")
        func fold(_ degrees: Double) {
            try? Data("\(Int(degrees))".utf8).write(to: hinge, options: .atomic)
            for _ in 0..<240 where FileManager.default.fileExists(atPath: hinge.path) { pause(0.25) }
            pause(4)
        }
        let apps: [(name: String, bundle: String, row: String)] = [
            ("contacts", "MobileAddressBook", "John Appleseed"), ("settings", "Preferences", "輔助使用"),
            ("reminders", "reminders", "提醒事項"), ("messages", "MobileSMS", "Kate Bell"),
            ("files", "DocumentsApp", "我的iPhone"), ("shortcuts", "shortcuts", "所有捷徑"),
        ]
        for one in apps {
            let app = XCUIApplication(bundleIdentifier: "com.apple." + one.bundle)
            app.launchArguments = ["-AppleLanguages", "(zh-Hant-TW)", "-AppleLocale", "zh_TW"]
            app.launch()
            pause(5)
            for _ in 0..<3 {
                let next = app.buttons.matching(NSPredicate(format: "label IN {'繼續', '以後再說', '稍後再說', '好', '以後', '不允許'}")).firstMatch
                guard next.waitForExistence(timeout: 1) else { break }
                next.tap()
                pause(2)
            }
            keep("\(one.name)-1-open", app)
            fold(0)
            keep("\(one.name)-2-folded", app)
            fold(180)
            keep("\(one.name)-3-open-again", app)
            let row = app.cells.containing(NSPredicate(format: "label CONTAINS %@", one.row)).firstMatch
            guard row.exists else {
                print("TRIAL folding \(one.name) has no \(one.row): \(app.cells.allElementsBoundByIndex.prefix(12).map(\.label))")
                continue
            }
            row.tap()
            pause(2)
            keep("\(one.name)-4-tapped", app)
            fold(0)
            keep("\(one.name)-5-tapped-folded", app)
            fold(180)
        }
    }

    func testTapOnTheOpenRow() throws {
        try skipUnlessWanted("folding-trial", in: "none", devices: ["duo"], iphone: false)
        continueAfterFailure = true
        for scene in ["NavigationBar/split", "List/middle", "List/reports"] {
            let recorder = try ScreenRecorder("open-row-" + scene.replacing("/", with: "-").lowercased(), scene: scene)
            let app = recorder.app
            pause(3)
            let name = scene == "List/reports" ? "冷氣在滴水" : "三腳架"
            app.row(name).tap()
            pause(2)
            try recorder.turnHinge(to: 0)
            pause(2)
            print("TRIAL open row \(scene): bars \(app.navigationBars.allElementsBoundByIndex.map(\.identifier)), row hittable \(app.row(name).exists && app.row(name).isHittable)")
            try recorder.shoot("folded")
            try recorder.turnHinge(to: 180)
        }
    }
}
