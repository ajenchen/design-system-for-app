import SpecRecorderTesting
import XCTest

/// Trial: what stays behind a chosen row when its list changes, and where an open iPhone Duo does not hear a tap.
@MainActor
final class TrialTests: XCTestCase {
    private var recorder: ScreenRecorder!
    private var app: XCUIApplication { recorder.app }
    private let environment = ProcessInfo.processInfo.environment
    private var isDuo: Bool { environment["RECORDING_DEVICE"]?.hasPrefix("duo") == true }
    private var folder: URL { URL(fileURLWithPath: environment["RECORDING_DIR"] ?? "/tmp") }
    private let notes = FileManager.default.temporaryDirectory.appending(path: "trial.txt")
    private var isToldAtLength: Set<String> = []

    override func setUp() async throws {
        continueAfterFailure = true
    }

    /// The app, a list that is nothing but iOS with words that need two lines, and what lies between them.
    func testGround() throws {
        try XCTSkipUnless(ScreenRecorder.isWanted("trial-ground", devices: ["ipad", "duo"], iphone: false), "Not this run")
        recorder = try ScreenRecorder("trial-ground", scene: "trial/app")
        let whole = ["trial/app", "trial/split", "trial/split-ours"]
        let others = [
            "trial/app-low", "trial/split-low", "trial/split-set-low", "trial/split-search-low", "trial/split-state-low",
            "trial/split-ours-low", "trial/split-ours-set-search-state-low",
        ]
        for scene in whole {
            for round in 1...3 { try turn(scene, round) }
            try scrollAndTurn(scene)
            try changeSize(scene)
            if isDuo { try fold(scene) } else { try narrow(scene) }
        }
        for scene in others { for round in 1...2 { try turn(scene, round) } }
        if !isDuo { withoutRecorder() }
        try recorder.finish()
    }

    private func open(_ scene: String) throws {
        try? FileManager.default.removeItem(at: notes)
        try recorder.restart(scene: scene)
        wait(2)
    }

    private func turn(_ scene: String, _ round: Int) throws {
        try open(scene)
        look("\(scene) \(round) before")
        try recorder.turn(isWide: !isDuo)
        wait(3)
        look("\(scene) \(round) turned", repairs: true)
        try recorder.turn(isWide: isDuo)
        wait(3)
        look("\(scene) \(round) back")
    }

    private func scrollAndTurn(_ scene: String) throws {
        try open(scene)
        let start = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.6))
        let end = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.55))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        look("\(scene) scrolled")
        try recorder.turn(isWide: !isDuo)
        wait(3)
        look("\(scene) scrolled, turned", repairs: true)
        try recorder.turn(isWide: isDuo)
        wait(3)
        look("\(scene) scrolled, back")
    }

    private func changeSize(_ scene: String) throws {
        try open(scene)
        for size in ["larger", "large"] {
            tell(size)
            wait(2)
            look("\(scene) text \(size)", repairs: true)
        }
    }

    private func narrow(_ scene: String) throws {
        try open(scene)
        for width in ["narrow", "wide", "phone", "wide"] {
            tell(width)
            wait(3)
            look("\(scene) window \(width)", repairs: true)
        }
    }

    private func fold(_ scene: String) throws {
        try open(scene)
        for degrees in [0.0, 180] {
            try recorder.turnHinge(to: degrees)
            wait(3)
            look("\(scene) hinge \(degrees)", repairs: true)
        }
    }

    /// The recorder looks at every view many times in a second, so the same once more without it.
    private func withoutRecorder() {
        app.terminate()
        let plain = XCUIApplication()
        plain.launchArguments = app.launchArguments
        for scene in ["trial/app", "trial/split"] {
            plain.launchEnvironment = ["TRIAL_SCENE": scene, "TRIAL_OUTPUT": notes.path]
            try? FileManager.default.removeItem(at: notes)
            plain.launch()
            wait(3)
            for round in 1...3 {
                XCUIDevice.shared.orientation = .landscapeLeft
                wait(4)
                look("\(scene) without recorder \(round) turned")
                XCUIDevice.shared.orientation = .portrait
                wait(4)
                look("\(scene) without recorder \(round) back")
            }
            plain.terminate()
        }
    }

    /// Prints what the app wrote down and keeps a picture when the ground stands somewhere else than its row.
    private func look(_ title: String, repairs: Bool = false) {
        let isBehind = report(title)
        let name = title.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: " ", with: "-")
        if isBehind || title.contains(" 1 ") { keep(name) }
        guard isBehind, repairs else { return }
        for way in ["1", "2", "3", "4"] {
            tell(way)
            wait(1.5)
            if !report("\(title), repaired \(way)") { break }
        }
    }

    private func report(_ title: String) -> Bool {
        let text = (try? String(contentsOf: notes, encoding: .utf8)) ?? ""
        let parts = text.components(separatedBy: "@ ").filter { !$0.isEmpty }
        let isBehind = (parts.last ?? "").components(separatedBy: "\n").contains { line in
            guard line.contains("shown [") else { return false }
            let numbers = line.components(separatedBy: "shown [")[1].split(separator: "]")[0]
                .split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            return numbers.count == 4 && numbers[3] > 60 && abs(numbers[1]) > 5
        }
        print("TRIAL \(title): \(parts.count) notes, behind \(isBehind)")
        let scene = title.components(separatedBy: " ")[0]
        let isLong = isBehind && !title.contains("repaired") && isToldAtLength.insert(scene).inserted
        for part in parts.suffix(isLong ? 40 : 1) { print("@ " + part) }
        return isBehind
    }

    private func tell(_ command: String) {
        try? Data(command.utf8).write(to: notes.deletingLastPathComponent().appending(path: "trial-command.txt"), options: .atomic)
    }

    func testTaps() throws {
        try XCTSkipUnless(ScreenRecorder.isWanted("trial-taps", devices: ["duo", "ipad"]), "Not this run")
        recorder = try ScreenRecorder("trial-taps", scene: "trial/read-only")
        // As the sample product does it: touch the text, scroll, take a picture with its audit, tap.
        try tapsOfTheApp(["負責人", "標籤"], afterText: true, afterPicture: true)
        try tapsOfTheApp(["負責人"], afterText: true, afterPicture: false)
        try tapsOfTheApp(["負責人", "追蹤的人"], afterText: false, afterPicture: true)
        try tapsOfTheApp(["負責人", "追蹤的人", "標籤"], afterText: false, afterPicture: false)
        for bar in ["ours", "native", "none"] { try tapsBelow(bar) }
        try recorder.finish()
    }

    /// The page of an item that is scrolled to its end.
    private func tapsOfTheApp(_ names: [String], afterText: Bool, afterPicture: Bool) throws {
        for (number, name) in names.enumerated() {
            let title = "\(name), text \(afterText), picture \(afterPicture)"
            try open("trial/read-only")
            if afterText { app.textViews.firstMatch.tap() }
            wait(3)
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
            for _ in 0..<5 { scroll(by: -0.3) }
            let picture = "app-\(number)-\(afterText)-\(afterPicture)"
            if afterPicture { try recorder.shoot(picture) }
            guard row.waitForExistence(timeout: 5) else {
                print("TRIAL app \(name): no row")
                continue
            }
            tryTaps("app \(title)", at: row) { !self.app.segment("詳細資訊").exists }
            keep(picture)
        }
    }

    private func tapsBelow(_ bar: String) throws {
        try open("trial/bar-\(bar)")
        for _ in 0..<7 { scroll(by: -0.4) }
        let all = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '列'")).allElementsBoundByIndex
        let names = all.filter { $0.frame.midY > 20 && $0.frame.midY < 330 }.map(\.label)
        print("TRIAL bar \(bar): \(names)")
        keep("bar-\(bar)")
        for name in names {
            tryTaps("bar \(bar)", at: app.buttons[name].firstMatch) {
                self.app.staticTexts[name.replacingOccurrences(of: "列", with: "頁")].firstMatch.exists
            }
            let back = app.buttons.matching(identifier: "BackButton").firstMatch
            if back.exists { back.tap() }
            wait(1)
        }
    }

    /// Taps up to three times and says each time where, what is under the finger, and whether the page came.
    private func tryTaps(_ title: String, at row: XCUIElement, _ hasCome: () -> Bool) {
        for number in 1...3 {
            guard row.exists else { return }
            let before = row.frame, segments = app.segment("詳細資訊")
            let bar = segments.exists ? segments.frame : .zero
            try? FileManager.default.removeItem(at: notes)
            tell("hit \(before.midX) \(before.midY)")
            wait(0.5)
            let under = (try? String(contentsOf: notes, encoding: .utf8)) ?? "nothing"
            if number == 1 {
                row.tap()
            } else {
                let middle = CGVector(dx: before.midX, dy: before.midY)
                app.window.coordinate(withNormalizedOffset: .zero).withOffset(middle).tap()
            }
            var isThere = false
            for _ in 0..<10 where !isThere {
                wait(0.3)
                isThere = hasCome()
            }
            let now = row.exists ? row.frame : .zero
            print("TRIAL \(title), tap \(number) at \(before), segments \(bar), came \(isThere), row now \(now)")
            if number > 1 || !isThere || title.hasPrefix("app") { print(under) }
            if isThere { return }
        }
    }

    private func scroll(by way: CGFloat) {
        let start = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.7))
        let end = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.7 + way))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    private func keep(_ name: String) {
        let place = folder.appending(path: "trial-pictures")
        try? FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try? recorder.settledPicture().write(to: place.appending(path: name + ".png"))
    }

    private func wait(_ seconds: TimeInterval) {
        RunLoop.current.run(until: .now + seconds)
    }
}
