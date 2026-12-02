import XCTest
@testable import HabitCalendar

final class CalendarEngineTests: XCTestCase {
    private var engine: CalendarEngine!

    override func setUp() {
        super.setUp()
        let utc = TimeZone(secondsFromGMT: 0)!
        let calendar = CalendarEngine.makeDefaultCalendar(timeZone: utc, locale: Locale(identifier: "ru_RU"))
        engine = CalendarEngine(calendar: calendar)
    }

    func testLeadingEmptySlotsMondayFirst() {
        // 1 октября 2026 — четверг (Пн, Вт, Ср пустые = 3 слота)
        XCTAssertEqual(engine.leadingEmptySlots(year: 2026, month: 10), 3)
        // 1 июня 2026 — понедельник (0 пустых слотов)
        XCTAssertEqual(engine.leadingEmptySlots(year: 2026, month: 6), 0)
        // 1 ноября 2026 — воскресенье (6 пустых слотов)
        XCTAssertEqual(engine.leadingEmptySlots(year: 2026, month: 11), 6)
    }

    func testDaysInMonthHandlesLeapYears() {
        XCTAssertEqual(engine.daysInMonth(year: 2024, month: 2), 29)
        XCTAssertEqual(engine.daysInMonth(year: 2026, month: 2), 28)
        XCTAssertEqual(engine.daysInMonth(year: 2026, month: 10), 31)
    }

    func testShiftMonthAcrossYearBoundaries() {
        let prev = engine.shiftMonth(year: 2026, month: 1, by: -1)
        XCTAssertEqual(prev.year, 2025)
        XCTAssertEqual(prev.month, 12)

        let next = engine.shiftMonth(year: 2026, month: 12, by: 1)
        XCTAssertEqual(next.year, 2027)
        XCTAssertEqual(next.month, 1)
    }

    func testStartOfWeekAndTrailingDays() {
        let wednesday = DayKey(year: 2026, month: 10, day: 21)
        XCTAssertEqual(engine.startOfWeek(containing: wednesday), DayKey(year: 2026, month: 10, day: 19))

        let trailing = engine.trailingDays(endingAt: wednesday, count: 7)
        XCTAssertEqual(trailing.count, 7)
        XCTAssertEqual(trailing.first, DayKey(year: 2026, month: 10, day: 15))
        XCTAssertEqual(trailing.last, wednesday)
    }

    func testMonthTitleUsesRussianNominativeCapitalized() {
        XCTAssertEqual(engine.monthTitle(year: 2026, month: 10), "Октябрь 2026")
    }
}
