import Foundation

/// Единый движок календарной математики (неделя с понедельника, без смещений от времени суток).
struct CalendarEngine: Sendable {
    let calendar: Calendar

    init(calendar: Calendar = CalendarEngine.makeDefaultCalendar()) {
        var normalized = calendar
        normalized.firstWeekday = Weekday.monday.rawValue
        normalized.minimumDaysInFirstWeek = 4
        self.calendar = normalized
    }

    static func makeDefaultCalendar(
        timeZone: TimeZone = .current,
        locale: Locale = Locale(identifier: "ru_RU")
    ) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = Weekday.monday.rawValue
        calendar.minimumDaysInFirstWeek = 4
        calendar.timeZone = timeZone
        calendar.locale = locale
        return calendar
    }

    func dayKey(for date: Date) -> DayKey {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return DayKey(
            year: components.year ?? 1970,
            month: components.month ?? 1,
            day: components.day ?? 1
        )
    }

    func noonDate(for dayKey: DayKey) -> Date {
        let components = DateComponents(
            calendar: calendar,
            timeZone: calendar.timeZone,
            year: dayKey.year,
            month: dayKey.month,
            day: dayKey.day,
            hour: 12,
            minute: 0,
            second: 0
        )
        return calendar.date(from: components) ?? Date()
    }

    func weekday(for dayKey: DayKey) -> Weekday {
        let raw = calendar.component(.weekday, from: noonDate(for: dayKey))
        return Weekday(rawValue: raw) ?? .monday
    }

    func addingDays(_ offset: Int, to dayKey: DayKey) -> DayKey {
        let base = noonDate(for: dayKey)
        let target = calendar.date(byAdding: .day, value: offset, to: base) ?? base
        return self.dayKey(for: target)
    }

    func daysInMonth(year: Int, month: Int) -> Int {
        let first = noonDate(for: DayKey(year: year, month: month, day: 1))
        return calendar.range(of: .day, in: .month, for: first)?.count ?? 30
    }

    func leadingEmptySlots(year: Int, month: Int) -> Int {
        let first = DayKey(year: year, month: month, day: 1)
        return weekday(for: first).mondayBasedIndex
    }

    func monthDays(year: Int, month: Int) -> [DayKey] {
        let total = daysInMonth(year: year, month: month)
        return (1...total).map { DayKey(year: year, month: month, day: $0) }
    }

    func trailingDays(endingAt endDay: DayKey, count: Int) -> [DayKey] {
        guard count > 0 else { return [] }
        return (0..<count).reversed().map { offset in
            addingDays(-offset, to: endDay)
        }
    }

    func startOfWeek(containing dayKey: DayKey) -> DayKey {
        let offset = -weekday(for: dayKey).mondayBasedIndex
        return addingDays(offset, to: dayKey)
    }

    func shiftMonth(year: Int, month: Int, by delta: Int) -> (year: Int, month: Int) {
        let first = noonDate(for: DayKey(year: year, month: month, day: 1))
        let shifted = calendar.date(byAdding: .month, value: delta, to: first) ?? first
        let key = dayKey(for: shifted)
        return (key.year, key.month)
    }

    func monthTitle(year: Int, month: Int) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = calendar.locale ?? Locale(identifier: "ru_RU")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "LLLL yyyy"
        let raw = formatter.string(from: noonDate(for: DayKey(year: year, month: month, day: 1)))
        guard let firstChar = raw.first else { return raw }
        return firstChar.uppercased() + raw.dropFirst()
    }
}
