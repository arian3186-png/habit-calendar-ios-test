import Foundation
import Observation
import SwiftData

/// Главный DI-контейнер приложения с зависимостями для всех экранов.
@Observable
@MainActor
final class AppContainer {
    let modelContainer: ModelContainer
    let repository: HabitRepositoryProtocol
    let swiftDataRepository: SwiftDataHabitRepository
    let calendarEngine: CalendarEngine
    let streakCalculator: StreakCalculator
    let progressCalculator: ProgressCalculator
    let clock: ClockProviding
    let notifications: NotificationScheduling
    let haptics: HapticsProviding
    let backupService: JSONBackupService
    let seedService: SeedDataService

    /// Инкрементируется при любой мутации данных, чтобы открытые экраны/списки мгновенно обновлялись.
    private(set) var dataRevision: Int = 0

    init(
        modelContainer: ModelContainer,
        swiftDataRepository: SwiftDataHabitRepository,
        repository: HabitRepositoryProtocol? = nil,
        calendarEngine: CalendarEngine = CalendarEngine(),
        clock: ClockProviding = SystemClock(),
        notifications: NotificationScheduling = LocalNotificationService(),
        haptics: HapticsProviding = UIKitHapticService(),
        backupService: JSONBackupService = JSONBackupService(),
        seedService: SeedDataService = SeedDataService()
    ) {
        self.modelContainer = modelContainer
        self.swiftDataRepository = swiftDataRepository
        self.repository = repository ?? swiftDataRepository
        self.calendarEngine = calendarEngine
        self.streakCalculator = StreakCalculator(calendarEngine: calendarEngine)
        self.progressCalculator = ProgressCalculator(calendarEngine: calendarEngine)
        self.clock = clock
        self.notifications = notifications
        self.haptics = haptics
        self.backupService = backupService
        self.seedService = seedService
    }

    var todayDayKey: DayKey {
        calendarEngine.dayKey(for: clock.now)
    }

    func notifyDataChanged() {
        dataRevision &+= 1
    }

    func prepareInitialData() {
        try? seedService.seedIfNeeded(
            into: repository,
            referenceDay: todayDayKey,
            calendarEngine: calendarEngine
        )
    }

    func syncAllReminders() async {
        guard let habits = try? repository.fetchHabits(includeArchived: true) else { return }
        await notifications.syncAllReminders(for: habits)
    }

    static func makeLive() -> AppContainer {
        let schema = Schema(versionedSchema: HabitSchemaV1.self)
        let container: ModelContainer
        do {
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            container = try ModelContainer(
                for: schema,
                migrationPlan: HabitMigrationPlan.self,
                configurations: [config]
            )
        } catch {
            // Запасной вариант, чтобы приложение не падало при повреждении локальной базы.
            let fallbackConfig = ModelConfiguration(isStoredInMemoryOnly: true)
            container = (try? ModelContainer(
                for: HabitRecord.self, HabitEntryRecord.self,
                configurations: fallbackConfig
            )) ?? {
                preconditionFailure("Unable to create SwiftData ModelContainer: \(error)")
            }()
        }

        let repo = SwiftDataHabitRepository(container: container)
        let appContainer = AppContainer(
            modelContainer: container,
            swiftDataRepository: repo
        )
        appContainer.prepareInitialData()
        return appContainer
    }

    static func makePreview() -> AppContainer {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(
            for: HabitRecord.self, HabitEntryRecord.self,
            configurations: config
        )
        let repo = SwiftDataHabitRepository(container: container)
        let engine = CalendarEngine()
        let today = engine.dayKey(for: Date())
        let seed = StarterTemplates.starterSeed(referenceDay: today, calendarEngine: engine)
        try? repo.replaceAll(habits: seed.habits, entries: seed.entries)

        return AppContainer(
            modelContainer: container,
            swiftDataRepository: repo,
            calendarEngine: engine,
            notifications: NoOpNotificationService(),
            haptics: NoOpHapticService()
        )
    }
}
