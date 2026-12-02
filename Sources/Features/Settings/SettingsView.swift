import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Экран настроек приложения: уведомления, архив, резервные копии и управление данными.
@MainActor
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @State private var viewModel: SettingsViewModel
    @State private var isConfirmingResetAll = false

    init(container: AppContainer) {
        _viewModel = State(initialValue: SettingsViewModel(container: container))
    }

    var body: some View {
        NavigationStack {
            Form {
                storageFallbackSection
                appearanceSection
                notificationsSection
                habitsAndArchiveSection
                backupSection
                dataSection
                aboutSection
            }
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .fileExporter(
                isPresented: $viewModel.isShowingExporter,
                document: viewModel.exportDocument,
                contentType: .json,
                defaultFilename: viewModel.defaultExportFilename
            ) { result in
                viewModel.handleExportResult(result)
            }
            .confirmationDialog(
                "Удалить все данные?",
                isPresented: $isConfirmingResetAll,
                titleVisibility: .visible
            ) {
                Button("Удалить всё", role: .destructive) {
                    Task {
                        await viewModel.resetAllData()
                    }
                }
                Button("Отмена", role: .cancel) {}
            } message: {
                Text("Все привычки, история отметок и запланированные напоминания будут удалены без возможности восстановления.")
            }
        }
        .fileImporter(
            isPresented: $viewModel.isShowingImporter,
            allowedContentTypes: [.json]
        ) { result in
            switch result {
            case .success(let url):
                Task {
                    await viewModel.prepareImport(from: url)
                }
            case .failure(let error):
                viewModel.handleImportError(error)
            }
        }
        .confirmationDialog(
            "Восстановить резервную копию?",
            isPresented: $viewModel.isShowingImportConfirmation,
            titleVisibility: .visible,
            presenting: viewModel.pendingImport
        ) { _ in
            Button("Заменить данные", role: .destructive) {
                Task {
                    await viewModel.confirmPendingImport()
                }
            }
            Button("Отмена", role: .cancel) {
                viewModel.cancelPendingImport()
            }
        } message: { pending in
            Text("Будет восстановлено привычек: \(pending.habitsCount), отметок: \(pending.entriesCount). Все текущие данные будут заменены.")
        }
        .alert(
            viewModel.statusAlertTitle ?? "",
            isPresented: Binding(
                get: { viewModel.statusAlertTitle != nil },
                set: { isPresented in
                    if !isPresented {
                        viewModel.clearStatusAlert()
                    }
                }
            )
        ) {
            Button("ОК", role: .cancel) {
                viewModel.clearStatusAlert()
            }
        } message: {
            if let message = viewModel.statusAlertMessage {
                Text(message)
            }
        }
        .task(id: viewModel.container.dataRevision) {
            await viewModel.syncIfNeeded()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            Task {
                await viewModel.refreshNotificationStatus()
            }
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private var storageFallbackSection: some View {
        if viewModel.container.isUsingInMemoryFallback {
            Section {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.title3)
                        .foregroundStyle(.orange)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Временное хранилище")
                            .font(.headline)
                            .foregroundStyle(.primary)

                        Text(
                            viewModel.container.storageFallbackMessage
                                ?? "Не удалось открыть локальную базу данных. Изменения могут не сохраниться после перезапуска приложения."
                        )
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private var appearanceSection: some View {
        Section("Оформление") {
            Picker("Тема", selection: $viewModel.appearanceMode) {
                ForEach(AppAppearanceMode.allCases) { mode in
                    Text(mode.title)
                        .tag(mode)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    private var notificationsSection: some View {
        Section {
            LabeledContent {
                Text(notificationStatusTitle)
                    .foregroundStyle(notificationStatusColor)
            } label: {
                Label("Статус", systemImage: notificationStatusIcon)
            }

            if viewModel.notificationStatus == .notDetermined {
                Button {
                    Task {
                        await viewModel.requestNotifications()
                    }
                } label: {
                    Label("Разрешить уведомления", systemImage: "bell.badge")
                }
            } else if viewModel.notificationStatus == .denied {
                Button {
                    openSystemSettings()
                } label: {
                    Label("Открыть настройки iOS", systemImage: "gear")
                }
            }
        } header: {
            Text("Уведомления")
        } footer: {
            Text("Время напоминаний настраивается индивидуально внутри каждой привычки.")
        }
    }

    private var habitsAndArchiveSection: some View {
        Section("Привычки и архив") {
            LabeledContent {
                Text("\(viewModel.activeCount)")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            } label: {
                Label("Активные привычки", systemImage: "checklist")
            }

            NavigationLink {
                ArchivedHabitsView(viewModel: viewModel)
            } label: {
                LabeledContent {
                    Text("\(viewModel.archivedCount)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                } label: {
                    Label("Архив", systemImage: "archivebox")
                }
            }
        }
    }

    private var backupSection: some View {
        Section {
            Button {
                viewModel.prepareExport()
            } label: {
                Label("Экспорт в JSON", systemImage: "square.and.arrow.up")
            }

            Button {
                viewModel.isShowingImporter = true
            } label: {
                Label("Импорт из JSON", systemImage: "square.and.arrow.down")
            }
        } header: {
            Text("Резервная копия")
        } footer: {
            Text("Экспорт сохраняет все привычки и отметки. Импорт заменяет текущие данные содержимым выбранного файла.")
        }
    }

    private var dataSection: some View {
        Section("Данные") {
            Button {
                Task {
                    await viewModel.addStarterTemplates()
                }
            } label: {
                Label("Добавить базовые шаблоны", systemImage: "sparkles")
            }

            Button(role: .destructive) {
                isConfirmingResetAll = true
            } label: {
                Label("Удалить все данные", systemImage: "trash")
            }
        }
    }

    private var aboutSection: some View {
        Section("О приложении") {
            LabeledContent("Приложение") {
                Text("Привычки")
                    .foregroundStyle(.secondary)
            }

            LabeledContent("Версия") {
                Text(viewModel.appVersionText)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Helpers

    private var notificationStatusTitle: String {
        switch viewModel.notificationStatus {
        case .authorized:
            return "Разрешены"
        case .denied:
            return "Отключены в системе"
        case .notDetermined:
            return "Не настроены"
        }
    }

    private var notificationStatusIcon: String {
        switch viewModel.notificationStatus {
        case .authorized:
            return "bell.badge.fill"
        case .denied:
            return "bell.slash"
        case .notDetermined:
            return "bell"
        }
    }

    private var notificationStatusColor: Color {
        switch viewModel.notificationStatus {
        case .authorized:
            return .green
        case .denied:
            return .orange
        case .notDetermined:
            return .secondary
        }
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        openURL(url)
    }
}

#Preview {
    SettingsView(container: AppContainer.makePreview())
}
