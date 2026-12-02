import Foundation
import Observation
import SwiftUI
import UniformTypeIdentifiers

/// Документ резервной копии привычек в формате JSON для экспорта через `fileExporter`.
struct HabitBackupDocument: FileDocument, Sendable {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let fileData = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = fileData
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// ViewModel экрана настроек, резервного копирования и управления архивом привычек.
@Observable
@MainActor
final class SettingsViewModel {
    let container: AppContainer

    var notificationStatus: NotificationAuthStatus = .notDetermined
    var archivedCount: Int = 0
    var activeCount: Int = 0
    private(set) var archivedHabits: [Habit] = []

    var exportDocument: HabitBackupDocument?
    var isShowingExporter: Bool = false
    var isShowingImporter: Bool = false

    var statusAlertTitle: String?
    var statusAlertMessage: String?

    init(container: AppContainer) {
        self.container = container
    }

    /// Имя файла по умолчанию для экспортируемой резервной копии.
    var defaultExportFilename: String {
        let formatter = DateFormatter()
        formatter.calendar = container.calendarEngine.calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = container.calendarEngine.calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        let datePart = formatter.string(from: container.clock.now)
        return "HabitCalendar-\(datePart)"
    }

    /// Загружает статистику привычек, список архива и текущий статус уведомлений.
    func load() async {
        refreshHabitCounts()
        notificationStatus = await container.notifications.authorizationStatus()
    }

    /// Запрашивает разрешение на уведомления и синхронизирует напоминания при успехе.
    func requestNotifications() async {
        let granted = await container.notifications.requestAuthorization()
        notificationStatus = await container.notifications.authorizationStatus()
        if granted || notificationStatus == .authorized {
            await container.syncAllReminders()
        }
    }

    /// Формирует JSON-снимок и открывает системный диалог сохранения файла.
    func prepareExport() {
        do {
            let data = try container.backupService.exportData(
                from: container.swiftDataRepository,
                now: container.clock.now
            )
            exportDocument = HabitBackupDocument(data: data)
            isShowingExporter = true
        } catch {
            showAlert(
                title: "Ошибка экспорта",
                message: error.localizedDescription
            )
        }
    }

    /// Обрабатывает результат системного экспорта файла.
    func handleExportResult(_ result: Result<URL, Error>) {
        exportDocument = nil
        switch result {
        case .success:
            container.haptics.notifySuccess()
            showAlert(
                title: "Экспорт завершён",
                message: "Резервная копия успешно сохранена в формате JSON."
            )
        case .failure(let error):
            guard !isUserCancelledError(error) else { return }
            showAlert(
                title: "Ошибка экспорта",
                message: error.localizedDescription
            )
        }
    }

    /// Импортирует резервную копию из выбранного JSON-файла, заменяя текущие данные.
    func importBackup(from url: URL) async {
        let didStartAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if didStartAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let data = try Data(contentsOf: url)
            let summary = try container.backupService.importData(
                data,
                into: container.swiftDataRepository
            )
            await container.syncAllReminders()
            container.notifyDataChanged()
            refreshHabitCounts()
            container.haptics.notifySuccess()
            showAlert(
                title: "Импорт завершён",
                message: "Восстановлено привычек: \(summary.habitsCount), отметок: \(summary.entriesCount)."
            )
        } catch {
            showAlert(
                title: "Ошибка импорта",
                message: error.localizedDescription
            )
        }
    }

    /// Обрабатывает ошибку выбора файла при импорте.
    func handleImportError(_ error: Error) {
        guard !isUserCancelledError(error) else { return }
        showAlert(
            title: "Ошибка импорта",
            message: error.localizedDescription
        )
    }

    /// Добавляет отсутствующие базовые шаблоны привычек без дублирования существующих.
    func addStarterTemplates() async {
        do {
            let existingHabits = try container.repository.fetchHabits(includeArchived: true)
            let existingTitles = Set(
                existingHabits.map {
                    $0.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                }
            )
            var nextSortOrder = (existingHabits.map(\.sortOrder).max() ?? -1) + 1
            let today = container.todayDayKey
            var addedCount = 0

            for template in StarterTemplates.quickTemplates {
                let normalizedTitle = template.title
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .lowercased()
                guard !existingTitles.contains(normalizedTitle) else { continue }

                let habit = template.makeHabit(createdAt: today, sortOrder: nextSortOrder)
                try container.repository.saveHabit(habit)
                nextSortOrder += 1
                addedCount += 1
            }

            guard addedCount > 0 else {
                showAlert(
                    title: "Шаблоны уже добавлены",
                    message: "Все базовые шаблоны привычек уже присутствуют в приложении."
                )
                return
            }

            container.notifyDataChanged()
            await load()
            container.haptics.notifySuccess()
            showAlert(
                title: "Шаблоны добавлены",
                message: "Добавлено новых привычек: \(addedCount)."
            )
        } catch {
            showAlert(
                title: "Не удалось добавить шаблоны",
                message: error.localizedDescription
            )
        }
    }

    /// Полностью очищает базу привычек, отметок и запланированных напоминаний.
    func resetAllData() async {
        do {
            try container.swiftDataRepository.clearAll()
            await container.notifications.syncAllReminders(for: [])
            container.notifyDataChanged()
            refreshHabitCounts()
            container.haptics.notifySuccess()
            showAlert(
                title: "Данные удалены",
                message: "Все привычки, отметки и напоминания полностью удалены."
            )
        } catch {
            showAlert(
                title: "Ошибка удаления",
                message: error.localizedDescription
            )
        }
    }

    /// Возвращает актуальный список архивных привычек и синхронизирует счётчики.
    @discardableResult
    func fetchArchivedHabits() -> [Habit] {
        refreshHabitCounts()
        return archivedHabits
    }

    /// Восстанавливает привычку из архива и повторно планирует её напоминание.
    func restoreHabit(_ habit: Habit) async {
        var restored = habit
        restored.isArchived = false

        do {
            try container.repository.saveHabit(restored)
            await container.notifications.syncReminder(for: restored)
            container.notifyDataChanged()
            refreshHabitCounts()
            container.haptics.notifySuccess()
        } catch {
            showAlert(
                title: "Не удалось восстановить",
                message: error.localizedDescription
            )
        }
    }

    /// Безвозвратно удаляет привычку и все связанные с ней отметки и уведомления.
    func deleteHabitPermanently(id: UUID) async {
        do {
            try container.repository.deleteHabit(id: id)
            await container.notifications.removeReminder(for: id)
            container.notifyDataChanged()
            refreshHabitCounts()
            container.haptics.impactLight()
        } catch {
            showAlert(
                title: "Не удалось удалить",
                message: error.localizedDescription
            )
        }
    }

    /// Сбрасывает текущий информационный или ошибочный алерт.
    func clearStatusAlert() {
        statusAlertTitle = nil
        statusAlertMessage = nil
    }

    // MARK: - Helpers

    private func refreshHabitCounts() {
        do {
            let allHabits = try container.repository.fetchHabits(includeArchived: true)
            let archived = allHabits.filter(\.isArchived)
            archivedHabits = archived
            archivedCount = archived.count
            activeCount = allHabits.count - archived.count
        } catch {
            showAlert(
                title: "Ошибка загрузки",
                message: error.localizedDescription
            )
        }
    }

    private func showAlert(title: String, message: String) {
        statusAlertTitle = title
        statusAlertMessage = message
    }

    private func isUserCancelledError(_ error: Error) -> Bool {
        if let cocoaError = error as? CocoaError, cocoaError.code == .userCancelled {
            return true
        }
        let nsError = error as NSError
        return nsError.domain == CocoaError.errorDomain && nsError.code == CocoaError.userCancelled.rawValue
    }
}
