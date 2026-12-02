import SwiftUI

/// Детальный экран привычки с месячным календарём, прогрессом, серией и быстрым изменением за сегодня.
@MainActor
struct HabitDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: HabitDetailViewModel
    @State private var editingHabit: Habit?
    @State private var shouldDismissAfterEdit = false

    private let container: AppContainer

    init(habitID: UUID, container: AppContainer) {
        self.container = container
        _viewModel = State(
            initialValue: HabitDetailViewModel(habitID: habitID, container: container)
        )
    }

    var body: some View {
        let palette = viewModel.palette

        ZStack {
            palette.detailBackground
                .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 22) {
                    topBar(palette: palette)

                    if viewModel.hasLoaded && viewModel.habit == nil {
                        EmptyStateView(
                            title: "Привычка не найдена",
                            subtitle: "Возможно, она была удалена или перенесена.",
                            systemImage: "calendar.badge.exclamationmark"
                        )
                        .padding(.top, 24)
                    } else {
                        monthHeader

                        if let summary = viewModel.monthSummary {
                            MonthCalendarGridView(
                                summary: summary,
                                palette: palette,
                                onTapDay: { dayKey in
                                    viewModel.toggleOrIncrement(dayKey: dayKey)
                                }
                            )
                        }

                        statsRow(palette: palette)

                        bottomControlPill(palette: palette)
                            .padding(.top, 2)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            viewModel.load()
        }
        .onChange(of: container.dataRevision) { _, _ in
            viewModel.load()
        }
        .sheet(item: $editingHabit, onDismiss: {
            if shouldDismissAfterEdit {
                shouldDismissAfterEdit = false
                dismiss()
            }
        }) { habit in
            HabitEditorView(
                mode: .edit(habit),
                container: container,
                onDismissParentAfterDeleteOrArchive: {
                    shouldDismissAfterEdit = true
                }
            )
        }
        .alert("Ошибка", isPresented: isErrorPresented) {
            Button("Понятно", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    // MARK: - Subviews

    private func topBar(palette: HabitPalette) -> some View {
        HStack {
            Button("Изменить") {
                if let habit = viewModel.habit {
                    editingHabit = habit
                }
            }
            .font(.system(size: 16, weight: .regular, design: .rounded))
            .foregroundStyle(.primary)
            .disabled(viewModel.habit == nil)
            .opacity(viewModel.habit == nil ? 0.4 : 1)

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 30, height: 30)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Закрыть")
        }
        .overlay {
            Text(viewModel.habit?.displayTitle ?? "")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(palette.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .padding(.horizontal, 92)
        }
        .padding(.top, 8)
    }

    private var monthHeader: some View {
        HStack {
            Spacer()
            Text(viewModel.monthTitle)
                .font(.system(size: 17, weight: .medium, design: .rounded))
                .foregroundStyle(.primary)
            Spacer()
        }
        .overlay(alignment: .trailing) {
            HStack(spacing: 14) {
                Button {
                    viewModel.previousMonth()
                } label: {
                    Image(systemName: "chevron.left")
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Предыдущий месяц")

                Button {
                    viewModel.nextMonth()
                } label: {
                    Image(systemName: "chevron.right")
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.canGoNextMonth)
                .opacity(viewModel.canGoNextMonth ? 1 : 0.3)
                .accessibilityLabel("Следующий месяц")
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(Color.black.opacity(0.6))
        }
    }

    private func statsRow(palette: HabitPalette) -> some View {
        let percent = viewModel.monthSummary?.completionPercent ?? 0
        let fractionText = viewModel.monthSummary.map(HabitFormatting.monthFractionText(for:)) ?? "0 из 0 за месяц"
        let currentStreak = viewModel.streakSummary?.current ?? 0
        let streakUnitLabel = HabitFormatting.streakUnitMultilineLabel(
            for: viewModel.streakSummary?.unit ?? .days
        )

        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(palette.subCardBackground)

                ZStack {
                    ProgressRingView(
                        progress: Double(percent) / 100.0,
                        lineWidth: 8,
                        accentColor: palette.accent,
                        size: 118
                    )

                    VStack(spacing: 2) {
                        Text("Завершено на")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.black.opacity(0.45))

                        Text("\(percent)%")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                            .contentTransition(.numericText())

                        Text(fractionText)
                            .font(.system(size: 9, weight: .regular, design: .rounded))
                            .foregroundStyle(Color.black.opacity(0.45))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: 92)
                }
            }
            .frame(height: 156)

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(palette.subCardBackground)

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(currentStreak)")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText())

                    Text(streakUnitLabel)
                        .font(.system(size: 12, weight: .regular, design: .rounded))
                        .foregroundStyle(Color.black.opacity(0.5))

                    Spacer(minLength: 8)

                    if let bestStreakText = viewModel.bestStreakText {
                        Text(bestStreakText)
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.black.opacity(0.42))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                }
                .padding(18)
            }
            .frame(height: 156)
        }
    }

    private func bottomControlPill(palette: HabitPalette) -> some View {
        let canDecrement = viewModel.habit != nil && viewModel.todayValue > 0
        let canIncrement: Bool = {
            guard let habit = viewModel.habit else { return false }
            if case .binary = habit.goalType {
                return viewModel.todayValue == 0
            }
            return true
        }()

        return HStack(spacing: 16) {
            Button {
                viewModel.adjustToday(delta: -1)
            } label: {
                Image(systemName: "minus")
                    .frame(width: 32, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canDecrement)
            .opacity(canDecrement ? 0.78 : 0.28)
            .accessibilityLabel("Уменьшить значение за сегодня")

            Divider()
                .frame(height: 18)

            Text(viewModel.todayCounterText ?? "Сегодня")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(viewModel.todayValue > 0 ? palette.accent : Color.black.opacity(0.6))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.numericText())

            Divider()
                .frame(height: 18)

            Button {
                viewModel.adjustToday(delta: 1)
            } label: {
                Image(systemName: "plus")
                    .frame(width: 32, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canIncrement)
            .opacity(canIncrement ? 0.78 : 0.28)
            .accessibilityLabel("Увеличить значение за сегодня")
        }
        .font(.system(size: 16, weight: .medium))
        .foregroundStyle(Color.black.opacity(0.72))
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(palette.subCardBackground.opacity(0.9))
        )
    }

    private var isErrorPresented: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { isPresented in
                if !isPresented {
                    viewModel.errorMessage = nil
                }
            }
        )
    }
}

@MainActor
private func makeHabitDetailPreview() -> some View {
    let container = AppContainer.makePreview()
    let habitID = (try? container.repository.fetchHabits(includeArchived: false).first?.id) ?? UUID()
    return HabitDetailView(habitID: habitID, container: container)
}

#Preview {
    makeHabitDetailPreview()
}
