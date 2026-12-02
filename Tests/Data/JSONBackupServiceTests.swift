import SwiftData
import XCTest
@testable import HabitCalendar

final class JSONBackupServiceTests: XCTestCase {
    private var container: ModelContainer!
    private var repository: SwiftDataHabitRepository!
    private var backupService: JSONBackupService!

    override func setUpWithError() throws {
        try super.setUpWithError()
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(
            for: HabitRecord.self, HabitEntryRecord.self,
            configurations: config
        )
        repository = SwiftDataHabitRepository(container: container)
        backupService = JSONBackupService()
    }

    override func tearDownWithError() throws {
        backupService = nil
        repository = nil
        container = nil
        try super.tearDownWithError()
    }

    func testExportClearAndImportRoundTripRestoresHabitsAndEntries() throws {
        let day1 = DayKey(year: 2026, month: 10, day: 18)
        let day2 = DayKey(year: 2026, month: 10, day: 19)
        let day3 = DayKey(year: 2026, month: 10, day: 20)

        let habit1 = Habit(
            title: "Зарядка",
            emoji: "💪",
            theme: .amber,
            goalType: .binary,
            schedule: .daily,
            reminder: HabitReminder(isEnabled: true, hour: 8, minute: 30),
            createdAt: day1,
            isArchived: false,
            sortOrder: 0
        )
        let habit2 = Habit(
            title: "Читать 20 страниц",
            emoji: "📖",
            theme: .blue,
            goalType: .counter(target: 20, unit: "стр"),
            schedule: .weekdays([.monday, .wednesday, .friday]),
            reminder: nil,
            createdAt: day1,
            isArchived: false,
            sortOrder: 1
        )
        let habit3 = Habit(
            title: "Тренировка",
            emoji: "🏋️",
            theme: .coral,
            goalType: .binary,
            schedule: .weeklyTarget(daysPerWeek: 3),
            reminder: nil,
            createdAt: day2,
            isArchived: true,
            sortOrder: 2
        )

        try repository.saveHabit(habit1)
        try repository.saveHabit(habit2)
        try repository.saveHabit(habit3)

        try repository.upsertEntry(habitID: habit1.id, dayKey: day1, value: 1)
        try repository.upsertEntry(habitID: habit1.id, dayKey: day2, value: 1)
        try repository.upsertEntry(habitID: habit2.id, dayKey: day2, value: 15)
        try repository.upsertEntry(habitID: habit3.id, dayKey: day3, value: 1)

        let expectedHabits = try repository.fetchHabits(includeArchived: true)
        let expectedEntries = try repository.fetchAllEntries()
        let exportDate = Date(timeIntervalSince1970: 1_792_584_000)

        let exportedData = try backupService.exportData(from: repository, now: exportDate)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decodedSnapshot = try decoder.decode(HabitBackupSnapshot.self, from: exportedData)
        XCTAssertEqual(decodedSnapshot.version, 1)
        XCTAssertEqual(decodedSnapshot.exportedAt, exportDate)

        try repository.clearAll()
        XCTAssertTrue(try repository.fetchHabits(includeArchived: true).isEmpty)
        XCTAssertTrue(try repository.fetchAllEntries().isEmpty)

        let summary = try backupService.importData(exportedData, into: repository)
        XCTAssertEqual(summary.habitsCount, expectedHabits.count)
        XCTAssertEqual(summary.entriesCount, expectedEntries.count)

        let restoredHabits = try repository.fetchHabits(includeArchived: true)
        let restoredEntries = try repository.fetchAllEntries()

        XCTAssertEqual(restoredHabits, expectedHabits)
        XCTAssertEqual(
            Set(restoredEntries),
            Set(expectedEntries)
        )
    }

    func testImportRejectsInvalidJSONWithoutClearingExistingData() throws {
        let existingHabit = Habit(
            title: "Вода",
            emoji: "💧",
            theme: .mint,
            createdAt: DayKey(year: 2026, month: 10, day: 20)
        )
        try repository.saveHabit(existingHabit)

        XCTAssertThrowsError(
            try backupService.importData(Data("not a valid json".utf8), into: repository)
        ) { error in
            XCTAssertEqual(error as? JSONBackupError, .invalidJSON)
        }

        XCTAssertThrowsError(
            try backupService.importData(Data(), into: repository)
        ) { error in
            XCTAssertEqual(error as? JSONBackupError, .invalidJSON)
        }

        XCTAssertEqual(try repository.fetchHabits(includeArchived: true), [existingHabit])
    }

    func testImportRejectsUnsupportedVersionWithoutClearingExistingData() throws {
        let existingHabit = Habit(
            title: "Без сладкого",
            emoji: "🍩",
            theme: .violet,
            createdAt: DayKey(year: 2026, month: 10, day: 20)
        )
        try repository.saveHabit(existingHabit)

        let futureSnapshot = HabitBackupSnapshot(
            version: 2,
            exportedAt: Date(timeIntervalSince1970: 1_792_584_000),
            habits: [],
            entries: []
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let futureData = try encoder.encode(futureSnapshot)

        XCTAssertThrowsError(
            try backupService.importData(futureData, into: repository)
        ) { error in
            XCTAssertEqual(error as? JSONBackupError, .unsupportedVersion(2))
        }

        let partialVersionData = Data(#"{"version":99,"unknown":true}"#.utf8)
        XCTAssertThrowsError(
            try backupService.importData(partialVersionData, into: repository)
        ) { error in
            XCTAssertEqual(error as? JSONBackupError, .unsupportedVersion(99))
        }

        XCTAssertEqual(try repository.fetchHabits(includeArchived: true), [existingHabit])
    }
}
