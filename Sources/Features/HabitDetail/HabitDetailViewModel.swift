import Foundation
import Observation

/// ViewModel детального экрана привычки: месячный календарь, статистика серий и отметка выполнения.
@Observable
@MainActor
final class HabitDetailViewModel {
    let habitID: UUID
    let container: AppContainer

    private(set) var habit: Habit?
    private(set) var displayedYear: Int
    private(set) var displayedMonth: Int
    private(set) var monthSummary: HabitMonthSummary?
    private(set) var streakSummary: HabitStreakSummary?
    private(set) var todayValue: Int = 0
    private(set) var hasLoaded: Bool = false

    var selectedDayForCounter: DayKey?
    var errorMessage: String?

    init(habitID: UUID, container: AppContainer) {
        self.habitID = habitID
        self.container = container
        let today = container.todayDayKey
        self.displayedYear = today.year
        self.displayedMonth = today.month
        self.selectedDayForCounter = today
    }

    var monthTitle: String {
        container.calendarEngine.monthTitle(year: displayedYear, month: displayedMonth)
    }

    var palette: HabitPalette {
        HabitPalette.resolve(habit?.theme ?? .amber)
    }

    var canGoNextMonth: Bool {
        let today = container.todayDayKey
        return monthSerial(year: displayedYear, month: displayedMonth) < monthSerial(year: today.year, month: today.month)
    }

    var todayCounterText: String? {
        guard let habit else { return nil }
        return HabitFormatting.counterProgressText(value: todayValue, goalType: habit.goalType)
    }

    var bestStreakText: String? {
        guard let streakSummary, streakSummary.best > 0 else { return nil }
        switch streakSummary.unit {
        case .days:
            return "Рекорд: \(streakSummary.best) \(HabitFormatting.pluralDays(streakSummary.best))"
        case .weeks:
            return "Рекорд: \(streakSummary.best) \(HabitFormatting.pluralWeeks(streakSummary.best))"
        }
    }

    /// Загружает привычку и пересчитывает статистику за отображаемый месяц и серии.
    func load() {
        do {
            errorMessage = nil
            let habits = try container.repository.fetchHabits(includeArchived: true)
            guard let loadedHabit = habits.first(where: { $0.id == habitID }) else {
                habit = nil
                monthSummary = nil
                streakSummary = nil
                todayValue = 0
                hasLoaded = true
                return
            }

            let entriesByDay = try fetchEntriesByDay()
            let today = container.todayDayKey

            habit = loadedHabit
            todayValue = entriesByDay[today] ?? 0
            monthSummary = container.progressCalculator.monthSummary(
                habit: loadedHabit,
                year: displayedYear,
                month: displayedMonth,
                entriesByDay: entriesByDay,
                referenceDay: today
            )
            streakSummary = container.streakCalculator.calculate(
                habit: loadedHabit,
                entriesByDay: entriesByDay,
                referenceDay: today
            )
            hasLoaded = true
        } catch {
            errorMessage = error.localizedDescription
            hasLoaded = true
        }
    }

    /// Переключает календарь на предыдущий месяц и обновляет сводку.
    func previousMonth() {
        let shifted = container.calendarEngine.shiftMonth(
            year: displayedYear,
            month: displayedMonth,
            by: -1
        )
        guard shifted.year >= 1900 else { return }
        displayedYear = shifted.year
        displayedMonth = shifted.month
        load()
    }

    /// Переключает календарь на следующий месяц в пределах текущего месяца.
    func nextMonth() {
        guard canGoNextMonth else { return }
        let shifted = container.calendarEngine.shiftMonth(
            year: displayedYear,
            month: displayedMonth,
            by: 1
        )
        displayedYear = shifted.year
        displayedMonth = shifted.month
        load()
    }

    /// Переключает отметку дня (для бинарной цели) или увеличивает счётчик с циклическим сбросом после достижения цели.
    func toggleOrIncrement(dayKey: DayKey) {
        let today = container.todayDayKey
        guard dayKey <= today else { return }

        do {
            errorMessage = nil
            guard let currentHabit = try resolveCurrentHabit() else { return }
            let entriesByDay = try fetchEntriesByDay()
            let currentValue = entriesByDay[dayKey] ?? 0

            let newValue: Int
            switch currentHabit.goalType {
            case .binary:
                newValue = currentHabit.goalType.isCompleted(value: currentValue) ? 0 : 1
            case .counter(let target, _):
                let safeTarget = max(1, target)
                newValue = currentValue >= safeTarget ? 0 : currentValue + 1
            }

            try persistEntryUpdate(
                habit: currentHabit,
                dayKey: dayKey,
                previousValue: currentValue,
                newValue: newValue
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Изменяет значение за сегодняшний день на заданную дельту с учётом типа цели и нижней границы 0.
    func adjustToday(delta: Int) {
        guard delta != 0 else { return }
        let today = container.todayDayKey

        do {
            errorMessage = nil
            guard let currentHabit = try resolveCurrentHabit() else { return }
            let entriesByDay = try fetchEntriesByDay()
            let currentValue = entriesByDay[today] ?? 0

            let newValue: Int
            switch currentHabit.goalType {
            case .binary:
                newValue = delta > 0 ? 1 : 0
            case .counter:
                newValue = max(0, currentValue + delta)
            }

            guard newValue != currentValue else {
                if habit == nil || monthSummary == nil {
                    load()
                }
                return
            }

            try persistEntryUpdate(
                habit: currentHabit,
                dayKey: today,
                previousValue: currentValue,
                newValue: newValue
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Private Helpers

    private func monthSerial(year: Int, month: Int) -> Int {
        year * 12 + month
    }

    private func resolveCurrentHabit() throws -> Habit? {
        if let habit {
            return habit
        }
        let habits = try container.repository.fetchHabits(includeArchived: true)
        return habits.first(where: { $0.id == habitID })
    }

    private func fetchEntriesByDay() throws -> [DayKey: Int] {
        let entries = try container.repository.fetchEntries(for: habitID)
        var map: [DayKey: Int] = [:]
        map.reserveCapacity(entries.count)
        for entry in entries {
            map[entry.dayKey] = max(0, entry.value)
        }
        return map
    }

    private func persistEntryUpdate(
        habit currentHabit: Habit,
        dayKey: DayKey,
        previousValue: Int,
        newValue: Int
    ) throws {
        try container.repository.upsertEntry(habitID: habitID, dayKey: dayKey, value: newValue)

        let wasCompleted = currentHabit.goalType.isCompleted(value: previousValue)
        let isNowCompleted = currentHabit.goalType.isCompleted(value: newValue)
        if isNowCompleted && !wasCompleted {
            container.haptics.notifySuccess()
        } else {
            container.haptics.impactLight()
        }

        container.notifyDataChanged()
        load()
    }
}
