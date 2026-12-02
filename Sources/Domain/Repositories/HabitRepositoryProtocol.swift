import Foundation

/// Контракт репозитория привычек и отметок выполнения.
protocol HabitRepositoryProtocol: Sendable {
    func fetchHabits(includeArchived: Bool) throws -> [Habit]
    func fetchEntries(for habitID: UUID) throws -> [HabitEntry]
    func fetchEntries(from startDay: DayKey, to endDay: DayKey) throws -> [HabitEntry]
    func saveHabit(_ habit: Habit) throws
    func deleteHabit(id: UUID) throws
    func upsertEntry(habitID: UUID, dayKey: DayKey, value: Int) throws
}
