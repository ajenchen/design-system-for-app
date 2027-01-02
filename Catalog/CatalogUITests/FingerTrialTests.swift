import SpecRecorderTesting
import XCTest

/// Trial, not for the work branch.
@MainActor
final class FingerTrialTests: XCTestCase {
    /// Six pulls of 30 on each page, as `ItemHeaderTests.testPageStaysUnderTheFinger` does them, in turn on ours and on pages
    /// of iOS alone. What the list did during a pull is in the lines of `FingerLog`.
    func testWhatMovesThePage() throws {
        try skipUnlessWanted("finger-trial", in: "none", devices: ["duo"], iphone: false)
        continueAfterFailure = true
        let recorder = try ScreenRecorder("finger-trial", scene: "finger/thing"), app = recorder.app
        let file = try XCTUnwrap(app.launchEnvironment["SPEC_RECORDER_OUTPUT"]).appending(".finger.txt")
        func log() -> [String] { ((try? String(contentsOfFile: file, encoding: .utf8)) ?? "").components(separatedBy: "\n") }
        let pages = [
            ("thing", "取件地點"), ("write", "集合地點"), ("ios", "取件地點"), ("ios-place", "取件地點"), ("thing-without", "取件地點"),
        ]
        var jumps: [String: [String]] = [:], rounds = 0
        let end = Date.now.addingTimeInterval(22 * 60)
        for round in 0..<20 where round < 8 || Date.now < end {
            rounds += 1
            for (page, text) in pages {
                try recorder.restart(scene: "finger/\(page)")
                let row = app.staticTexts[text].firstMatch
                guard row.waitForExistence(timeout: 20) else { XCTFail("\(page) has no \(text)"); continue }
                pause(1)
                let start = log()
                print("TRIAL finger \(page) \(round) begins: \(start.first ?? "no lines")")
                XCTAssertTrue(start.first?.contains("START finger/\(page) to") == true, "These are the lines of another page")
                var place = row.frame.minY, first: CGFloat?
                for number in 1...6 {
                    let before = log().count, began = Date.now.timeIntervalSince1970
                    let finger = app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                    finger.press(
                        forDuration: 0.05, thenDragTo: finger.withOffset(CGVector(dx: 0, dy: -30)), withVelocity: .slow,
                        thenHoldForDuration: 1
                    )
                    let ended = Date.now.timeIntervalSince1970
                    pause(0.5)
                    guard row.exists else { print("TRIAL finger \(page) \(round)/\(number): the row is gone"); break }
                    let new = row.frame.minY, step = place - new
                    place = new
                    let isJump = abs(step - (first ?? 20)) > 6
                    first = first ?? step
                    if isJump { jumps[page, default: []].append("\(round)/\(number): \(Int(step))") }
                    let times = String(
                        format: "%.1f-%.1f", began.truncatingRemainder(dividingBy: 1_000),
                        ended.truncatingRemainder(dividingBy: 1_000)
                    )
                    print(
                        "TRIAL finger \(page) \(round)/\(number): \(String(format: "%.1f", step)) \(isJump ? "JUMP" : "ok")"
                            + " \(times) | \(log().dropFirst(before).joined(separator: " | "))"
                    )
                }
            }
        }
        print("TRIAL finger \(rounds) rounds, jumps \(pages.map { "\($0.0): \(jumps[$0.0] ?? [])" })")
        try recorder.finish()
    }

    /// The third row goes to the top, over and over, in our list and in one of iOS alone. Once the app ended meanwhile, in
    /// `-[UICollectionView _updateReorderingTargetPosition:]`.
    func testRowsAreDraggedAgainAndAgain() throws {
        try skipUnlessWanted("drag-trial", in: "none")
        continueAfterFailure = true
        let recorder = try ScreenRecorder("drag-trial", scene: "finger/rows"), app = recorder.app
        struct Row {
            let name: String, cell: CGRect
        }
        func rows() -> [Row] {
            guard app.state == .runningForeground, let page = try? app.standing() else { return [] }
            var found: [Row] = []
            func search(_ one: any XCUIElementSnapshot, in cell: CGRect?) {
                var cell = cell
                if one.elementType == .cell { cell = one.frame }
                if let cell, one.elementType == .staticText, found.last?.cell != cell { found.append(Row(name: one.label, cell: cell)) }
                for child in one.children { search(child, in: cell) }
            }
            search(page, in: nil)
            return found.sorted { $0.cell.minY < $1.cell.minY }
        }
        var ended: [String: Int] = [:], drags: [String: Int] = [:], missed: [String: Int] = [:]
        let end = Date.now.addingTimeInterval(24 * 60)
        for round in 0..<200 where Date.now < end {
            let (page, scene) = round % 2 == 0 ? ("ios", "finger/rows") : ("ours", "Layout/rows-edit")
            try recorder.restart(scene: scene)
            let edit = app.navigationBars.buttons["編輯"].firstMatch
            guard edit.waitForExistence(timeout: 20) else { XCTFail("\(page) has no button"); continue }
            edit.tap()
            pause(1)
            for number in 1...6 {
                let before = rows()
                guard before.count >= 3 else { print("TRIAL drag \(page) \(round)/\(number): rows \(before)"); break }
                let row = before[2].cell
                func point(_ y: CGFloat) -> XCUICoordinate {
                    app.window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: row.maxX - 32, dy: y))
                }
                // Our grip stands beside the picture, that of iOS in the middle.
                point(page == "ios" ? row.midY : row.minY + 38).press(
                    forDuration: 0.6, thenDragTo: point(before[0].cell.minY + 10), withVelocity: .slow, thenHoldForDuration: 0.6
                )
                drags[page, default: 0] += 1
                pause(0.5)
                if app.state != .runningForeground {
                    ended[page, default: 0] += 1
                    print("TRIAL drag \(page) \(round)/\(number): THE APP ENDED, before it \(before)")
                    break
                }
                let after = rows(), isMoved = after.first?.name == before[2].name
                // Rows over each other: iOS still holds one of them.
                let isHeld = zip(after, after.dropFirst()).contains { $0.cell.maxY > $1.cell.minY + 1 }
                if !isMoved { missed[page, default: 0] += 1 }
                print("TRIAL drag \(page) \(round)/\(number): \(isMoved ? "moved" : "NOT MOVED")\(isHeld ? ", STILL HELD" : "")")
                if !isMoved || isHeld { print("TRIAL drag \(page) \(round)/\(number): before \(before), after \(after)") }
            }
        }
        print("TRIAL drag sum: drags \(drags), not moved \(missed), the app ended \(ended)")
        try recorder.finish()
    }
}
