import SpecRecorderTesting
import XCTest

/// Trial: which margins lists get, the room before what is not read, a page below one that fills the screen, and two
/// columns that turn. The app writes the numbers down, this prints them.
@MainActor
final class TrialTests: XCTestCase {
    private var recorder: ScreenRecorder!
    private var app: XCUIApplication { recorder.app }
    private let environment = ProcessInfo.processInfo.environment
    private var device: String { environment["RECORDING_DEVICE"] ?? "iphone" }
    private let notes = FileManager.default.temporaryDirectory.appending(path: "trial.txt")
    private var printed = 0

    func testWays() throws {
        continueAfterFailure = true
        let isWanted = try ScreenRecorder.isWanted("trial-ways", devices: ["ipad", "duo", "duo-folded"])
        try XCTSkipUnless(isWanted, "Not this run")
        recorder = try ScreenRecorder("trial-ways", scene: "trial/undo")
        try undo()
        try wheel()
        try walk("trial/unread", turned: false)
        try walk("trial/margins", turned: false)
        try walk("trial/unread", turned: true)
        try walk("trial/margins", turned: true)
        try recorder.finish()
    }

    private var go: URL { notes.deletingLastPathComponent().appending(path: "trial-go.txt") }

    private func open(_ scene: String) throws {
        try? FileManager.default.removeItem(at: notes)
        try? FileManager.default.removeItem(at: go)
        printed = 0
        try recorder.restart(scene: scene)
    }

    private var lines: [String] {
        ((try? String(contentsOf: notes, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    private func tell(_ title: String) {
        let all = lines
        print("WAYS ==== \(device) \(title)")
        for line in all.dropFirst(printed) { print(line) }
        printed = all.count
    }

    private func wait(_ seconds: TimeInterval) { RunLoop.current.run(until: .now + seconds) }

    /// The app goes through all cases by itself.
    private func walk(_ scene: String, turned: Bool) throws {
        try open(scene)
        if turned { try recorder.turn(isWide: device != "duo") }
        try Data().write(to: go)
        let end = Date.now + 110
        while !lines.contains("END"), Date.now < end { wait(1) }
        tell("\(scene) \(turned ? "turned" : "as it is") \(recorder.screen.size)")
        if turned { try recorder.turn(isWide: device == "duo") }
    }

    private func undo() throws {
        try open("trial/undo")
        app.buttons["移除投影機"].firstMatch.tap()
        wait(1)
        app.buttons["全螢幕"].firstMatch.tap()
        let close = app.buttons["關閉規則"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        wait(1)
        app.typeKey("z", modifierFlags: .command)
        wait(2)
        print("WAYS undo \(device): came back below the full screen \(!lines.isEmpty)")
        close.tap()
        wait(2)
        app.typeKey("z", modifierFlags: .command)
        wait(2)
        tell("undo, after it was closed: on the page \(app.staticTexts["投影機"].firstMatch.exists)")
    }

    private func wheel() throws {
        try open("trial/wheel")
        let columns = app.pickerWheels
        XCTAssertTrue(columns.firstMatch.waitForExistence(timeout: 10))
        wait(1)
        for round in 1...2 {
            let (side, numbers) = (columns.element(boundBy: 0), columns.element(boundBy: 1))
            let start = numbers.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            let first = side.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let way = CGVector(dx: 0, dy: round == 1 ? -34 : 34)
            start.press(
                forDuration: 0.02, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -90)), withVelocity: .fast,
                thenHoldForDuration: 0
            )
            first.press(forDuration: 0.02, thenDragTo: first.withOffset(way), withVelocity: .fast, thenHoldForDuration: 0)
            wait(4)
            tell("wheel \(round): \(columns.allElementsBoundByIndex.map { $0.value as? String ?? "-" })")
        }
    }
}
