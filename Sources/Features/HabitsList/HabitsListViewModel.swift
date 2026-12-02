import Foundation
import Observation

/// Варианты сортировки списка привычек на главном экране.
enum HabitSortOrder: String, CaseIterable, Identifiable, Sendable {
    case manual = "По порядку"
    case streakDescending = "По серии"
    case completionDescending = "По % за месяц"
    case incompleteTodayFirst = "Сначала невыполненные"

    var id: String { rawValue }
    var title: String { rawValue }
}

/// Фильтры списка привычек на главном экране.
enum HabitFilter: String, CaseIterable, Identifiable, Sendable {
    case all = "Все"
    case dueToday = "На сегодня"
    case incompleteToday = "Осталось сегодня"

    var id: String { rawValue }
    var title: String { rawValue }
}

/// Модель представления карточки привычки для экрана списка.
struct HabitCardPresentation: Identifiable, Hashable, Sendable {
    let habit: Habit
    let theme: HabitThemeToken
    let weekDays: [HabitWeekDayState]
    let streakSummary: HabitStreakSummary
    let monthSummary: HabitMonthSummary
    let todayValue: Int
    let isScheduledToday: Bool
    let streakText: String
    let summaryText: String
    let counterProgressText: String?

    var id: UUID { habit.id }

    var isCompletedToday: Bool {
        habit.goalType.isCompleted(value: todayValue)
    }

    var palette: HabitPalette {
        HabitPalette.resolve(theme)
    }
}

/// ViewModel главного экрана со списком привычек, фильтрацией, сортировкой и быстрыми отметками.
@Observable
@MainActor
final class HabitsListViewModel {
    let container: AppContainer

    private(set) var cards: [HabitCardPresentation] = []
    var searchText: String = ""
    var sortOrder: HabitSortOrder = .manual
    var filter: HabitFilter = .all
    var isSearchVisible: Bool = false
    var errorMessage: String?

    init(container: AppContainer) {
        self.container = container
    }

    /// Отфильтрованные и отсортированные карточки для отображения в списке.
    var filteredCards: [HabitCardPresentation] {
        var result = cards

        switch filter {
        case .all:
            break
        case .dueToday:
            result = result.filter(\.isScheduledToday)
        case .incompleteToday:
            result = result.filter { $0.isScheduledToday && !$0.isCompletedToday }
        }

        let trimmedQuery = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedQuery.isEmpty {
            result = result.filter { card in
                card.habit.title.localizedCaseInsensitiveContains(trimmedQuery) ||
                card.habit.emoji.localizedCaseInsensitiveContains(trimmedQuery) ||
                card.habit.displayTitle.localizedCaseInsensitiveContains(trimmedQuery)
            }
        }

        return sortCards(result)
    }

    /// Загружает активные привычки и пересчитывает презентационные данные карточек.
    func load() {
        errorMessage = nil
        do {
            let habits = try container.repository.fetchHabits(includeArchived: false)
            guard !habits.isEmpty else {
                cards = []
                return
            }

            let today = container.todayDayKey
            let entries = try container.repository.fetchEntries(
                from: DayKey(year: 1970, month: 1, day: 1),
                to: today
            )
            var entriesByHabit: [UUID: [DayKey: Int]] = [:]
            for entry in entries {
                var habitMap = entriesByHabit[entry.habitID, default: [:]]
                habitMap[entry.dayKey] = max(habitMap[entry.dayKey] ?? 0, entry.value)
                entriesByHabit[entry.habitID] = habitMap
            }

            cards = habits.map { habit in
                makePresentation(
                    habit: habit,
                    entriesByDay: entriesByHabit[habit.id] ?? [:],
                    today: today
                )
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Обрабатывает нажатие на кружок дня в 7-дневной ленте карточки.
    func tapDay(habitID: UUID, dayKey: DayKey) {
        let today = container.todayDayKey
        guard dayKey <= today,
              let card = cards.first(where: { $0.habit.id == habitID }) else {
            return
        }

        errorMessage = nil
        do {
            let currentValue = try entryValue(habitID: habitID, dayKey: dayKey, card: card)
            let nextValue: Int

            switch card.habit.goalType {
            case .binary:
                nextValue = currentValue > 0 ? 0 : 1
                try container.repository.upsertEntry(habitID: habitID, dayKey: dayKey, value: nextValue)
                if nextValue > 0 {
                    container.haptics.notifySuccess()
                } else {
                    container.haptics.impactLight()
                }

            case .counter(let target, _):
                let safeTarget = max(1, target)
                nextValue = currentValue >= safeTarget ? 0 : currentValue + 1
                try container.repository.upsertEntry(habitID: habitID, dayKey: dayKey, value: nextValue)
                if nextValue == 0 {
                    container.haptics.impactLight()
                } else if nextValue >= safeTarget {
                    container.haptics.notifySuccess()
                } else {
                    container.haptics.impactLight()
                }
            }

            container.notifyDataChanged()
            load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Изменяет значение счётчика на сегодняшний день на заданное смещение.
    func adjustTodayCounter(habitID: UUID, delta: Int) {
        guard delta != 0,
              let card = cards.first(where: { $0.habit.id == habitID }) else {
            return
        }

        let today = container.todayDayKey
        let currentValue = card.todayValue
        let nextValue = max(0, currentValue + delta)
        guard nextValue != currentValue else { return }

        errorMessage = nil
        do {
            try container.repository.upsertEntry(
                habitID: habitID,
                dayKey: today,
                value: nextValue
            )

            let wasCompleted = card.habit.goalType.isCompleted(value: currentValue)
            let isNowCompleted = card.habit.goalType.isCompleted(value: nextValue)
            if !wasCompleted && isNowCompleted {
                container.haptics.notifySuccess()
            } else {
                container.haptics.impactLight()
            }

            container.notifyDataChanged()
            load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Создаёт новую привычку из стартового шаблона и добавляет её в конец списка.
    func createFromTemplate(_ template: StarterTemplate) {
        errorMessage = nil
        do {
            let existingHabits = try container.repository.fetchHabits(includeArchived: true)
            let nextSortOrder = (existingHabits.map(\.sortOrder).max() ?? -1) + 1
            let newHabit = template.makeHabit(
                createdAt: container.todayDayKey,
                sortOrder: nextSortOrder
            )
            try container.repository.saveHabit(newHabit)
            container.haptics.notifySuccess()
            container.notifyDataChanged()
            load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Переключает видимость строки поиска, очищая запрос при сворачивании.
    func toggleSearch() {
        isSearchVisible.toggle()
        if !isSearchVisible {
            searchText = ""
        }
    }

    // MARK: - Helpers

    private func makePresentation(
        habit: Habit,
        entriesByDay: [DayKey: Int],
        today: DayKey
    ) -> HabitCardPresentation {
        let weekDays = container.progressCalculator.weekStrip(
            habit: habit,
            entriesByDay: entriesByDay,
            referenceDay: today,
            length: 7
        )
        let streakSummary = container.streakCalculator.calculate(
            habit: habit,
            entriesByDay: entriesByDay,
            referenceDay: today
        )
        let monthSummary = container.progressCalculator.monthSummary(
            habit: habit,
            year: today.year,
            month: today.month,
            entriesByDay: entriesByDay,
            referenceDay: today
        )
        let todayValue = max(0, entriesByDay[today] ?? 0)
        let todayWeekday = container.calendarEngine.weekday(for: today)
        let isScheduledToday = habit.schedule.isScheduled(on: todayWeekday)

        return HabitCardPresentation(
            habit: habit,
            theme: habit.theme,
            weekDays: weekDays,
            streakSummary: streakSummary,
            monthSummary: monthSummary,
            todayValue: todayValue,
            isScheduledToday: isScheduledToday,
            streakText: HabitFormatting.streakText(for: streakSummary),
            summaryText: HabitFormatting.monthSummarySentence(for: monthSummary),
            counterProgressText: HabitFormatting.counterProgressText(
                value: todayValue,
                goalType: habit.goalType
            )
        )
    }

    private func entryValue(
        habitID: UUID,
        dayKey: DayKey,
        card: HabitCardPresentation
    ) throws -> Int {
        if let weekDay = card.weekDays.first(where: { $0.dayKey == dayKey }) {
            return weekDay.value
        }
        let entries = try container.repository.fetchEntries(from: dayKey, to: dayKey)
        return max(0, entries.first(where: { $0.habitID == habitID })?.value ?? 0)
    }

    private func sortCards(_ items: [HabitCardPresentation]) -> [HabitCardPresentation] {
        switch sortOrder {
        case .manual:
            return items.sorted(by: compareManual)

        case .streakDescending:
            return items.sorted { lhs, rhs in
                if lhs.streakSummary.current != rhs.streakSummary.current {
                    return lhs.streakSummary.current > rhs.streakSummary.current
                }
                return compareManual(lhs, rhs)
            }

        case .completionDescending:
            return items.sorted { lhs, rhs in
                if lhs.monthSummary.completionPercent != rhs.monthSummary.completionPercent {
                    return lhs.monthSummary.completionPercent > rhs.monthSummary.completionPercent
                }
                if lhs.monthSummary.completedCount != rhs.monthSummary.completedCount {
                    return lhs.monthSummary.completedCount > rhs.monthSummary.completedCount
                }
                return compareManual(lhs, rhs)
            }

        case .incompleteTodayFirst:
            return items.sorted { lhs, rhs in
                let lhsRank = incompleteSortRank(for: lhs)
                let rhsRank = incompleteSortRank(for: rhs)
                if lhsRank != rhsRank {
                    return lhsRank < rhsRank
                }
                return compareManual(lhs, rhs)
            }
        }
    }

    private func incompleteSortRank(for card: HabitCardPresentation) -> Int {
        if card.isScheduledToday && !card.isCompletedToday {
            return 0
        }
        if !card.isScheduledToday && !card.isCompletedToday {
            return 1
        }
        return 2
    }

    private func compareManual(_ lhs: HabitCardPresentation, _ rhs: HabitCardPresentation) -> Bool {
        if lhs.habit.sortOrder != rhs.habit.sortOrder {
            return lhs.habit.sortOrder < rhs.habit.sortOrder
        }
        if lhs.habit.createdAt != rhs.habit.createdAt {
            return lhs.habit.createdAt < rhs.habit.createdAt
        }
        return lhs.habit.id.uuidString < rhs.habit.id.uuidString
    }
}
