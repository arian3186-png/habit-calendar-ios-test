import Foundation
import UserNotifications

/// Статус разрешения на отправку локальных уведомлений.
enum NotificationAuthStatus: Equatable, Sendable {
    case notDetermined
    case denied
    case authorized
}

/// Контракт планирования и синхронизации локальных напоминаний для привычек.
protocol NotificationScheduling: Sendable {
    func authorizationStatus() async -> NotificationAuthStatus
    func requestAuthorization() async -> Bool
    func syncReminder(for habit: Habit) async
    func syncAllReminders(for habits: [Habit]) async
    func removeReminder(for habitID: UUID) async
}

/// Планировщик локальных уведомлений поверх `UNUserNotificationCenter`.
final class LocalNotificationService: NotificationScheduling, @unchecked Sendable {
    private static let identifierPrefix = "habit-reminder-"
    private let center: UNUserNotificationCenter

    init(center: UNUserNotificationCenter = .current()) {
        self.center = center
    }

    func authorizationStatus() async -> NotificationAuthStatus {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            return .notDetermined
        case .denied:
            return .denied
        case .authorized, .provisional, .ephemeral:
            return .authorized
        @unknown default:
            return .notDetermined
        }
    }

    func requestAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    func syncReminder(for habit: Habit) async {
        await removeReminder(for: habit.id)

        guard !habit.isArchived,
              let reminder = habit.reminder,
              reminder.isEnabled else {
            return
        }

        let requests = makeNotificationRequests(for: habit, reminder: reminder)
        for request in requests {
            do {
                try await center.add(request)
            } catch {
                // Ошибка регистрации отдельного запроса не должна прерывать остальные напоминания.
                continue
            }
        }
    }

    func syncAllReminders(for habits: [Habit]) async {
        let activeBaseIdentifiers = Set(habits.map { Self.baseIdentifier(for: $0.id) })
        let pendingRequests = await center.pendingNotificationRequests()
        let orphanIdentifiers = pendingRequests
            .map(\.identifier)
            .filter { identifier in
                guard identifier.hasPrefix(Self.identifierPrefix) else { return false }
                return !activeBaseIdentifiers.contains { base in
                    identifier == base || identifier.hasPrefix("\(base)-")
                }
            }

        if !orphanIdentifiers.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: orphanIdentifiers)
        }

        for habit in habits {
            await syncReminder(for: habit)
        }
    }

    func removeReminder(for habitID: UUID) async {
        center.removePendingNotificationRequests(withIdentifiers: Self.allIdentifiers(for: habitID))
    }

    // MARK: - Helpers

    private func makeNotificationRequests(
        for habit: Habit,
        reminder: HabitReminder
    ) -> [UNNotificationRequest] {
        let hour = min(23, max(0, reminder.hour))
        let minute = min(59, max(0, reminder.minute))

        switch habit.schedule {
        case .daily, .weeklyTarget:
            var components = DateComponents()
            components.hour = hour
            components.minute = minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            let request = UNNotificationRequest(
                identifier: Self.baseIdentifier(for: habit.id),
                content: makeContent(for: habit),
                trigger: trigger
            )
            return [request]

        case .weekdays(let days):
            let orderedDays = days.sorted { $0.rawValue < $1.rawValue }
            return orderedDays.map { weekday in
                var components = DateComponents()
                components.weekday = weekday.rawValue
                components.hour = hour
                components.minute = minute
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
                return UNNotificationRequest(
                    identifier: Self.weekdayIdentifier(for: habit.id, weekdayRawValue: weekday.rawValue),
                    content: makeContent(for: habit),
                    trigger: trigger
                )
            }
        }
    }

    private func makeContent(for habit: Habit) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = habit.displayTitle
        content.body = "Время отметить привычку"
        content.sound = .default
        content.userInfo = ["habitID": habit.id.uuidString]
        return content
    }

    private static func baseIdentifier(for habitID: UUID) -> String {
        "\(identifierPrefix)\(habitID.uuidString)"
    }

    private static func weekdayIdentifier(for habitID: UUID, weekdayRawValue: Int) -> String {
        "\(baseIdentifier(for: habitID))-\(weekdayRawValue)"
    }

    private static func allIdentifiers(for habitID: UUID) -> [String] {
        let base = baseIdentifier(for: habitID)
        let weekdayIDs = (1...7).map { "\(base)-\($0)" }
        return [base] + weekdayIDs
    }
}

/// Заглушка сервиса уведомлений для SwiftUI-превью.
struct NoOpNotificationService: NotificationScheduling {
    init() {}

    func authorizationStatus() async -> NotificationAuthStatus {
        .notDetermined
    }

    func requestAuthorization() async -> Bool {
        false
    }

    func syncReminder(for habit: Habit) async {}

    func syncAllReminders(for habits: [Habit]) async {}

    func removeReminder(for habitID: UUID) async {}
}
