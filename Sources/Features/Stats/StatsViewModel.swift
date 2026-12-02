import Foundation
import Observation

/// ViewModel экрана общей статистики по всем активным привычкам.
@Observable
@MainActor
final class StatsViewModel {
    let container: AppContainer

    var selectedPeriod: StatsPeriod = .month
    private(set) var summary: OverallStatsSummary?
    private(set) var hasActiveHabits: Bool = false
    var errorMessage: String?

    private var lastLoadedRevision: Int = -1
    private var lastLoadedDay: DayKey?
    private var lastLoadedPeriod: StatsPeriod?

    init(container: AppContainer) {
        self.container = container
    }

    /// Перезагружает статистику только при изменении данных, календарного дня или выбранного периода.
    func syncIfNeeded() {
        if summary == nil
            || container.dataRevision != lastLoadedRevision
            || container.todayDayKey != lastLoadedDay
            || selectedPeriod != lastLoadedPeriod {
            load()
        }
    }

    /// Переключает анализируемый период и обновляет сводку.
    func selectPeriod(_ period: StatsPeriod) {
        guard selectedPeriod != period else { return }
        selectedPeriod = period
        container.haptics.selectionChanged()
        load()
    }

    /// Загружает активные привычки и историю отметок, пересчитывая общую статистику.
    func load() {
        errorMessage = nil
        do {
            let today = container.todayDayKey
            let habits = try container.repository.fetchHabits(includeArchived: false)
            hasActiveHabits = !habits.isEmpty

            var entriesByHabit: [UUID: [DayKey: Int]] = [:]
            if !habits.isEmpty {
                let activeHabitIDs = Set(habits.map(\.id))
                let entries = try container.repository.fetchEntries(
                    from: DayKey(year: 1970, month: 1, day: 1),
                    to: today
                )
                entriesByHabit.reserveCapacity(activeHabitIDs.count)
                for entry in entries where activeHabitIDs.contains(entry.habitID) {
                    var habitMap = entriesByHabit[entry.habitID, default: [:]]
                    habitMap[entry.dayKey] = max(habitMap[entry.dayKey] ?? 0, entry.value)
                    entriesByHabit[entry.habitID] = habitMap
                }
            }

            summary = container.overallStatsCalculator.calculate(
                habits: habits,
                entriesByHabit: entriesByHabit,
                referenceDay: today,
                periodDays: selectedPeriod.rawValue
            )
            lastLoadedRevision = container.dataRevision
            lastLoadedDay = today
            lastLoadedPeriod = selectedPeriod
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
