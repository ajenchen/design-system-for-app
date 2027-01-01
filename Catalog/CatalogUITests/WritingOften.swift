import SpecRecorderTesting
import XCTest

/// Three lines on an iPhone.
private let manyWords = "週三傍晚借的投影機少了一條電源線，麻煩先不要借給別人，等找到了再通知大家一起來拿。"

@MainActor
extension ScreenRecorder {
    /// Writes into the only field of a page, each time on a new page. When iOS puts the keyboard away it does so now and
    /// then, so once says nothing.
    ///
    /// - Returns: In which of the times the keyboard went away or words were missing.
    func timesWithoutKeyboard(of times: Int) throws -> [Int] {
        let types = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
        let field = app.descendants(matching: .any).matching(NSPredicate(format: "elementType IN %@", types)).firstMatch
        var lost: [Int] = []
        for time in 1...times {
            if time > 1 { try restart() }
            XCTAssertTrue(field.waitForExistence(timeout: 20), app.debugDescription)
            try? FileManager.default.removeItem(atPath: "/tmp/itemheader-trial.log")
            field.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), app.debugDescription)
            app.typeText(manyWords)
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.5))
            let value = field.value as? String ?? ""
            let (isComplete, hasKeyboard) = (value.contains(manyWords), app.keyboards.firstMatch.exists)
            print("WRITTEN \(time): keyboard \(hasKeyboard), complete \(isComplete): \(value)")
            let log = (try? String(contentsOfFile: "/tmp/itemheader-trial.log", encoding: .utf8)) ?? "no log"
            print("TRIAL log \(time): \(log.split(separator: "\n").joined(separator: " | "))")
            if !isComplete || !hasKeyboard { lost.append(time) }
        }
        return lost
    }
}
