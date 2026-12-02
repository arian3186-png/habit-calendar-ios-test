import SwiftUI

/// Экран просмотра, восстановления и окончательного удаления архивных привычек.
@MainActor
struct ArchivedHabitsView: View {
    @State private var viewModel: SettingsViewModel
    @State private var habitPendingDeletion: Habit?
    private let presentsStatusAlert: Bool

    init(viewModel: SettingsViewModel) {
        _viewModel = State(initialValue: viewModel)
        self.presentsStatusAlert = false
    }

    init(container: AppContainer) {
        _viewModel = State(initialValue: SettingsViewModel(container: container))
        self.presentsStatusAlert = true
    }

    var body: some View {
        Group {
            if viewModel.archivedHabits.isEmpty {
                emptyState
            } else {
                archivedList
            }
        }
        .navigationTitle("Архив")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: viewModel.container.dataRevision) {
            await viewModel.syncIfNeeded()
        }
        .confirmationDialog(
            "Удалить привычку навсегда?",
            isPresented: Binding(
                get: { habitPendingDeletion != nil },
                set: { isPresented in
                    if !isPresented {
                        habitPendingDeletion = nil
                    }
                }
            ),
            titleVisibility: .visible,
            presenting: habitPendingDeletion
        ) { habit in
            Button("Удалить навсегда", role: .destructive) {
                habitPendingDeletion = nil
                Task {
                    await viewModel.deleteHabitPermanently(id: habit.id)
                }
            }
            Button("Отмена", role: .cancel) {
                habitPendingDeletion = nil
            }
        } message: { habit in
            Text("Привычка «\(habit.displayTitle)» и вся её история отметок будут удалены без возможности восстановления.")
        }
        .alert(
            viewModel.statusAlertTitle ?? "",
            isPresented: Binding(
                get: { presentsStatusAlert && viewModel.statusAlertTitle != nil },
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
    }

    private var emptyState: some View {
        VStack {
            Spacer()
            EmptyStateView(
                title: "Архив пуст",
                subtitle: "Архивированные привычки появятся здесь. Вы сможете вернуть любую из них обратно в список.",
                systemImage: "archivebox"
            )
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }

    private var archivedList: some View {
        List {
            Section {
                ForEach(viewModel.archivedHabits) { habit in
                    ArchivedHabitRow(habit: habit) {
                        Task {
                            await viewModel.restoreHabit(habit)
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            habitPendingDeletion = habit
                        } label: {
                            Label("Удалить", systemImage: "trash")
                        }
                    }
                }
            } footer: {
                Text("Смахните привычку влево, чтобы удалить её навсегда вместе с историей отметок.")
            }
        }
        .listStyle(.insetGrouped)
    }
}

/// Строка архивной привычки с цветовым значком палитры, расписанием и кнопкой восстановления.
private struct ArchivedHabitRow: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var badgeSize: CGFloat = 42

    let habit: Habit
    let onRestore: () -> Void

    private var palette: HabitPalette {
        HabitPalette.resolve(habit.theme, colorScheme: colorScheme)
    }

    private var resolvedBadgeSize: CGFloat {
        min(max(badgeSize, 38), 56)
    }

    private var trimmedEmoji: String {
        habit.emoji.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var scheduleSubtitle: String {
        switch habit.goalType {
        case .binary:
            return habit.schedule.summaryTitle
        case .counter(let target, let unit):
            let trimmedUnit = unit.trimmingCharacters(in: .whitespacesAndNewlines)
            let goalPart = trimmedUnit.isEmpty ? "Цель: \(target)" : "Цель: \(target) \(trimmedUnit)"
            return "\(habit.schedule.summaryTitle) • \(goalPart)"
        }
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 12) {
                        paletteBadge
                        habitInfo
                    }

                    restoreButton
                }
            } else {
                HStack(spacing: 12) {
                    paletteBadge
                    habitInfo
                    Spacer(minLength: 8)
                    restoreButton
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var habitInfo: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(habit.title)
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.primary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 2)

            Text(scheduleSubtitle)
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(.secondary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 2)
        }
    }

    private var restoreButton: some View {
        Button("Восстановить", action: onRestore)
            .font(.system(.footnote, design: .rounded, weight: .semibold))
            .buttonStyle(.borderedProminent)
            .tint(palette.accent)
            .controlSize(.small)
    }

    private var paletteBadge: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(palette.cardBackground)
                .frame(width: resolvedBadgeSize, height: resolvedBadgeSize)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(palette.accent.opacity(colorScheme == .dark ? 0.5 : 0.35), lineWidth: 1)
                )
                .overlay {
                    if trimmedEmoji.isEmpty {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.headline)
                            .foregroundStyle(palette.accent)
                    } else {
                        Text(trimmedEmoji)
                            .font(.title3)
                    }
                }

            Circle()
                .fill(palette.accent)
                .frame(width: 10, height: 10)
                .overlay(
                    Circle()
                        .stroke(Color(.secondarySystemGroupedBackground), lineWidth: 1.5)
                )
                .offset(x: 2, y: 2)
        }
        .accessibilityHidden(true)
    }
}

@MainActor
private func makeArchivedPreviewContainer() -> AppContainer {
    let container = AppContainer.makePreview()
    let archived = Habit(
        title: "Вечерняя прогулка",
        emoji: "🚶",
        theme: .mint,
        goalType: .counter(target: 30, unit: "мин"),
        schedule: .weekdays([.monday, .wednesday, .friday]),
        createdAt: container.todayDayKey,
        isArchived: true
    )
    try? container.repository.saveHabit(archived)
    return container
}

#Preview("С архивом") {
    NavigationStack {
        ArchivedHabitsView(container: makeArchivedPreviewContainer())
    }
}

#Preview("Пустой архив") {
    NavigationStack {
        ArchivedHabitsView(container: AppContainer.makePreview())
    }
}
