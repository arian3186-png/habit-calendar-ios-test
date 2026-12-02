import XCTest
@testable import HabitCalendar

final class ProgressCalculatorTests: XCTestCase {
    private var engine: CalendarEngine!
    private var calculator: ProgressCalculator!

    override func setUp() {
        super.setUp()
        let utc = TimeZone(secondsFromGMT: 0)!
        engine = CalendarEngine(
            calendar: CalendarEngine.makeDefaultCalendar(timeZone: utc, locale: Locale(identifier: "ru_RU"))
        )
        calculator = ProgressCalculator(calendarEngine: engine)
    }

    func testMonthSummaryRespectsCreatedDateAndFutureMonths() {
        let habit = Habit(
            title: "Зарядка",
            emoji: "💪",
            theme: .amber,
            goalType: .binary,
            schedule: .daily,
            createdAt: DayKey(year: 2026, month: 10, day: 17)
        )
        let ref = DayKey(year: 2026, month: 10, day: 21)
        let entries: [DayKey: Int] = [
            DayKey(year: 2026, month: 10, day: 17): 1,
            DayKey(year: 2026, month: 10, day: 18): 1,
            DayKey(year: 2026, month: 10, day: 20): 1,
            DayKey(year: 2026, month: 10, day: 21): 1
        ]

        let oct = calculator.monthSummary(habit: habit, year: 2026, month: 10, entriesByDay: entries, referenceDay: ref)
        XCTAssertEqual(oct.completedCount, 4)
        XCTAssertEqual(oct.scheduledCount, 5)
        XCTAssertEqual(oct.completionPercent, 80)
        XCTAssertEqual(oct.leadingEmptySlots, 3)
        XCTAssertEqual(oct.days.count, 31)

        let nov = calculator.monthSummary(habit: habit, year: 2026, month: 11, entriesByDay: entries, referenceDay: ref)
        XCTAssertEqual(nov.completedCount, 0)
        XCTAssertEqual(nov.scheduledCount, 0)
        XCTAssertEqual(nov.completionPercent, 0)
        XCTAssertTrue(nov.days.allSatisfy(\.isFuture))
    }

    func testBackfilledEntryExpandsTrackableMonthRange() {
        let habit = Habit(
            title: "Чтение",
            emoji: "📖",
            theme: .blue,
            goalType: .binary,
            schedule: .daily,
            createdAt: DayKey(year: 2026, month: 10, day: 20)
        )
        let ref = DayKey(year: 2026, month: 10, day: 21)
        let entries: [DayKey: Int] = [
            DayKey(year: 2026, month: 10, day: 10): 1,
            DayKey(year: 2026, month: 10, day: 20): 1,
            DayKey(year: 2026, month: 10, day: 21): 1
        ]

        let summary = calculator.monthSummary(habit: habit, year: 2026, month: 10, entriesByDay: entries, referenceDay: ref)
        // С 10 по 21 октября включительно = 12 дней, выполнено 3 -> 25%
        XCTAssertEqual(summary.completedCount, 3)
        XCTAssertEqual(summary.scheduledCount, 12)
        XCTAssertEqual(summary.completionPercent, 25)
    }

    func testWeekStripMarksTodayAndProgress() {
        let habit = Habit(
            title: "Страницы",
            emoji: "📚",
            theme: .violet,
            goalType: .counter(target: 20, unit: "стр"),
            schedule: .daily,
            createdAt: DayKey(year: 2026, month: 10, day: 1)
        )
        let ref = DayKey(year: 2026, month: 10, day: 21)
        let entries: [DayKey: Int] = [
            DayKey(year: 2026, month: 10, day: 20): 10,
            DayKey(year: 2026, month: 10, day: 21): 20
        ]

        let strip = calculator.weekStrip(habit: habit, entriesByDay: entries, referenceDay: ref)
        XCTAssertEqual(strip.count, 7)
        XCTAssertEqual(strip.filter(\.isToday).map(\.dayKey), [ref])
        XCTAssertEqual(strip[5].progress, 0.5, accuracy: 0.001)
        XCTAssertFalse(strip[5].isCompleted)
        XCTAssertTrue(strip[6].isCompleted)
    }
}
