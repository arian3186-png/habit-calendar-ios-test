import SwiftData
import XCTest
@testable import HabitCalendar

fileprivate struct StubClock: ClockProviding {
    let now: Date
}

@MainActor
final class HabitsListViewModelTests: XCTestCase {
    private func makeSUT(
        referenceDay: DayKey = DayKey(year: 2026, month: 10, day: 21)
    ) throws -> (container: AppContainer, viewModel: HabitsListViewModel, today: DayKey) {
        let utc = TimeZone(secondsFromGMT: 0)!
        let engine = CalendarEngine(
            calendar: CalendarEngine.makeDefaultCalendar(timeZone: utc, locale: Locale(identifier: "ru_RU"))
        )
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let modelContainer = try ModelContainer(
            for: HabitRecord.self, HabitEntryRecord.self,
            configurations: config
        )
        let repository = SwiftDataHabitRepository(container: modelContainer)
        let container = AppContainer(
            modelContainer: modelContainer,
            swiftDataRepository: repository,
            calendarEngine: engine,
            clock: StubClock(now: engine.noonDate(for: referenceDay)),
            notifications: NoOpNotificationService(),
            haptics: NoOpHapticService()
        )
        let viewModel = HabitsListViewModel(container: container)
        return (container, viewModel, referenceDay)
    }

    func testLoadBuildsPresentationsAndExcludesArchivedHabits() throws {
        let (container, viewModel, today) = try makeSUT()
        let createdAt = container.calendarEngine.addingDays(-5, to: today)

        let activeHabit = Habit(
            title: "Зарядка",
            emoji: "💪",
            theme: .amber,
            goalType: .binary,
            schedule: .daily,
            createdAt: createdAt,
            isArchived: false,
            sortOrder: 0
        )
        let archivedHabit = Habit(
            title: "Архивная",
            emoji: "📦",
            theme: .indigo,
            goalType: .binary,
            schedule: .daily,
            createdAt: createdAt,
            isArchived: true,
            sortOrder: 1
        )

        try container.repository.saveHabit(activeHabit)
        try container.repository.saveHabit(archivedHabit)

        let yesterday = container.calendarEngine.addingDays(-1, to: today)
        let twoDaysAgo = container.calendarEngine.addingDays(-2, to: today)
        try container.repository.upsertEntry(habitID: activeHabit.id, dayKey: twoDaysAgo, value: 1)
        try container.repository.upsertEntry(habitID: activeHabit.id, dayKey: yesterday, value: 1)

        viewModel.load()

        XCTAssertEqual(viewModel.cards.count, 1)
        let card = try XCTUnwrap(viewModel.cards.first)
        XCTAssertEqual(card.habit.id, activeHabit.id)
        XCTAssertEqual(card.weekDays.count, 7)
        XCTAssertEqual(card.streakSummary, HabitStreakSummary(current: 2, best: 2, unit: .days))
        XCTAssertEqual(card.streakText, "2 дня подряд")
        XCTAssertEqual(card.todayValue, 0)
        XCTAssertFalse(card.isCompletedToday)
        XCTAssertNil(card.counterProgressText)
    }

    func testTapDayTogglesBinaryHabitAndIgnoresFutureDays() throws {
        let (container, viewModel, today) = try makeSUT()
        let habit = Habit(
            title: "Без сладкого",
            emoji: "🍩",
            theme: .violet,
            goalType: .binary,
            schedule: .daily,
            createdAt: today
        )
        try container.repository.saveHabit(habit)
        viewModel.load()

        let futureDay = container.calendarEngine.addingDays(1, to: today)
        let initialRevision = container.dataRevision

        viewModel.tapDay(habitID: habit.id, dayKey: futureDay)
        XCTAssertEqual(container.dataRevision, initialRevision)
        XCTAssertEqual(viewModel.cards.first?.todayValue, 0)

        viewModel.tapDay(habitID: habit.id, dayKey: today)
        XCTAssertEqual(container.dataRevision, initialRevision + 1)
        XCTAssertEqual(viewModel.cards.first?.todayValue, 1)
        XCTAssertEqual(viewModel.cards.first?.isCompletedToday, true)
        XCTAssertEqual(try container.repository.fetchEntries(for: habit.id).count, 1)

        viewModel.tapDay(habitID: habit.id, dayKey: today)
        XCTAssertEqual(container.dataRevision, initialRevision + 2)
        XCTAssertEqual(viewModel.cards.first?.todayValue, 0)
        XCTAssertEqual(viewModel.cards.first?.isCompletedToday, false)
        XCTAssertTrue(try container.repository.fetchEntries(for: habit.id).isEmpty)
    }

    func testTapDayIncrementsAndWrapsCounterHabit() throws {
        let (container, viewModel, today) = try makeSUT()
        let habit = Habit(
            title: "Пить воду",
            emoji: "💧",
            theme: .mint,
            goalType: .counter(target: 3, unit: "стак"),
            schedule: .daily,
            createdAt: today
        )
        try container.repository.saveHabit(habit)
        viewModel.load()

        XCTAssertEqual(viewModel.cards.first?.counterProgressText, "0 / 3 стак")

        viewModel.tapDay(habitID: habit.id, dayKey: today)
        XCTAssertEqual(viewModel.cards.first?.todayValue, 1)
        XCTAssertEqual(viewModel.cards.first?.counterProgressText, "1 / 3 стак")
        XCTAssertEqual(viewModel.cards.first?.isCompletedToday, false)

        viewModel.tapDay(habitID: habit.id, dayKey: today)
        XCTAssertEqual(viewModel.cards.first?.todayValue, 2)
        XCTAssertEqual(viewModel.cards.first?.counterProgressText, "2 / 3 стак")

        viewModel.tapDay(habitID: habit.id, dayKey: today)
        XCTAssertEqual(viewModel.cards.first?.todayValue, 3)
        XCTAssertEqual(viewModel.cards.first?.counterProgressText, "3 / 3 стак")
        XCTAssertEqual(viewModel.cards.first?.isCompletedToday, true)

        // Повторное нажатие после достижения цели сбрасывает счётчик на 0.
        viewModel.tapDay(habitID: habit.id, dayKey: today)
        XCTAssertEqual(viewModel.cards.first?.todayValue, 0)
        XCTAssertEqual(viewModel.cards.first?.counterProgressText, "0 / 3 стак")
        XCTAssertEqual(viewModel.cards.first?.isCompletedToday, false)
    }

    func testAdjustTodayCounterClampsAtZero() throws {
        let (container, viewModel, today) = try makeSUT()
        let habit = Habit(
            title: "Читать",
            emoji: "📖",
            theme: .blue,
            goalType: .counter(target: 20, unit: "стр"),
            schedule: .daily,
            createdAt: today
        )
        try container.repository.saveHabit(habit)
        viewModel.load()

        let startRevision = container.dataRevision
        viewModel.adjustTodayCounter(habitID: habit.id, delta: -1)
        XCTAssertEqual(container.dataRevision, startRevision)
        XCTAssertEqual(viewModel.cards.first?.todayValue, 0)

        viewModel.adjustTodayCounter(habitID: habit.id, delta: 5)
        XCTAssertEqual(viewModel.cards.first?.todayValue, 5)
        XCTAssertEqual(viewModel.cards.first?.counterProgressText, "5 / 20 стр")

        viewModel.adjustTodayCounter(habitID: habit.id, delta: -2)
        XCTAssertEqual(viewModel.cards.first?.todayValue, 3)
        XCTAssertEqual(viewModel.cards.first?.counterProgressText, "3 / 20 стр")
    }

    func testSearchAndFilter() throws {
        // 21 октября 2026 — среда.
        let (container, viewModel, today) = try makeSUT()

        let workout = Habit(
            title: "Зарядка",
            emoji: "💪",
            theme: .amber,
            goalType: .binary,
            schedule: .daily,
            createdAt: today,
            sortOrder: 0
        )
        let reading = Habit(
            title: "Чтение",
            emoji: "📖",
            theme: .blue,
            goalType: .counter(target: 20, unit: "стр"),
            schedule: .daily,
            createdAt: today,
            sortOrder: 1
        )
        let running = Habit(
            title: "Бег",
            emoji: "🏃",
            theme: .coral,
            goalType: .binary,
            schedule: .weekdays([.monday, .friday]),
            createdAt: today,
            sortOrder: 2
        )

        try container.repository.saveHabit(workout)
        try container.repository.saveHabit(reading)
        try container.repository.saveHabit(running)
        try container.repository.upsertEntry(habitID: workout.id, dayKey: today, value: 1)

        viewModel.load()

        XCTAssertEqual(viewModel.filteredCards.map(\.habit.title), ["Зарядка", "Чтение", "Бег"])

        viewModel.filter = .dueToday
        XCTAssertEqual(viewModel.filteredCards.map(\.habit.title), ["Зарядка", "Чтение"])

        viewModel.filter = .incompleteToday
        XCTAssertEqual(viewModel.filteredCards.map(\.habit.title), ["Чтение"])

        viewModel.filter = .all
        viewModel.searchText = "чте"
        XCTAssertEqual(viewModel.filteredCards.map(\.habit.title), ["Чтение"])

        viewModel.searchText = "💪"
        XCTAssertEqual(viewModel.filteredCards.map(\.habit.title), ["Зарядка"])

        viewModel.toggleSearch()
        XCTAssertTrue(viewModel.isSearchVisible)
        viewModel.toggleSearch()
        XCTAssertFalse(viewModel.isSearchVisible)
        XCTAssertEqual(viewModel.searchText, "")
    }

    func testSortingByStreakDescendingAndIncompleteTodayFirst() throws {
        let (container, viewModel, today) = try makeSUT()
        let createdAt = container.calendarEngine.addingDays(-10, to: today)

        let habitA = Habit(
            title: "Привычка A",
            emoji: "🅰️",
            theme: .amber,
            goalType: .binary,
            schedule: .daily,
            createdAt: createdAt,
            sortOrder: 0
        )
        let habitB = Habit(
            title: "Привычка B",
            emoji: "🅱️",
            theme: .blue,
            goalType: .binary,
            schedule: .daily,
            createdAt: createdAt,
            sortOrder: 1
        )
        let habitC = Habit(
            title: "Привычка C",
            emoji: "©️",
            theme: .mint,
            goalType: .binary,
            schedule: .daily,
            createdAt: createdAt,
            sortOrder: 2
        )

        try container.repository.saveHabit(habitA)
        try container.repository.saveHabit(habitB)
        try container.repository.saveHabit(habitC)

        // Привычка A: выполнена сегодня + вчера (серия 2).
        try container.repository.upsertEntry(habitID: habitA.id, dayKey: today, value: 1)
        try container.repository.upsertEntry(
            habitID: habitA.id,
            dayKey: container.calendarEngine.addingDays(-1, to: today),
            value: 1
        )

        // Привычка B: не выполнена сегодня, но выполнена за 5 предыдущих дней (живая серия 5).
        for offset in (-5)...(-1) {
            try container.repository.upsertEntry(
                habitID: habitB.id,
                dayKey: container.calendarEngine.addingDays(offset, to: today),
                value: 1
            )
        }

        // Привычка C: не выполнена ни разу (серия 0).
        viewModel.load()

        viewModel.sortOrder = .manual
        XCTAssertEqual(viewModel.filteredCards.map(\.habit.id), [habitA.id, habitB.id, habitC.id])

        viewModel.sortOrder = .streakDescending
        XCTAssertEqual(viewModel.filteredCards.map(\.habit.id), [habitB.id, habitA.id, habitC.id])

        viewModel.sortOrder = .incompleteTodayFirst
        XCTAssertEqual(viewModel.filteredCards.map(\.habit.id), [habitB.id, habitC.id, habitA.id])
    }

    func testCreateFromStarterTemplateAssignsNextSortOrderAndSavesHabit() throws {
        let (container, viewModel, today) = try makeSUT()
        let existing = Habit(
            title: "Существующая",
            emoji: "✨",
            theme: .amber,
            createdAt: today,
            sortOrder: 2
        )
        try container.repository.saveHabit(existing)
        viewModel.load()

        let template = StarterTemplates.quickTemplates[1] // Читать 20 страниц
        let revisionBefore = container.dataRevision

        viewModel.createFromTemplate(template)

        XCTAssertEqual(container.dataRevision, revisionBefore + 1)
        XCTAssertEqual(viewModel.cards.count, 2)

        let createdCard = try XCTUnwrap(viewModel.cards.last)
        XCTAssertEqual(createdCard.habit.title, template.title)
        XCTAssertEqual(createdCard.habit.emoji, template.emoji)
        XCTAssertEqual(createdCard.habit.goalType, template.goalType)
        XCTAssertEqual(createdCard.habit.sortOrder, 3)
        XCTAssertEqual(createdCard.habit.createdAt, today)

        let persisted = try container.repository.fetchHabits(includeArchived: false)
        XCTAssertEqual(persisted.count, 2)
        XCTAssertEqual(persisted.last?.sortOrder, 3)
    }
}
