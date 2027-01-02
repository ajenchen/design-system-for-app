import Foundation

public extension Date {
    /// 「今天」 and the other words that iOS has for a day near today, otherwise the date, always with its year.
    /// - Parameters:
    ///   - form: `.long` on the page of one thing and as the title of a day, as Calendar and Files write it:
    ///     `calendar-event`, `values-files-info`. `.numeric` at the end of a row and beside a name, as the list of
    ///     Messages writes it: `messages-list`.
    ///   - withTime: The time of the day too. iOS joins the two, and not in every language with a blank.
    ///   - today: Only for previews and tests.
    ///   - calendar: The one of the page with its time zone, when it has others than the phone.
    func dayText(
        _ form: Date.FormatStyle.DateStyle = .long, withTime: Bool = false, today: Date = .now,
        calendar: Calendar = .current
    ) -> String {
        nearText(form, withTime: withTime, today: today, calendar: calendar) ?? formatted(
            Date.FormatStyle(
                date: form, time: withTime ? .shortened : .omitted, calendar: calendar, timeZone: calendar.timeZone
            )
        )
    }

    /// iOS says which days have a word. It counts from now and not from `today`.
    private func nearText(
        _ form: Date.FormatStyle.DateStyle, withTime: Bool, today: Date, calendar: Calendar
    ) -> String? {
        let distance = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: today), to: calendar.startOfDay(for: .now)
        )
        guard let day = calendar.date(byAdding: distance, to: self) else { return nil }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateStyle = .medium
        let date = formatter.string(from: day)
        formatter.doesRelativeDateFormatting = true
        let word = formatter.string(from: day)
        if word == date { return nil }
        guard withTime else { return word }
        formatter.dateStyle = form == .numeric ? .short : .long
        formatter.timeStyle = .short
        return formatter.string(from: day)
    }
}
