import SwiftUI

extension EnvironmentValues {
    /// For every day and every time that a component writes or counts. iOS has a value of its own for the time zone, so
    /// the one inside `calendar` does not count.
    var pageCalendar: Calendar {
        var calendar = self.calendar
        calendar.timeZone = timeZone
        return calendar
    }
}

extension Date {
    /// Only the time: 「下午2:30」. `dayText` writes the day.
    func timeText(calendar: Calendar) -> String {
        formatted(Date.FormatStyle(date: .omitted, time: .shortened, calendar: calendar, timeZone: calendar.timeZone))
    }
}
