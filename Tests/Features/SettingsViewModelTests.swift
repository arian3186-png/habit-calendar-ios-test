import Foundation
import SwiftData
import XCTest
@testable import HabitCalendar

@MainActor
final class SettingsViewModelTests: XCTestCase {
    private struct FixedClock: ClockProviding {
        let now: Date
    }

    private actor MockNotificationService: NotificationScheduling {
        var status: NotificationAuthStatus
        var requestAuthorizationResult: Bool
        private(set) var syncedHabitIDs: [UUID] = []
        private(set) var syncAllCalls: [[Habit]] = []
        private(set) var removedHabitIDs: [UUID] = []

        init(
            status: NotificationAuthStatus = .notDetermined,
            requestAuthorizationResult: Bool = true
        ) {
            self.status = status
            self.requestAuthorizationResult = requestAuthorizationResult
        }

        func authorizationStatus() async -> NotificationAuthStatus {
            status
        }

        func requestAuthorization() async -> Bool {
            status = requestAuthorizationResult ? .authorized : .denied
            return requestAuthorizationResult
        }

        func syncReminder(for habit: Habit) async {
            syncedHabitIDs.append(habit.id)
        }

        func syncAllReminders(for habits: [Habit]) async {
            syncAllCalls.append(habits)
        }

        func removeReminder(for habitID: UUID) async {
            removedHabitIDs.append(habitID)
        }
    }

    private struct SUT {
        let modelContainer: ModelContainer
        let repository: SwiftDataHabitRepository
        let notifications: MockNotificationService
        let appContainer: AppContainer
        let viewModel: SettingsViewModel
    }

    private func makeSUT(
        notificationStatus: NotificationAuthStatus = .notDetermined,
        requestAuthorizationResult: Bool = true
    ) throws -> SUT {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let modelContainer = try ModelContainer(
            for: HabitRecord.self, HabitEntryRecord.self,
            configurations: config
        )
        let repository = SwiftDataHabitRepository(container: modelContainer)
        let engine = CalendarEngine(
            calendar: CalendarEngine.makeDefaultCalendar(
                timeZone: TimeZone(secondsFromGMT: 0)!,
                locale: Locale(identifier: "ru_RU")
            )
        )
        let fixedDate = engine.noonDate(for: DayKey(year: 2026, month: 10, day: 21))
        let notifications = MockNotificationService(
            status: notificationStatus,
            requestAuthorizationResult: requestAuthorizationResult
        )
        let appContainer = AppContainer(
            modelContainer: modelContainer,
            swiftDataRepository: repository,
            calendarEngine: engine,
            clock: FixedClock(now: fixedDate),
            notifications: notifications,
            haptics: NoOpHapticService()
        )
        let viewModel = SettingsViewModel(container: appContainer)
        return SUT(
            modelContainer: modelContainer,
            repository: repository,
            notifications: notifications,
            appContainer: appContainer,
            viewModel: viewModel
        )
    }

    func testLoadCountsActiveAndArchivedHabitsAndNotificationStatus() async throws {
        let sut = try makeSUT(notificationStatus: .authorized)
        let day = DayKey(year: 2026, month: 10, day: 20)

        let active1 = Habit(title: "Зарядка", emoji: "💪", theme: .amber, createdAt: day, isArchived: false, sortOrder: 0)
        let active2 = Habit(title: "Вода", emoji: "💧", theme: .mint, createdAt: day, isArchived: false, sortOrder: 1)
        let archived = Habit(title: "Медитация", emoji: "🧘", theme: .indigo, createdAt: day, isArchived: true, sortOrder: 2)

        try sut.repository.saveHabit(active1)
        try sut.repository.saveHabit(active2)
        try sut.repository.saveHabit(archived)

        await sut.viewModel.load()

        XCTAssertEqual(sut.viewModel.activeCount, 2)
        XCTAssertEqual(sut.viewModel.archivedCount, 1)
        XCTAssertEqual(sut.viewModel.notificationStatus, .authorized)
        XCTAssertEqual(sut.viewModel.archivedHabits, [archived])
        XCTAssertEqual(sut.viewModel.fetchArchivedHabits(), [archived])
    }

    func testRestoreArchivedHabitUnarchivesResyncsReminderAndNotifies() async throws {
        let sut = try makeSUT()
        let day = DayKey(year: 2026, month: 10, day: 20)

        let active = Habit(title: "Зарядка", emoji: "💪", theme: .amber, createdAt: day, isArchived: false, sortOrder: 0)
        let archived = Habit(
            title: "Чтение",
            emoji: "📖",
            theme: .blue,
            goalType: .counter(target: 20, unit: "стр"),
            schedule: .weekdays([.monday, .wednesday, .friday]),
            reminder: HabitReminder(isEnabled: true, hour: 21, minute: 0),
            createdAt: day,
            isArchived: true,
            sortOrder: 1
        )

        try sut.repository.saveHabit(active)
        try sut.repository.saveHabit(archived)
        await sut.viewModel.load()

        let initialRevision = sut.appContainer.dataRevision

        await sut.viewModel.restoreHabit(archived)

        XCTAssertEqual(sut.appContainer.dataRevision, initialRevision + 1)
        XCTAssertEqual(sut.viewModel.activeCount, 2)
        XCTAssertEqual(sut.viewModel.archivedCount, 0)
        XCTAssertTrue(sut.viewModel.archivedHabits.isEmpty)

        let activeHabits = try sut.repository.fetchHabits(includeArchived: false)
        XCTAssertEqual(activeHabits.count, 2)
        let restored = try XCTUnwrap(activeHabits.first { $0.id == archived.id })
        XCTAssertFalse(restored.isArchived)
        XCTAssertEqual(restored.reminder, archived.reminder)

        let syncedIDs = await sut.notifications.syncedHabitIDs
        XCTAssertEqual(syncedIDs, [archived.id])
    }

    func testDeleteHabitPermanentlyRemovesHabitEntriesAndReminder() async throws {
        let sut = try makeSUT()
        let day1 = DayKey(year: 2026, month: 10, day: 19)
        let day2 = DayKey(year: 2026, month: 10, day: 20)

        let active = Habit(title: "Вода", emoji: "💧", theme: .mint, createdAt: day1, isArchived: false, sortOrder: 0)
        let archived = Habit(title: "Старая цель", emoji: "📦", theme: .coral, createdAt: day1, isArchived: true, sortOrder: 1)

        try sut.repository.saveHabit(active)
        try sut.repository.saveHabit(archived)
        try sut.repository.upsertEntry(habitID: active.id, dayKey: day1, value: 1)
        try sut.repository.upsertEntry(habitID: archived.id, dayKey: day1, value: 1)
        try sut.repository.upsertEntry(habitID: archived.id, dayKey: day2, value: 1)

        await sut.viewModel.load()
        let initialRevision = sut.appContainer.dataRevision

        await sut.viewModel.deleteHabitPermanently(id: archived.id)

        XCTAssertEqual(sut.appContainer.dataRevision, initialRevision + 1)
        XCTAssertEqual(sut.viewModel.activeCount, 1)
        XCTAssertEqual(sut.viewModel.archivedCount, 0)
        XCTAssertTrue(sut.viewModel.archivedHabits.isEmpty)

        XCTAssertEqual(try sut.repository.fetchHabits(includeArchived: true), [active])
        XCTAssertTrue(try sut.repository.fetchEntries(for: archived.id).isEmpty)
        XCTAssertEqual(try sut.repository.fetchAllEntries().count, 1)

        let removedIDs = await sut.notifications.removedHabitIDs
        XCTAssertEqual(removedIDs, [archived.id])
    }

    func testPrepareExportAndImportBackupRoundTrip() async throws {
        let sut = try makeSUT()
        let day1 = DayKey(year: 2026, month: 10, day: 18)
        let day2 = DayKey(year: 2026, month: 10, day: 19)

        let habit1 = Habit(
            title: "Зарядка",
            emoji: "💪",
            theme: .amber,
            reminder: HabitReminder(isEnabled: true, hour: 8, minute: 30),
            createdAt: day1,
            isArchived: false,
            sortOrder: 0
        )
        let habit2 = Habit(
            title: "Архивная",
            emoji: "📚",
            theme: .violet,
            goalType: .counter(target: 10, unit: "стр"),
            schedule: .weeklyTarget(daysPerWeek: 4),
            createdAt: day1,
            isArchived: true,
            sortOrder: 1
        )

        try sut.repository.saveHabit(habit1)
        try sut.repository.saveHabit(habit2)
        try sut.repository.upsertEntry(habitID: habit1.id, dayKey: day1, value: 1)
        try sut.repository.upsertEntry(habitID: habit2.id, dayKey: day2, value: 7)

        sut.viewModel.prepareExport()

        XCTAssertTrue(sut.viewModel.isShowingExporter)
        let document = try XCTUnwrap(sut.viewModel.exportDocument)
        XCTAssertFalse(document.data.isEmpty)

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("habit-backup-\(UUID().uuidString).json")
        try document.data.write(to: tempURL, options: .atomic)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: tempURL)
        }

        try sut.repository.clearAll()
        await sut.viewModel.load()
        XCTAssertEqual(sut.viewModel.activeCount, 0)
        XCTAssertEqual(sut.viewModel.archivedCount, 0)

        let revisionBeforeImport = sut.appContainer.dataRevision

        await sut.viewModel.importBackup(from: tempURL)

        XCTAssertEqual(sut.appContainer.dataRevision, revisionBeforeImport + 1)
        XCTAssertEqual(sut.viewModel.activeCount, 1)
        XCTAssertEqual(sut.viewModel.archivedCount, 1)
        XCTAssertEqual(try sut.repository.fetchHabits(includeArchived: true), [habit1, habit2])
        XCTAssertEqual(try sut.repository.fetchAllEntries().count, 2)
        XCTAssertEqual(sut.viewModel.statusAlertTitle, "Импорт завершён")
        XCTAssertEqual(sut.viewModel.statusAlertMessage, "Восстановлено привычек: 2, отметок: 2.")

        let syncCalls = await sut.notifications.syncAllCalls
        XCTAssertEqual(syncCalls.count, 1)
        XCTAssertEqual(syncCalls.first?.count, 2)
    }

    func testImportBackupRejectsInvalidJSONAndPreservesExistingData() async throws {
        let sut = try makeSUT()
        let existing = Habit(
            title: "Пить воду",
            emoji: "💧",
            theme: .mint,
            createdAt: DayKey(year: 2026, month: 10, day: 20)
        )
        try sut.repository.saveHabit(existing)
        await sut.viewModel.load()

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("invalid-backup-\(UUID().uuidString).json")
        try Data("not valid json".utf8).write(to: tempURL, options: .atomic)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: tempURL)
        }

        await sut.viewModel.importBackup(from: tempURL)

        XCTAssertEqual(try sut.repository.fetchHabits(includeArchived: true), [existing])
        XCTAssertEqual(sut.viewModel.activeCount, 1)
        XCTAssertEqual(sut.viewModel.statusAlertTitle, "Ошибка импорта")
    }

    func testResetAllDataClearsRepositoryRemovesRemindersAndRefreshesCounts() async throws {
        let sut = try makeSUT()
        let day = DayKey(year: 2026, month: 10, day: 20)

        let active = Habit(title: "Зарядка", emoji: "💪", theme: .amber, createdAt: day, isArchived: false, sortOrder: 0)
        let archived = Habit(title: "Архив", emoji: "📦", theme: .blue, createdAt: day, isArchived: true, sortOrder: 1)

        try sut.repository.saveHabit(active)
        try sut.repository.saveHabit(archived)
        try sut.repository.upsertEntry(habitID: active.id, dayKey: day, value: 1)
        await sut.viewModel.load()

        let initialRevision = sut.appContainer.dataRevision

        await sut.viewModel.resetAllData()

        XCTAssertTrue(try sut.repository.fetchHabits(includeArchived: true).isEmpty)
        XCTAssertTrue(try sut.repository.fetchAllEntries().isEmpty)
        XCTAssertEqual(sut.viewModel.activeCount, 0)
        XCTAssertEqual(sut.viewModel.archivedCount, 0)
        XCTAssertTrue(sut.viewModel.archivedHabits.isEmpty)
        XCTAssertEqual(sut.appContainer.dataRevision, initialRevision + 1)

        let syncCalls = await sut.notifications.syncAllCalls
        XCTAssertEqual(syncCalls.last, [])
    }

    func testAddStarterTemplatesAppendsMissingTemplatesWithoutDuplication() async throws {
        let sut = try makeSUT()
        let existing = Habit(
            title: "Зарядка",
            emoji: "💪",
            theme: .amber,
            createdAt: DayKey(year: 2026, month: 10, day: 15),
            sortOrder: 0
        )
        try sut.repository.saveHabit(existing)

        await sut.viewModel.addStarterTemplates()

        let afterFirstAdd = try sut.repository.fetchHabits(includeArchived: true)
        XCTAssertEqual(afterFirstAdd.count, StarterTemplates.quickTemplates.count)
        XCTAssertEqual(sut.viewModel.activeCount, StarterTemplates.quickTemplates.count)
        XCTAssertEqual(sut.viewModel.statusAlertTitle, "Шаблоны добавлены")

        await sut.viewModel.addStarterTemplates()

        let afterSecondAdd = try sut.repository.fetchHabits(includeArchived: true)
        XCTAssertEqual(afterSecondAdd.count, StarterTemplates.quickTemplates.count)
        XCTAssertEqual(sut.viewModel.statusAlertTitle, "Шаблоны уже добавлены")
    }

    func testRequestNotificationsSyncsRemindersWhenAuthorized() async throws {
        let sut = try makeSUT(notificationStatus: .notDetermined, requestAuthorizationResult: true)
        let habit = Habit(
            title: "Зарядка",
            emoji: "💪",
            theme: .amber,
            reminder: HabitReminder(isEnabled: true, hour: 9, minute: 0),
            createdAt: DayKey(year: 2026, month: 10, day: 20)
        )
        try sut.repository.saveHabit(habit)

        await sut.viewModel.requestNotifications()

        XCTAssertEqual(sut.viewModel.notificationStatus, .authorized)
        let syncCalls = await sut.notifications.syncAllCalls
        XCTAssertEqual(syncCalls, [[habit]])
    }
}
