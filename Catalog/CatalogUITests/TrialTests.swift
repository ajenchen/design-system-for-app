import SpecRecorderTesting
import XCTest

/// Trial: what stays behind a chosen row when its list changes, and where an open iPhone Duo does not hear a tap.
@MainActor
final class TrialTests: XCTestCase {
    private var recorder: ScreenRecorder!
    private var app: XCUIApplication { recorder.app }
    private let environment = ProcessInfo.processInfo.environment
    private var isDuo: Bool { environment["RECORDING_DEVICE"] == "duo" }
    private var folder: URL { URL(fileURLWithPath: environment["RECORDING_DIR"] ?? "/tmp") }
    private let notes = FileManager.default.temporaryDirectory.appending(path: "trial.txt")
    private var isToldAtLength: Set<String> = []

    override func setUp() async throws {
        continueAfterFailure = true
    }

    private let log = FileManager.default.temporaryDirectory.appending(path: "trial-log.txt")

    /// The same walk with the library as it was and as it will be.
    func testFix() throws {
        try XCTSkipUnless(ScreenRecorder.isWanted("trial-fix", devices: ["ipad", "duo"], iphone: false), "Not this run")
        recorder = try ScreenRecorder("trial-fix", scene: "trial/app")
        for scene in ["trial/old/reports", "trial/reports"] { try turn(scene, 1) }
        for scene in ["trial/old/app", "trial/app"] {
            for round in 1...2 { try turn(scene, round) }
            try scrollAndTurn(scene)
            try turn(scene, 1, .largest)
            try changeSize(scene)
            if isDuo { try fold(scene) } else { try narrow(scene) }
        }
        if !isDuo { withoutRecorder(["trial/app"]) }
        try recorder.finish()
    }

    /// A comment goes after a question beside the list. Which rows change, with ours and with those of iOS?
    func testDeleted() throws {
        try XCTSkipUnless(ScreenRecorder.isWanted("trial-deleted", devices: ["ipad", "duo"], iphone: false), "Not this run")
        recorder = try ScreenRecorder("trial-deleted", scene: "trial/app")
        for scene in ["trial/app", "trial/split-detail", "trial/split-detail-ours"] {
            for round in 1...2 {
                try open(scene)
                app.segment("留言").tap()
                wait(1)
                app.buttons["張哲宇的留言選項"].firstMatch.tap()
                wait(1)
                tellLog("\(scene) \(round) menu", isLong: round == 1)
                app.buttons["刪除"].firstMatch.tap()
                wait(2)
                tellLog("\(scene) \(round) asks", isLong: round == 1)
                keep("\(scene)-\(round)-asks".replacingOccurrences(of: "/", with: "-"))
                app.buttons["刪除"].firstMatch.tap()
                wait(2)
                tellLog("\(scene) \(round) deleted", isLong: round == 1)
                keep("\(scene)-\(round)-deleted".replacingOccurrences(of: "/", with: "-"))
            }
        }
        try recorder.finish()
    }

    /// Rows from the top: what iOS puts beside them, and where it is among the views of the cell.
    func testEdit() throws {
        try XCTSkipUnless(ScreenRecorder.isWanted("trial-edit", devices: ["ipad", "duo", "duo-folded"]), "Not this run")
        recorder = try ScreenRecorder("trial-edit", scene: "trial/edit")
        for scene in ["trial/old/edit", "trial/edit"] {
            try open(scene)
            let name = scene.replacingOccurrences(of: "/", with: "-")
            func step(_ title: String) {
                wait(2)
                tellLog("\(scene) \(title)", isLong: true)
                keep("\(name)-\(title)")
                for cell in app.cells.allElementsBoundByIndex.prefix(3) {
                    let things = cell.descendants(matching: .any).allElementsBoundByIndex.filter { [.image, .button].contains($0.elementType) }
                    print("TRIAL \(title) cell \(cell.frame): " + things.map { "\($0.label) \($0.frame)" }.joined(separator: ", "))
                }
            }
            step("open")
            app.buttons["編輯"].firstMatch.tap()
            step("edited")
            app.cells.element(boundBy: 1).tap()
            step("chosen")
            let (from, to) = (app.cells.element(boundBy: 2), app.cells.element(boundBy: 0))
            from.coordinate(withNormalizedOffset: CGVector(dx: 0.96, dy: 0.25)).press(
                forDuration: 0.6, thenDragTo: to.coordinate(withNormalizedOffset: CGVector(dx: 0.96, dy: 0.2)),
                withVelocity: .slow, thenHoldForDuration: 0.6
            )
            step("moved")
            try recorder.turn(isWide: !isDuo)
            step("turned")
            try recorder.turn(isWide: isDuo)
            app.buttons["完成"].firstMatch.tap()
            step("done")
        }
        try recorder.finish()
    }

    /// A tap of the test on a row that is off the screen: the framework brings it back first. In a list of iOS alone, below
    /// segments of iOS, below ours, and on the page where such a tap went nowhere.
    func testOffscreen() throws {
        try XCTSkipUnless(ScreenRecorder.isWanted("trial-offscreen", devices: ["ipad", "duo", "duo-folded"]), "Not this run")
        recorder = try ScreenRecorder("trial-offscreen", scene: "trial/bar-none")
        for scene in ["trial/bar-none", "trial/bar-native", "trial/bar-ours", "trial/read-only"] {
            for round in 1...3 {
                try open(scene)
                let isApp = scene == "trial/read-only"
                let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", isApp ? "負責人" : "列20")).firstMatch
                for _ in 0..<12 where !row.exists || row.frame.minY > -20 { drag(by: !row.exists || row.frame.minY > 200 ? -0.3 : -0.1) }
                let before = row.exists ? row.frame : .zero
                try? FileManager.default.removeItem(at: log)
                row.tap()
                wait(3)
                let came = isApp ? !app.segment("詳細資訊").exists : app.staticTexts["頁20"].firstMatch.exists
                print("TRIAL \(scene) \(round): off the screen at \(before), came \(came), row now \(row.exists ? row.frame : .zero)")
                let lines = ((try? String(contentsOf: log, encoding: .utf8)) ?? "").components(separatedBy: "\n")
                for line in lines where line.contains("TOUCH") { print("LOG " + line) }
            }
        }
        try recorder.finish()
    }

    private func drag(by way: CGFloat) {
        let start = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.7))
        let end = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.7 + way))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    /// What iOS says about a row with an arrow, with a grip, without either, and about its ground behind a menu: in each kind
    /// of list, upright and on its side, before, while and after it is edited.
    func testMarks() throws {
        try XCTSkipUnless(ScreenRecorder.isWanted("trial-marks", devices: ["ipad", "duo", "duo-folded"]), "Not this run")
        recorder = try ScreenRecorder("trial-marks", scene: "trial/marks-plain")
        for scene in ["trial/old/marks-plain", "trial/marks-plain", "trial/marks-inset", "trial/marks-sidebar"] {
            try open(scene)
            let name = scene.replacingOccurrences(of: "/", with: "-")
            func step(_ title: String) {
                wait(1.5)
                tellMarks("\(scene) \(title)")
                keep("\(name)-\(title)")
            }
            func tap(_ element: XCUIElement) {
                if element.waitForExistence(timeout: 3) { element.tap() } else { print("TRIAL \(scene): \(element) is not there") }
            }
            step("open")
            try recorder.turn(isWide: !isDuo)
            step("turned")
            try recorder.turn(isWide: isDuo)
            tap(app.buttons["編輯"].firstMatch)
            step("edited")
            for row in ["fixed", "fixed-link", "group"] { tap(app.staticTexts[row].firstMatch) }
            step("chosen")
            try recorder.turn(isWide: !isDuo)
            step("chosen-turned")
            try recorder.turn(isWide: isDuo)
            step("chosen-back")
            tap(app.buttons["更多"].firstMatch)
            step("menu")
            tap(app.buttons["反過來排"].firstMatch)
            step("after-menu")
            tap(app.buttons["完成"].firstMatch)
            step("done")
        }
        try recorder.finish()
    }

    private func tellMarks(_ title: String) {
        let lines = ((try? String(contentsOf: log, encoding: .utf8)) ?? "").components(separatedBy: "\n")
        try? FileManager.default.removeItem(at: log)
        // Of each cell what was true at the end, and everything that the library did.
        var marks: [String: String] = [:]
        var did: [String] = []
        for line in lines {
            guard let start = line.range(of: "MARKS ") else {
                if !line.contains("ROWS"), !line.contains(" row ["), !line.contains("EDITED") { did.append(line) }
                continue
            }
            marks[String(line[start.upperBound...].prefix { $0 != ":" })] = line
        }
        print("TRIAL \(title): \(lines.count) lines")
        let ends: [String] = marks.sorted { $0.key < $1.key }.map(\.value)
        for line in Array(did.suffix(40)) + ends { print("LOG " + line) }
    }

    /// What the library wrote down since the last time.
    private func tellLog(_ title: String, isLong: Bool) {
        let lines = ((try? String(contentsOf: log, encoding: .utf8)) ?? "").components(separatedBy: "\n")
            .filter { !$0.contains("MARKS ") }
        try? FileManager.default.removeItem(at: log)
        let ours = ["MOVES", "TRAIT", "BODY", "INVALIDATES", "GROUND", "MISSED", "RIGHT AGAIN", "STILL LOOKS"]
        let found = lines.filter { line in ours.contains { line.contains($0) } }
        print("TRIAL \(title): \(lines.count) lines, \(found.count) of ours")
        for line in isLong ? lines.suffix(160) : found.suffix(20) { print("LOG " + line) }
    }

    private func open(_ scene: String, _ look: ScreenRecorder.Look = .standard) throws {
        try? FileManager.default.removeItem(at: notes)
        try? FileManager.default.removeItem(at: log)
        try recorder.restart(look, scene: scene)
        wait(2)
    }

    private func turn(_ scene: String, _ round: Int, _ size: ScreenRecorder.Look = .standard) throws {
        try open(scene, size)
        let scene = size == .standard ? scene : "\(scene) largest"
        look("\(scene) \(round) before")
        defer { tellLog("\(scene) \(round)", isLong: false) }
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
    private func withoutRecorder(_ scenes: [String]) {
        app.terminate()
        let plain = XCUIApplication()
        plain.launchArguments = app.launchArguments
        for scene in scenes {
            plain.launchEnvironment = ["TRIAL_SCENE": scene, "TRIAL_OUTPUT": notes.path]
            try? FileManager.default.removeItem(at: notes)
            plain.launch()
            wait(3)
            for round in 1...2 {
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

    private func keep(_ name: String) {
        let place = folder.appending(path: "trial-pictures")
        try? FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try? recorder.settledPicture().write(to: place.appending(path: name + ".png"))
    }

    private func wait(_ seconds: TimeInterval) {
        RunLoop.current.run(until: .now + seconds)
    }
}
