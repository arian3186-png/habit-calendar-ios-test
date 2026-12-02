import SwiftUI
import UIKit

/// Модальный экран создания и редактирования привычки.
@MainActor
struct HabitEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var viewModel: HabitEditorViewModel
    @State private var showDeleteConfirmation = false
    @FocusState private var isTargetFocused: Bool

    private let onDismissParentAfterDeleteOrArchive: (() -> Void)?

    init(
        mode: HabitEditorMode,
        container: AppContainer,
        onDismissParentAfterDeleteOrArchive: (() -> Void)? = nil
    ) {
        self.onDismissParentAfterDeleteOrArchive = onDismissParentAfterDeleteOrArchive
        _viewModel = State(initialValue: HabitEditorViewModel(mode: mode, container: container))
    }

    private var palette: HabitPalette {
        HabitPalette.resolve(viewModel.theme)
    }

    private var reminderBinding: Binding<Bool> {
        Binding(
            get: { viewModel.reminderEnabled },
            set: { newValue in
                Task {
                    await viewModel.toggleReminder(newValue)
                }
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                if !viewModel.isEditing {
                    Section("Быстрые шаблоны") {
                        quickTemplatesStrip
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
                }

                Section("Название и иконка") {
                    titleAndEmojiSection
                }

                Section("Цвет") {
                    colorPaletteSection
                }

                Section("Цель") {
                    goalSection
                }

                Section("Расписание") {
                    SchedulePickerView(
                        scheduleKind: $viewModel.scheduleKind,
                        selectedWeekdays: $viewModel.selectedWeekdays,
                        weeklyTarget: $viewModel.weeklyTarget,
                        palette: palette,
                        onSelectionChanged: {
                            viewModel.container.haptics.selectionChanged()
                        }
                    )
                }

                Section("Напоминание") {
                    reminderSection
                }

                if let error = viewModel.validationError {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(.red)
                    }
                }

                if viewModel.isEditing {
                    Section {
                        editActionsSection
                    }
                }
            }
            .tint(palette.accent)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(viewModel.navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        dismiss()
                    }
                    .disabled(viewModel.isSaving)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        isTargetFocused = false
                        Task {
                            if await viewModel.save() {
                                dismiss()
                            }
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(!viewModel.canSave || viewModel.isSaving)
                }

                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Готово") {
                        isTargetFocused = false
                    }
                }
            }
            .alert("Нет доступа к уведомлениям", isPresented: $viewModel.showNotificationDeniedAlert) {
                Button("Открыть настройки") {
                    openSystemSettings()
                }
                Button("Отмена", role: .cancel) {}
            } message: {
                Text("Разрешите отправку уведомлений в настройках iOS, чтобы получать напоминания о привычке.")
            }
            .confirmationDialog(
                "Удалить привычку?",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Удалить привычку", role: .destructive) {
                    Task {
                        if await viewModel.deleteHabit() {
                            onDismissParentAfterDeleteOrArchive?()
                            dismiss()
                        }
                    }
                }
                Button("Отмена", role: .cancel) {}
            } message: {
                Text("Привычка и вся её история отметок будут удалены без возможности восстановления.")
            }
        }
    }

    // MARK: - Sections

    private var quickTemplatesStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(StarterTemplates.quickTemplates) { template in
                    let templatePalette = HabitPalette.resolve(template.theme)
                    let isMatched = viewModel.title == template.title && viewModel.emoji == template.emoji

                    Button {
                        viewModel.applyTemplate(template)
                    } label: {
                        HStack(spacing: 10) {
                            Text(template.emoji)
                                .font(.system(size: 22))
                                .frame(width: 36, height: 36)
                                .background(
                                    Circle()
                                        .fill(templatePalette.subCardBackground)
                                )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(template.title)
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)

                                Text(template.subtitle)
                                    .font(.system(size: 11, weight: .regular, design: .rounded))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(templatePalette.cardBackground)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(
                                    templatePalette.accent.opacity(isMatched ? 0.9 : 0.25),
                                    lineWidth: isMatched ? 1.8 : 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    @ViewBuilder
    private var titleAndEmojiSection: some View {
        TextField("Например: Зарядка", text: $viewModel.title)
            .font(.system(.body, design: .rounded))
            .submitLabel(.done)

        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(HabitEditorViewModel.curatedEmojis, id: \.self) { emoji in
                    let isSelected = viewModel.emoji == emoji
                    Button {
                        viewModel.emoji = emoji
                        viewModel.container.haptics.selectionChanged()
                    } label: {
                        Text(emoji)
                            .font(.system(size: 22))
                            .frame(width: 40, height: 40)
                            .background(
                                Circle()
                                    .fill(isSelected ? palette.cardBackground : Color(.secondarySystemBackground))
                            )
                            .overlay(
                                Circle()
                                    .stroke(palette.accent, lineWidth: isSelected ? 2 : 0)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Иконка \(emoji)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.vertical, 4)
        }

        HStack {
            Text("Своя иконка")
                .font(.system(.body, design: .rounded))

            Spacer()

            TextField("✨", text: $viewModel.emoji)
                .font(.system(size: 20))
                .multilineTextAlignment(.center)
                .frame(width: 52, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(palette.cardBackground)
                )
                .onChange(of: viewModel.emoji) { _, newValue in
                    let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                    if trimmed.count > 1, let latest = trimmed.last {
                        viewModel.emoji = String(latest)
                    }
                }
        }
    }

    private var colorPaletteSection: some View {
        HStack(spacing: 0) {
            ForEach(HabitThemeToken.allCases) { token in
                let tokenPalette = HabitPalette.resolve(token)
                let isSelected = viewModel.theme == token

                Button {
                    viewModel.theme = token
                    viewModel.container.haptics.selectionChanged()
                } label: {
                    ZStack {
                        if isSelected {
                            Circle()
                                .stroke(tokenPalette.accent, lineWidth: 2.2)
                                .frame(width: 42, height: 42)
                        }

                        Circle()
                            .fill(tokenPalette.accent)
                            .frame(width: 34, height: 34)

                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .accessibilityLabel(token.displayName)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var goalSection: some View {
        Picker("Тип цели", selection: $viewModel.goalKind) {
            ForEach(EditorGoalKind.allCases) { kind in
                Text(kind.title).tag(kind)
            }
        }
        .pickerStyle(.segmented)

        if viewModel.goalKind == .counter {
            HStack(spacing: 12) {
                Text("Цель в день")
                    .font(.system(.body, design: .rounded))

                Spacer()

                TextField("8", value: $viewModel.counterTarget, format: .number)
                    .keyboardType(.numberPad)
                    .focused($isTargetFocused)
                    .multilineTextAlignment(.trailing)
                    .font(.system(.body, design: .rounded).monospacedDigit())
                    .frame(width: 58)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color(.secondarySystemBackground))
                    )
                    .onChange(of: viewModel.counterTarget) { _, newValue in
                        let clamped = min(999, max(1, newValue))
                        if clamped != newValue {
                            viewModel.counterTarget = clamped
                        }
                    }

                Stepper("", value: $viewModel.counterTarget, in: 1...999)
                    .labelsHidden()
            }

            HStack {
                Text("Единица")
                    .font(.system(.body, design: .rounded))

                Spacer()

                TextField("раз, стр, мин", text: $viewModel.counterUnit)
                    .font(.system(.body, design: .rounded))
                    .multilineTextAlignment(.trailing)
                    .foregroundStyle(.secondary)
                    .submitLabel(.done)
            }
        }
    }

    @ViewBuilder
    private var reminderSection: some View {
        Toggle("Ежедневное напоминание", isOn: reminderBinding)
            .font(.system(.body, design: .rounded))

        if viewModel.reminderEnabled {
            DatePicker(
                "Время",
                selection: $viewModel.reminderTime,
                displayedComponents: .hourAndMinute
            )
            .font(.system(.body, design: .rounded))
        }
    }

    @ViewBuilder
    private var editActionsSection: some View {
        Button {
            Task {
                if await viewModel.toggleArchive() {
                    if viewModel.isArchived {
                        onDismissParentAfterDeleteOrArchive?()
                    }
                    dismiss()
                }
            }
        } label: {
            Label(
                viewModel.isArchived ? "Вернуть из архива" : "Архивировать привычку",
                systemImage: viewModel.isArchived ? "tray.and.arrow.up" : "archivebox"
            )
            .font(.system(.body, design: .rounded))
            .foregroundStyle(palette.accent)
        }
        .disabled(viewModel.isSaving)

        Button(role: .destructive) {
            showDeleteConfirmation = true
        } label: {
            Label("Удалить привычку", systemImage: "trash")
                .font(.system(.body, design: .rounded))
        }
        .disabled(viewModel.isSaving)
    }

    // MARK: - Helpers

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        openURL(url)
    }
}

#Preview("Создание") {
    HabitEditorView(mode: .create, container: AppContainer.makePreview())
}
