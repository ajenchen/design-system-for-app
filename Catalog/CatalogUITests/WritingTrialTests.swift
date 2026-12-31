import XCTest

/// Where Apple's own apps keep the button that ends the writing, while a bar with formats is above the keyboard.
final class WritingTrialTests: XCTestCase {
    @MainActor
    func testNotes() throws {
        let notes = try SystemApp.start("writing-notes", "mobilenotes", self)
        notes.shoot("first")
        notes.tap("新增備忘錄", "新備忘錄", "製作新的備忘錄", "New Note", "Compose")
        notes.pause(3)
        notes.shoot("new")
        notes.type("梯子放在門口")
        notes.pause(2)
        notes.shoot("written")
        if notes.tap("更多", "More", isNeeded: false) {
            notes.pause(2)
            notes.shoot("more")
        }
        print("recorded system-screens-writing-notes")
    }

    @MainActor
    func testReminders() throws {
        let reminders = try SystemApp.start("writing-reminders", "reminders", self)
        reminders.shoot("first")
        reminders.tap("新增提醒事項", "新提醒事項", "New Reminder", "Add Reminder")
        reminders.pause(3)
        reminders.shoot("new")
        reminders.type("梯子放在門口")
        reminders.pause(2)
        reminders.shoot("written")
        print("recorded system-screens-writing-reminders")
    }
}
