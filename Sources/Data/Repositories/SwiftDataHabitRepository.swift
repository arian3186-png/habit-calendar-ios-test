import Foundation
import SwiftData

/// Ошибки репозитория SwiftData при работе с привычками и отметками.
enum HabitRepositoryError: LocalizedError, Equatable, Sendable {
    case habitNotFound(UUID)

    var errorDescription: String? {
        switch self {
        case .habitNotFound(let id):
            return "Привычка с идентификатором \(id.uuidString) не найдена."
        }
    }
}

/// Реализация репозитория привычек поверх SwiftData.
final class SwiftDataHabitRepository: HabitRepositoryProtocol, @unchecked Sendable {
    let container: ModelContainer

    init(container: ModelContainer) {
        self.container = container
    }

    func fetchHabits(includeArchived: Bool) throws -> [Habit] {
        let context = ModelContext(container)
        let sortDescriptors = [
            SortDescriptor(\HabitRecord.sortOrder, order: .forward),
            SortDescriptor(\HabitRecord.createdAtInt, order: .forward)
        ]

        let descriptor: FetchDescriptor<HabitRecord>
        if includeArchived {
            descriptor = FetchDescriptor<HabitRecord>(sortBy: sortDescriptors)
        } else {
            descriptor = FetchDescriptor<HabitRecord>(
                predicate: #Predicate<HabitRecord> { $0.isArchived == false },
                sortBy: sortDescriptors
            )
        }

        return try context.fetch(descriptor).map(HabitMapper.toDomain)
    }

    func fetchEntries(for habitID: UUID) throws -> [HabitEntry] {
        let context = ModelContext(container)
        guard let habitRecord = try fetchHabitRecord(id: habitID, in: context) else {
            return []
        }

        return habitRecord.entries
            .compactMap(HabitMapper.toDomain)
            .sorted { $0.dayKey < $1.dayKey }
    }

    func fetchEntries(from startDay: DayKey, to endDay: DayKey) throws -> [HabitEntry] {
        guard startDay <= endDay else { return [] }

        let context = ModelContext(container)
        let startInt = startDay.compactInt
        let endInt = endDay.compactInt

        let descriptor = FetchDescriptor<HabitEntryRecord>(
            predicate: #Predicate<HabitEntryRecord> {
                $0.dayInt >= startInt && $0.dayInt <= endInt
            },
            sortBy: [SortDescriptor(\HabitEntryRecord.dayInt, order: .forward)]
        )

        return try context.fetch(descriptor).compactMap(HabitMapper.toDomain)
    }

    func fetchAllEntries() throws -> [HabitEntry] {
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<HabitEntryRecord>(
            sortBy: [SortDescriptor(\HabitEntryRecord.dayInt, order: .forward)]
        )
        return try context.fetch(descriptor).compactMap(HabitMapper.toDomain)
    }

    func saveHabit(_ habit: Habit) throws {
        let context = ModelContext(container)
        if let existing = try fetchHabitRecord(id: habit.id, in: context) {
            HabitMapper.update(existing, from: habit)
        } else {
            let record = HabitMapper.makeRecord(from: habit)
            context.insert(record)
        }
        try context.save()
    }

    func deleteHabit(id: UUID) throws {
        let context = ModelContext(container)
        let targetID = id
        let descriptor = FetchDescriptor<HabitRecord>(
            predicate: #Predicate<HabitRecord> { $0.id == targetID }
        )
        let records = try context.fetch(descriptor)
        guard !records.isEmpty else { return }

        for record in records {
            // Материализуем связь до удаления, чтобы каскад корректно сработал и в in-memory хранилище.
            _ = record.entries.count
            context.delete(record)
        }
        try context.save()
    }

    func upsertEntry(habitID: UUID, dayKey: DayKey, value: Int) throws {
        let context = ModelContext(container)
        let targetDayInt = dayKey.compactInt

        guard let habitRecord = try fetchHabitRecord(id: habitID, in: context) else {
            if value <= 0 {
                return
            }
            throw HabitRepositoryError.habitNotFound(habitID)
        }

        let existingMatches = habitRecord.entries.filter { $0.dayInt == targetDayInt }

        if value <= 0 {
            guard !existingMatches.isEmpty else { return }
            for entry in existingMatches {
                context.delete(entry)
            }
            try context.save()
            return
        }

        if let existing = existingMatches.first {
            existing.value = value
            for duplicate in existingMatches.dropFirst() {
                context.delete(duplicate)
            }
        } else {
            let entryRecord = HabitEntryRecord(
                id: UUID(),
                dayInt: targetDayInt,
                value: value
            )
            context.insert(entryRecord)
            entryRecord.habit = habitRecord
        }

        try context.save()
    }

    func replaceAll(habits: [Habit], entries: [HabitEntry]) throws {
        let context = ModelContext(container)
        try deleteAllRecords(in: context)

        var recordsByID: [UUID: HabitRecord] = [:]
        for habit in habits {
            let record = HabitMapper.makeRecord(from: habit)
            context.insert(record)
            recordsByID[habit.id] = record
        }

        for entry in entries where entry.value > 0 {
            guard let habitRecord = recordsByID[entry.habitID] else { continue }
            let entryRecord = HabitMapper.makeEntryRecord(from: entry)
            context.insert(entryRecord)
            entryRecord.habit = habitRecord
        }

        try context.save()
    }

    func clearAll() throws {
        let context = ModelContext(container)
        try deleteAllRecords(in: context)
        try context.save()
    }

    private func fetchHabitRecord(id: UUID, in context: ModelContext) throws -> HabitRecord? {
        let targetID = id
        var descriptor = FetchDescriptor<HabitRecord>(
            predicate: #Predicate<HabitRecord> { $0.id == targetID }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func deleteAllRecords(in context: ModelContext) throws {
        let entryRecords = try context.fetch(FetchDescriptor<HabitEntryRecord>())
        for entry in entryRecords {
            context.delete(entry)
        }
        let habitRecords = try context.fetch(FetchDescriptor<HabitRecord>())
        for habit in habitRecords {
            context.delete(habit)
        }
    }
}
