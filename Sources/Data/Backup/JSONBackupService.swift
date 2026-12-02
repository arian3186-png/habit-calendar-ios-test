import Foundation

/// Снимок данных приложения для экспорта и восстановления в формате JSON.
struct HabitBackupSnapshot: Codable, Sendable, Equatable {
    static let currentVersion = 1

    let version: Int
    let exportedAt: Date
    let habits: [Habit]
    let entries: [HabitEntry]

    init(
        version: Int = HabitBackupSnapshot.currentVersion,
        exportedAt: Date,
        habits: [Habit],
        entries: [HabitEntry]
    ) {
        self.version = version
        self.exportedAt = exportedAt
        self.habits = habits
        self.entries = entries
    }
}

/// Ошибки экспорта и импорта JSON-резервной копии.
enum JSONBackupError: LocalizedError, Equatable, Sendable {
    case invalidJSON
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .invalidJSON:
            return "Не удалось прочитать резервную копию: некорректный формат JSON."
        case .unsupportedVersion(let version):
            return "Неподдерживаемая версия резервной копии: \(version)."
        }
    }
}

/// Сервис экспорта и импорта данных привычек в JSON.
struct JSONBackupService: Sendable {
    private struct SnapshotVersionHeader: Decodable {
        let version: Int
    }

    init() {}

    func exportData(from repository: SwiftDataHabitRepository, now: Date = Date()) throws -> Data {
        let habits = try repository.fetchHabits(includeArchived: true)
        let entries = try repository.fetchAllEntries()
        let snapshot = HabitBackupSnapshot(
            version: HabitBackupSnapshot.currentVersion,
            exportedAt: now,
            habits: habits,
            entries: entries
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(snapshot)
    }

    func importData(
        _ data: Data,
        into repository: SwiftDataHabitRepository
    ) throws -> (habitsCount: Int, entriesCount: Int) {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let header: SnapshotVersionHeader
        do {
            header = try decoder.decode(SnapshotVersionHeader.self, from: data)
        } catch {
            throw JSONBackupError.invalidJSON
        }

        guard header.version == HabitBackupSnapshot.currentVersion else {
            throw JSONBackupError.unsupportedVersion(header.version)
        }

        let snapshot: HabitBackupSnapshot
        do {
            snapshot = try decoder.decode(HabitBackupSnapshot.self, from: data)
        } catch {
            throw JSONBackupError.invalidJSON
        }

        let validHabitIDs = Set(snapshot.habits.map(\.id))
        let validEntries = snapshot.entries.filter { entry in
            entry.value > 0 && validHabitIDs.contains(entry.habitID)
        }

        try repository.replaceAll(habits: snapshot.habits, entries: validEntries)
        return (habitsCount: snapshot.habits.count, entriesCount: validEntries.count)
    }
}
