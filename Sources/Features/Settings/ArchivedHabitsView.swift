import SwiftUI

/// Экран просмотра, восстановления и окончательного удаления архивных привычек.
@MainActor
struct ArchivedHabitsView: View {
    @State private var viewModel: SettingsViewModel
    @State private var habitPendingDeletion: Habit?

    init(container: AppContainer) {
        _viewModel = State(initialValue: SettingsViewModel(container: container))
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
            await viewModel.load()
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
    let habit: Habit
    let onRestore: () -> Void

    private var palette: HabitPalette {
        HabitPalette.resolve(habit.theme)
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
        HStack(spacing: 12) {
            paletteBadge

            VStack(alignment: .leading, spacing: 3) {
                Text(habit.title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                Text(scheduleSubtitle)
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 8)

            Button("Восстановить", action: onRestore)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .buttonStyle(.borderedProminent)
                .tint(palette.accent)
                .controlSize(.small)
        }
        .padding(.vertical, 4)
    }

    private var paletteBadge: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(palette.cardBackground)
                .frame(width: 42, height: 42)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(palette.accent.opacity(0.35), lineWidth: 1)
                )
                .overlay {
                    if trimmedEmoji.isEmpty {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(palette.accent)
                    } else {
                        Text(trimmedEmoji)
                            .font(.system(size: 20))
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
