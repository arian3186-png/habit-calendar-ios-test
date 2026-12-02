import SwiftData
import XCTest
@testable import HabitCalendar

fileprivate struct StubClock: ClockProviding {
    let now: Date
}

@MainActor
private final class SpyHaptics: HapticsProviding {
    private(set) var impactLightCount = 0
    private(set) var notifySuccessCount = 0
    private(set) var selectionChangedCount = 0

    nonisolated init() {}

    func impactLight() {
        impactLightCount += 1
    }

    func notifySuccess() {
        notifySuccessCount += 1
    }

    func selectionChanged() {
        selectionChangedCount += 1
    }
}

@MainActor
final class HabitDetailViewModelTests: XCTestCase {
    private struct TestFixture {
        let modelContainer: ModelContainer
        let repository: SwiftDataHabitRepository
        let haptics: SpyHaptics
        let appContainer: AppContainer
        let referenceDay: DayKey
    }

    func testMonthNavigationRespectsCurrentMonthLimitAndReloadsSummary() throws {
        let jan15 = DayKey(year: 2026, month: 1, day: 15)
        let dec20 = DayKey(year: 2025, month: 12, day: 20)
        let fixture = try makeFixture(referenceDay: jan15)

        let habit = Habit(
            title: "Зарядка",
            emoji: "💪",
            theme: .amber,
            goalType: .binary,
            schedule: .daily,
            createdAt: dec20
        )
        try fixture.repository.saveHabit(habit)
        try fixture.repository.upsertEntry(habitID: habit.id, dayKey: dec20, value: 1)
        try fixture.repository.upsertEntry(habitID: habit.id, dayKey: jan15, value: 1)

        let viewModel = HabitDetailViewModel(habitID: habit.id, container: fixture.appContainer)
        viewModel.load()

        XCTAssertEqual(viewModel.displayedYear, 2026)
        XCTAssertEqual(viewModel.displayedMonth, 1)
        XCTAssertEqual(viewModel.monthTitle, "Январь 2026")
        XCTAssertFalse(viewModel.canGoNextMonth)
        XCTAssertEqual(viewModel.monthSummary?.completedCount, 1)

        // Нельзя уйти дальше текущего месяца
        viewModel.nextMonth()
        XCTAssertEqual(viewModel.displayedYear, 2026)
        XCTAssertEqual(viewModel.displayedMonth, 1)

        // Переход через границу года назад
        viewModel.previousMonth()
        XCTAssertEqual(viewModel.displayedYear, 2025)
        XCTAssertEqual(viewModel.displayedMonth, 12)
        XCTAssertEqual(viewModel.monthTitle, "Декабрь 2025")
        XCTAssertTrue(viewModel.canGoNextMonth)
        XCTAssertEqual(viewModel.monthSummary?.year, 2025)
        XCTAssertEqual(viewModel.monthSummary?.month, 12)
        XCTAssertEqual(viewModel.monthSummary?.completedCount, 1)

        // Возврат к текущему месяцу
        viewModel.nextMonth()
        XCTAssertEqual(viewModel.displayedYear, 2026)
        XCTAssertEqual(viewModel.displayedMonth, 1)
        XCTAssertFalse(viewModel.canGoNextMonth)
    }

    func testToggleOrIncrementBinaryPastAndTodayDays() throws {
        let oct19 = DayKey(year: 2026, month: 10, day: 19)
        let oct21 = DayKey(year: 2026, month: 10, day: 21)
        let fixture = try makeFixture(referenceDay: oct21)

        let habit = Habit(
            title: "Медитация",
            emoji: "🧘",
            theme: .violet,
            goalType: .binary,
            schedule: .daily,
            createdAt: DayKey(year: 2026, month: 10, day: 1)
        )
        try fixture.repository.saveHabit(habit)

        let viewModel = HabitDetailViewModel(habitID: habit.id, container: fixture.appContainer)
        viewModel.load()
        let initialRevision = fixture.appContainer.dataRevision

        // Отметка прошедшего дня
        viewModel.toggleOrIncrement(dayKey: oct19)
        XCTAssertEqual(fixture.appContainer.dataRevision, initialRevision + 1)
        XCTAssertEqual(fixture.haptics.notifySuccessCount, 1)
        XCTAssertEqual(
            try fixture.repository.fetchEntries(for: habit.id).first(where: { $0.dayKey == oct19 })?.value,
            1
        )
        XCTAssertEqual(
            viewModel.monthSummary?.days.first(where: { $0.dayKey == oct19 })?.isCompleted,
            true
        )

        // Повторное нажатие снимает отметку
        viewModel.toggleOrIncrement(dayKey: oct19)
        XCTAssertEqual(fixture.appContainer.dataRevision, initialRevision + 2)
        XCTAssertEqual(fixture.haptics.impactLightCount, 1)
        XCTAssertNil(
            try fixture.repository.fetchEntries(for: habit.id).first(where: { $0.dayKey == oct19 })
        )

        // Отметка сегодняшнего дня
        viewModel.toggleOrIncrement(dayKey: oct21)
        XCTAssertEqual(viewModel.todayValue, 1)
        XCTAssertEqual(fixture.haptics.notifySuccessCount, 2)
        XCTAssertEqual(
            viewModel.monthSummary?.days.first(where: { $0.dayKey == oct21 })?.isCompleted,
            true
        )
    }

    func testToggleOrIncrementCounterCyclesThroughTargetAndResets() throws {
        let oct21 = DayKey(year: 2026, month: 10, day: 21)
        let fixture = try makeFixture(referenceDay: oct21)

        let habit = Habit(
            title: "Чтение",
            emoji: "📖",
            theme: .blue,
            goalType: .counter(target: 3, unit: "стр"),
            schedule: .daily,
            createdAt: DayKey(year: 2026, month: 10, day: 1)
        )
        try fixture.repository.saveHabit(habit)

        let viewModel = HabitDetailViewModel(habitID: habit.id, container: fixture.appContainer)
        viewModel.load()

        viewModel.toggleOrIncrement(dayKey: oct21)
        XCTAssertEqual(viewModel.todayValue, 1)
        XCTAssertEqual(viewModel.todayCounterText, "1 / 3 стр")
        XCTAssertEqual(fixture.haptics.impactLightCount, 1)
        XCTAssertEqual(fixture.haptics.notifySuccessCount, 0)

        viewModel.toggleOrIncrement(dayKey: oct21)
        XCTAssertEqual(viewModel.todayValue, 2)
        XCTAssertEqual(fixture.haptics.impactLightCount, 2)

        viewModel.toggleOrIncrement(dayKey: oct21)
        XCTAssertEqual(viewModel.todayValue, 3)
        XCTAssertEqual(viewModel.todayCounterText, "3 / 3 стр")
        XCTAssertEqual(fixture.haptics.notifySuccessCount, 1)
        XCTAssertEqual(
            viewModel.monthSummary?.days.first(where: { $0.dayKey == oct21 })?.isCompleted,
            true
        )

        // При значении >= target следующее нажатие сбрасывает день в 0
        viewModel.toggleOrIncrement(dayKey: oct21)
        XCTAssertEqual(viewModel.todayValue, 0)
        XCTAssertEqual(viewModel.todayCounterText, "0 / 3 стр")
        XCTAssertEqual(fixture.haptics.impactLightCount, 3)
        XCTAssertTrue(try fixture.repository.fetchEntries(for: habit.id).isEmpty)
    }

    func testToggleOrIncrementIgnoresFutureDays() throws {
        let oct21 = DayKey(year: 2026, month: 10, day: 21)
        let oct22 = DayKey(year: 2026, month: 10, day: 22)
        let nov01 = DayKey(year: 2026, month: 11, day: 1)
        let fixture = try makeFixture(referenceDay: oct21)

        let habit = Habit(
            title: "Вода",
            emoji: "💧",
            theme: .mint,
            goalType: .binary,
            schedule: .daily,
            createdAt: DayKey(year: 2026, month: 10, day: 1)
        )
        try fixture.repository.saveHabit(habit)

        let viewModel = HabitDetailViewModel(habitID: habit.id, container: fixture.appContainer)
        viewModel.load()
        let revisionBefore = fixture.appContainer.dataRevision

        viewModel.toggleOrIncrement(dayKey: oct22)
        viewModel.toggleOrIncrement(dayKey: nov01)

        XCTAssertEqual(fixture.appContainer.dataRevision, revisionBefore)
        XCTAssertEqual(fixture.haptics.impactLightCount, 0)
        XCTAssertEqual(fixture.haptics.notifySuccessCount, 0)
        XCTAssertTrue(try fixture.repository.fetchEntries(for: habit.id).isEmpty)
    }

    func testAdjustTodayCounterIncrementsDecrementsAndClampsAtZero() throws {
        let oct21 = DayKey(year: 2026, month: 10, day: 21)
        let fixture = try makeFixture(referenceDay: oct21)

        let habit = Habit(
            title: "Отжимания",
            emoji: "🔥",
            theme: .coral,
            goalType: .counter(target: 5, unit: "раз"),
            schedule: .daily,
            createdAt: DayKey(year: 2026, month: 10, day: 1)
        )
        try fixture.repository.saveHabit(habit)

        let viewModel = HabitDetailViewModel(habitID: habit.id, container: fixture.appContainer)
        viewModel.load()
        let initialRevision = fixture.appContainer.dataRevision

        // Уменьшение ниже 0 не уходит в минус
        viewModel.adjustToday(delta: -1)
        XCTAssertEqual(viewModel.todayValue, 0)
        XCTAssertEqual(fixture.appContainer.dataRevision, initialRevision)
        XCTAssertTrue(try fixture.repository.fetchEntries(for: habit.id).isEmpty)

        viewModel.adjustToday(delta: 2)
        XCTAssertEqual(viewModel.todayValue, 2)
        XCTAssertEqual(viewModel.todayCounterText, "2 / 5 раз")
        XCTAssertEqual(fixture.haptics.impactLightCount, 1)

        viewModel.adjustToday(delta: 3)
        XCTAssertEqual(viewModel.todayValue, 5)
        XCTAssertEqual(viewModel.todayCounterText, "5 / 5 раз")
        XCTAssertEqual(fixture.haptics.notifySuccessCount, 1)
        XCTAssertEqual(viewModel.streakSummary?.current, 1)

        viewModel.adjustToday(delta: -2)
        XCTAssertEqual(viewModel.todayValue, 3)
        XCTAssertEqual(fixture.haptics.impactLightCount, 2)

        viewModel.adjustToday(delta: -10)
        XCTAssertEqual(viewModel.todayValue, 0)
        XCTAssertTrue(try fixture.repository.fetchEntries(for: habit.id).isEmpty)
    }

    func testAdjustTodayBinaryClamping() throws {
        let oct21 = DayKey(year: 2026, month: 10, day: 21)
        let fixture = try makeFixture(referenceDay: oct21)

        let habit = Habit(
            title: "Без сахара",
            emoji: "🥗",
            theme: .indigo,
            goalType: .binary,
            schedule: .daily,
            createdAt: DayKey(year: 2026, month: 10, day: 1)
        )
        try fixture.repository.saveHabit(habit)

        let viewModel = HabitDetailViewModel(habitID: habit.id, container: fixture.appContainer)
        viewModel.load()

        // От 0 вниз остаётся 0
        viewModel.adjustToday(delta: -1)
        XCTAssertEqual(viewModel.todayValue, 0)

        // Первый + переводит в 1
        viewModel.adjustToday(delta: 1)
        XCTAssertEqual(viewModel.todayValue, 1)
        XCTAssertEqual(fixture.haptics.notifySuccessCount, 1)
        let revisionAfterComplete = fixture.appContainer.dataRevision

        // Повторный + зажимается в 1 и не дублирует запись
        viewModel.adjustToday(delta: 1)
        viewModel.adjustToday(delta: 5)
        XCTAssertEqual(viewModel.todayValue, 1)
        XCTAssertEqual(fixture.appContainer.dataRevision, revisionAfterComplete)
        XCTAssertEqual(
            try fixture.repository.fetchEntries(for: habit.id).first(where: { $0.dayKey == oct21 })?.value,
            1
        )

        // Минус возвращает в 0, повторный минус остаётся 0
        viewModel.adjustToday(delta: -1)
        XCTAssertEqual(viewModel.todayValue, 0)
        XCTAssertEqual(fixture.haptics.impactLightCount, 1)
        XCTAssertTrue(try fixture.repository.fetchEntries(for: habit.id).isEmpty)

        viewModel.adjustToday(delta: -3)
        XCTAssertEqual(viewModel.todayValue, 0)
        XCTAssertTrue(try fixture.repository.fetchEntries(for: habit.id).isEmpty)

        // Завышенное значение из хранилища тоже нормализуется к 1 при +
        try fixture.repository.upsertEntry(habitID: habit.id, dayKey: oct21, value: 4)
        viewModel.load()
        viewModel.adjustToday(delta: 1)
        XCTAssertEqual(viewModel.todayValue, 1)
        XCTAssertEqual(
            try fixture.repository.fetchEntries(for: habit.id).first(where: { $0.dayKey == oct21 })?.value,
            1
        )
    }

    func testLoadSupportsArchivedHabitAndComputesBestStreakText() throws {
        let oct21 = DayKey(year: 2026, month: 10, day: 21)
        let fixture = try makeFixture(referenceDay: oct21)

        let habit = Habit(
            title: "Архивная цель",
            emoji: "📦",
            theme: .mint,
            goalType: .binary,
            schedule: .daily,
            createdAt: DayKey(year: 2026, month: 10, day: 15),
            isArchived: true
        )
        try fixture.repository.saveHabit(habit)
        try fixture.repository.upsertEntry(habitID: habit.id, dayKey: DayKey(year: 2026, month: 10, day: 15), value: 1)
        try fixture.repository.upsertEntry(habitID: habit.id, dayKey: DayKey(year: 2026, month: 10, day: 16), value: 1)
        try fixture.repository.upsertEntry(habitID: habit.id, dayKey: DayKey(year: 2026, month: 10, day: 17), value: 1)
        try fixture.repository.upsertEntry(habitID: habit.id, dayKey: oct21, value: 1)

        let viewModel = HabitDetailViewModel(habitID: habit.id, container: fixture.appContainer)
        viewModel.load()

        XCTAssertEqual(viewModel.habit?.id, habit.id)
        XCTAssertEqual(viewModel.streakSummary?.current, 1)
        XCTAssertEqual(viewModel.streakSummary?.best, 3)
        XCTAssertEqual(viewModel.bestStreakText, "Рекорд: 3 дня")
    }

    // MARK: - Helpers

    private func makeFixture(referenceDay: DayKey) throws -> TestFixture {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let modelContainer = try ModelContainer(
            for: HabitRecord.self, HabitEntryRecord.self,
            configurations: config
        )
        let repository = SwiftDataHabitRepository(container: modelContainer)
        let utc = TimeZone(secondsFromGMT: 0)!
        let calendarEngine = CalendarEngine(
            calendar: CalendarEngine.makeDefaultCalendar(
                timeZone: utc,
                locale: Locale(identifier: "ru_RU")
            )
        )
        let clock = StubClock(now: calendarEngine.noonDate(for: referenceDay))
        let haptics = SpyHaptics()
        let appContainer = AppContainer(
            modelContainer: modelContainer,
            swiftDataRepository: repository,
            calendarEngine: calendarEngine,
            clock: clock,
            notifications: NoOpNotificationService(),
            haptics: haptics
        )

        return TestFixture(
            modelContainer: modelContainer,
            repository: repository,
            haptics: haptics,
            appContainer: appContainer,
            referenceDay: referenceDay
        )
    }
}
