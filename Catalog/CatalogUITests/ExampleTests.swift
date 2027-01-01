import SpecRecorderTesting
import XCTest

/// Records every example of every `*.examples.json`.
@MainActor
final class ExampleTests: XCTestCase {
    private struct Component: Decodable {
        struct Example: Decodable {
            let id: String
            /// The label of a control to use before the picture, for what only a person can open: tap opens a menu, a
            /// long press a context menu, a swipe the actions of a row. Pull is the title of a sheet to pull down.
            let tap, press, swipe, pull: String?
            /// What has to be on the screen before the picture, by label or identifier. For a page of iOS that another
            /// process draws, such as Quick Look or the share sheet. While it loads it is empty and stands still, which
            /// looks like finished.
            let waitFor: String?
            /// A control to tap after that, for what only a second tap shows.
            let thenTap: String?
            /// Where it is recorded besides the iPhone: `ipad`, `duo`.
            let devices: [String]?
        }

        let component: String
        let examples: [Example]
    }

    func testExamples() throws {
        continueAfterFailure = true
        let catalog = try ScreenRecorder.definitions.appending(path: "Components")
        let examples = try FileManager.default.subpathsOfDirectory(atPath: catalog.path)
            .filter { $0.hasSuffix(".examples.json") }
            .sorted()
            .map { try JSONDecoder().decode(Component.self, from: Data(contentsOf: catalog.appending(path: $0))) }
            .flatMap { component in component.examples.map { (component.component, $0) } }
            .filter { try ScreenRecorder.isWanted(name($0, $1), in: $0, devices: $1.devices) }

        for (component, example) in examples {
            do {
                try record(component, example)
            } catch {
                XCTFail("\(component)/\(example.id): \(error)")
            }
        }
    }

    private func name(_ component: String, _ example: Component.Example) -> String {
        "\(component.lowercased())-\(example.id)"
    }

    private struct Missing: Error, CustomStringConvertible {
        let control: String
        var description: String { "There is no control with the label \(control)" }
    }

    private func record(_ component: String, _ example: Component.Example) throws {
        let recorder = try ScreenRecorder(name(component, example), scene: "\(component)/\(example.id)")
        for (index, look) in ScreenRecorder.Look.allCases.enumerated() {
            // With the largest text iOS leaves the place of the last action empty: iosfaults-swipe-largest.
            let isEmpty = example.swipe != nil && look == .largest
            let waitFor = isEmpty ? nil : example.waitFor, thenTap = isEmpty ? nil : example.thenTap
            let prepare = {
                for (label, act) in [
                    (example.tap, { self.tap($0) }),
                    (example.press, { $0.press(forDuration: 1) }),
                    (example.swipe, { self.showActions(of: $0, in: recorder.app, until: waitFor) }),
                    (example.pull, { self.pullDown($0, in: recorder.app) }),
                ] as [(String?, (XCUIElement) -> Void)] {
                    guard let label else { continue }
                    try act(self.find(label, in: recorder.app))
                }
                if let label = waitFor {
                    let content = recorder.app.descendants(matching: .any)[label].firstMatch
                    // Goes on without it: the picture then shows what was there instead.
                    if !content.waitForExistence(timeout: 30) {
                        XCTFail("\(component)/\(example.id), \(look.rawValue): \(label) did not appear")
                    }
                }
                if let label = thenTap {
                    let control = recorder.app.descendants(matching: .any)[label].firstMatch
                    if control.waitForExistence(timeout: 5) {
                        control.tap()
                    } else {
                        XCTFail("\(component)/\(example.id), \(look.rawValue): there is no \(label) to tap")
                    }
                }
            }
            if index == 0 {
                try prepare()
                try recorder.shoot(look.rawValue)
                recorder.shootStates(typing: "週三傍晚借的投影機少了一條電源線，麻煩先不要借給別人，等找到了再通知大家一起來拿。", prepare)
            } else {
                try recorder.change(from: ScreenRecorder.Look.allCases[index - 1].rawValue, to: look.rawValue) {
                    try recorder.restart(look)
                    try prepare()
                }
            }
        }
        try recorder.finish()
        // Asking for a button that is not there took the app of an iPhone Duo with the largest text more than a minute.
        if component == "Rating" { answerRatingWindow(in: recorder.app) }
    }

    /// A list makes a row only when it comes near the screen. With the largest text the last rows do not exist before
    /// somebody has scrolled to them.
    private func find(_ label: String, in app: XCUIApplication) throws -> XCUIElement {
        let control = app.descendants(matching: .any)[label].firstMatch
        if control.waitForExistence(timeout: 5) { return control }
        for _ in 0..<8 {
            // The frame of the app itself stays upright on an open iPhone Duo: a finger would start below the screen.
            app.windows.firstMatch.swipeUp(velocity: .slow)
            if control.waitForExistence(timeout: 1) { return control }
        }
        // Using a control that is not there would end the test, and with it all the other examples.
        throw Missing(control: label)
    }

    /// `tap()` puts the cursor of a text field before its words. Where a finger taps, iOS goes on behind them.
    private func tap(_ control: XCUIElement) {
        if control.elementType == .textField {
            control.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        } else {
            control.tap()
        }
    }

    /// The window in which iOS asks for a rating belongs to no app. It stays over every example that comes after it.
    private func answerRatingWindow(in app: XCUIApplication) {
        for _ in 0..<ScreenRecorder.Look.allCases.count {
            let later = app.buttons["Not Now"].firstMatch
            guard later.exists else { return }
            later.tap()
            _ = later.waitForNonExistence(timeout: 5)
        }
    }

    /// The words of the title let the finger through to the bar. Then it waits until the sheet is gone or back in its place.
    private func pullDown(_ title: XCUIElement, in app: XCUIApplication) {
        let start = title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
        _ = title.waitForNonExistence(timeout: 3)
    }

    /// Not `swipeLeft()`: a swipe across the whole row already does the first action. The label may belong to a short
    /// text at the start of the row, so the finger starts where it has room. A simulator that is still busy does not
    /// notice it, so it pulls again until the action is there.
    private func showActions(of control: XCUIElement, in app: XCUIApplication, until action: String?) {
        // Further each time: with the largest letters a short way does not always open the row.
        for way in [150, 200, 250] {
            let start = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: app.frame.width * 0.8, dy: control.frame.midY))
            let end = start.withOffset(CGVector(dx: -way, dy: 0))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
            guard let action else { return }
            if app.descendants(matching: .any)[action].firstMatch.waitForExistence(timeout: 5) { return }
        }
    }
}
