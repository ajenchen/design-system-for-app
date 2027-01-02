import SpecRecorderTesting
import XCTest

/// Trial. What the apps of iOS show when somebody folds an iPhone Duo in the middle of a search, with a page beside the list
/// that nobody has tapped.
@MainActor
final class SearchingTrialTests: XCTestCase {
    func testSearchingInAppsOfIOS() throws {
        try skipUnlessWanted("searching-trial", in: "none", devices: ["duo"], iphone: false)
        continueAfterFailure = true
        let options = XCTExpectedFailure.Options()
        options.isStrict = false
        XCTExpectFailure("The apps of iOS may look different", options: options)
        let folder = URL(filePath: try XCTUnwrap(ProcessInfo.processInfo.environment["RECORDING_DIR"])).appending(path: "searching-trial")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // The app of the recorder is not the one on the screen, so it cannot tell when the phone is folded.
        let hinge = folder.deletingLastPathComponent().deletingLastPathComponent().appending(path: "hinge-next")
        func fold(_ degrees: Double) {
            try? Data("\(Int(degrees))".utf8).write(to: hinge, options: .atomic)
            for _ in 0..<240 where FileManager.default.fileExists(atPath: hinge.path) { pause(0.25) }
            pause(4)
        }
        for (name, bundle) in [("contacts", "MobileAddressBook"), ("settings", "Preferences"), ("messages", "MobileSMS")] {
            let app = XCUIApplication(bundleIdentifier: "com.apple." + bundle)
            app.launchArguments = ["-AppleLanguages", "(zh-Hant-TW)", "-AppleLocale", "zh_TW"]
            func keep(_ step: String) {
                try? XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appending(path: "\(name)-\(step).png"))
                let bars = app.navigationBars.allElementsBoundByIndex.map(\.identifier)
                print("TRIAL searching \(name)-\(step): bars \(bars), keyboard \(app.keyboards.firstMatch.exists)")
            }
            func search() {
                let field = app.searchFields.firstMatch
                if !field.waitForExistence(timeout: 3) { app.buttons["搜尋"].firstMatch.tap() }
                field.tap()
                pause(1)
                field.typeText("a")
                pause(2)
            }
            app.launch()
            pause(5)
            for _ in 0..<3 {
                let next = app.buttons.matching(NSPredicate(format: "label IN {'繼續', '以後再說', '稍後再說', '好', '以後', '不允許'}")).firstMatch
                guard next.waitForExistence(timeout: 1) else { break }
                next.tap()
                pause(2)
            }
            // Searched on the large display.
            search()
            keep("1-open-searching")
            fold(0)
            keep("2-folded")
            fold(180)
            keep("3-open-again")
            // Searched on the small one.
            fold(0)
            app.terminate()
            app.launch()
            pause(4)
            search()
            keep("4-folded-searching")
            fold(180)
            keep("5-opened")
            fold(0)
            keep("6-folded-again")
            fold(180)
            app.terminate()
        }
    }
}
