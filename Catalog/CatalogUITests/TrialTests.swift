import SpecRecorderTesting
import XCTest

/// Temporary, see `Trial`: says what iOS does, and asks for nothing.
@MainActor
final class TrialTests: XCTestCase {
    private func open(_ example: String) throws -> ScreenRecorder {
        continueAfterFailure = true
        try skipUnlessWanted("layout-\(example)", in: "Layout")
        return try ScreenRecorder("layout-\(example)-measured", scene: "Layout/\(example)")
    }

    /// The same field alone in its row, in a scroll view of iOS, and in ours around that.
    func testFieldInAScrollView() throws {
        let recorder = try open("trial-fields"), app = recorder.app
        for (size, scene) in [("accessibility1", "trial-fields"), ("large", "trial-fields-large")] {
            if size != "accessibility1" { try recorder.restart(scene: "Layout/" + scene) }
            let heights = app.staticTexts["heights"]
            XCTAssertTrue(heights.waitForExistence(timeout: 20), app.debugDescription)
            pause(1)
            for name in ["a", "b", "c"] {
                let field = app.descendants(matching: .any)["field-" + name].firstMatch
                let row = app.cells.containing(NSPredicate(format: "identifier == %@", "field-" + name)).firstMatch
                XCTAssertTrue(field.exists, "\(size) \(name)\n\(app.debugDescription)")
                print("FIELD \(name) \(field.frame.height) \(size), field \(field.frame), row \(row.frame)")
            }
            print("FIELD \(size), SwiftUI says: \(heights.label)")
            try recorder.shoot(size)
        }
    }

    /// Six places in a row that is a menu. The first one is as iOS makes it.
    func testMenuInARow() throws {
        let recorder = try open("trial-menus"), app = recorder.app
        let item = app.buttons["選擇照片"].firstMatch
        let places: [(CGFloat, CGFloat)] = [
            (0.1, 0.5), (0.2, 0.5), (0.5, 0.5), (0.9, 0.5), (0.15, 0.15), (0.15, 0.85),
        ]
        try recorder.shoot("menus")
        for name in ["加入照片", "加入影片", "加入檔案", "加入錄音"] {
            let isIt = NSPredicate(format: "label == %@", name)
            let row = app.cells.containing(isIt).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 20), app.debugDescription)
            let frame = row.frame
            print("MENU \(name): row \(frame)")
            for one in app.descendants(matching: .any).matching(isIt).allElementsBoundByIndex {
                print("MENU \(name): \(one.elementType == .staticText ? "words" : "type \(one.elementType.rawValue)") \(one.frame)")
            }
            for (x, y) in places {
                let place = CGVector(dx: frame.minX + frame.width * x, dy: frame.minY + frame.height * y)
                app.window.coordinate(withNormalizedOffset: .zero).withOffset(place).tap()
                let isOpen = item.waitForExistence(timeout: 2)
                print("MENU \(name) \(x) \(y) \(isOpen ? "打開" : "沒有")")
                guard isOpen else { continue }
                app.window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.96)).tap()
                XCTAssertTrue(item.waitForNonExistence(timeout: 5), "\(name): the menu stays open")
                pause(0.5)
            }
        }
    }

    /// Whether iOS alone stops the app when it takes back what was done in a list. The last one comes last for that.
    func testTakingBackInAList() throws {
        let recorder = try open("trial-list"), app = recorder.app
        let text = app.textViews["text"], delete = XCUIKeyboardKey.delete.rawValue
        let ways: [(name: String, write: () -> Void)] = [
            ("words in front", {
                app.typeText("好")
                app.typeKey(.leftArrow, modifierFlags: .command)
                app.typeText("\n")
            }),
            ("end of the list", { app.typeText("\n好\n\n啊") }),
            ("behind the space", {
                app.typeText("\n")
                app.typeKey(.rightArrow, modifierFlags: [])
                app.typeText("好" + delete + "\n")
            }),
        ]
        for (name, write) in ways {
            if name != ways[0].name { try recorder.restart() }
            XCTAssertTrue(text.waitForExistence(timeout: 20), app.debugDescription)
            text.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1)).withOffset(CGVector(dx: -20, dy: -14)).tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
            write()
            pause(0.5)
            print("UNDO \(name) written: \((text.value as? String ?? "").debugDescription)")
            for step in 1...8 {
                app.typeKey("z", modifierFlags: .command)
                pause(0.5)
                guard app.state == .runningForeground else {
                    print("UNDO \(name) \(step): iOS 停掉 app")
                    break
                }
                print("UNDO \(name) \(step): \((text.value as? String ?? "").debugDescription)")
            }
        }
    }
}
