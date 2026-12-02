import SwiftUI

/// Детальный экран привычки с месячным календарём, прогрессом, серией и редактированием отметок.
@MainActor
struct HabitDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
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
        let palette = viewModel.palette(for: colorScheme)
        let isCounter = viewModel.habit?.goalType.isCounter == true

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
                                selectedDay: isCounter ? viewModel.activeSelectedDay : nil,
                                onTapDay: { dayKey in
                                    viewModel.handleDayTap(dayKey)
                                }
                            )
                        }

                        if isCounter {
                            counterEditorSection(palette: palette)
                        }

                        statsRow(palette: palette)

                        if !isCounter {
                            bottomControlPill(palette: palette)
                                .padding(.top, 2)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            viewModel.syncIfNeeded()
        }
        .onChange(of: container.dataRevision) { _, _ in
            viewModel.syncIfNeeded()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                viewModel.syncIfNeeded()
            }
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
            .font(.system(.callout, design: .rounded))
            .foregroundStyle(.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .disabled(viewModel.habit == nil)
            .opacity(viewModel.habit == nil ? 0.4 : 1)

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 32, height: 32)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Закрыть")
        }
        .overlay {
            Text(viewModel.habit?.displayTitle ?? "")
                .font(.system(.callout, design: .rounded, weight: .semibold))
                .foregroundStyle(palette.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 92)
        }
        .padding(.top, 8)
    }

    private var monthHeader: some View {
        HStack {
            Spacer()
            Text(viewModel.monthTitle)
                .font(.system(.headline, design: .rounded, weight: .medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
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
            .font(.system(.subheadline, weight: .medium))
            .foregroundStyle(.secondary)
        }
    }

    private func counterEditorSection(palette: HabitPalette) -> some View {
        let canDecrement = viewModel.selectedDayValue > 0
        let canIncrement = viewModel.selectedDayValue < 9999
        let neutralButtonFill = palette.detailBackground.opacity(colorScheme == .dark ? 0.72 : 0.85)
        let accentPillFill = palette.accent.opacity(colorScheme == .dark ? 0.24 : 0.16)

        return VStack(spacing: 10) {
            VStack(spacing: 14) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(viewModel.selectedDayHeaderText)
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        if let counterText = viewModel.selectedDayCounterText {
                            Text(counterText)
                                .font(.system(.title3, design: .rounded, weight: .bold))
                                .foregroundStyle(viewModel.selectedDayValue > 0 ? palette.accent : .secondary)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .contentTransition(.numericText())
                        }
                    }

                    Spacer(minLength: 8)

                    if !viewModel.isSelectedDayToday {
                        Button {
                            viewModel.selectToday()
                        } label: {
                            Text("К сегодня")
                                .font(.system(.caption, design: .rounded, weight: .semibold))
                                .foregroundStyle(palette.accent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(
                                    Capsule()
                                        .fill(accentPillFill)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Вернуться к сегодняшнему дню")
                    }
                }

                HStack(spacing: 8) {
                    Button {
                        viewModel.adjustSelectedDay(delta: -1)
                    } label: {
                        Text("−1")
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(
                                Capsule()
                                    .fill(neutralButtonFill)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!canDecrement)
                    .opacity(canDecrement ? 1 : 0.35)
                    .accessibilityLabel("Уменьшить на 1")

                    ForEach(viewModel.quickCounterIncrements, id: \.self) { step in
                        Button {
                            viewModel.adjustSelectedDay(delta: step)
                        } label: {
                            Text("+\(step)")
                                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(palette.accent)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity, minHeight: 40)
                                .background(
                                    Capsule()
                                        .fill(accentPillFill)
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(!canIncrement)
                        .opacity(canIncrement ? 1 : 0.35)
                        .accessibilityLabel("Увеличить на \(step)")
                    }
                }

                if !viewModel.isSelectedDayCompleted || viewModel.selectedDayValue > 0 {
                    HStack(spacing: 10) {
                        if !viewModel.isSelectedDayCompleted {
                            Button {
                                viewModel.completeSelectedDay()
                            } label: {
                                Label("Выполнить", systemImage: "checkmark.circle.fill")
                                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                    .foregroundStyle(palette.accentContrastForeground)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .padding(.horizontal, 10)
                                    .background(
                                        Capsule()
                                            .fill(palette.accent)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Отметить день выполненным")
                        }

                        if viewModel.selectedDayValue > 0 {
                            Button {
                                viewModel.resetSelectedDay()
                            } label: {
                                Label("Сбросить", systemImage: "arrow.counterclockwise")
                                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .padding(.horizontal, 10)
                                    .background(
                                        Capsule()
                                            .fill(neutralButtonFill)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Сбросить значение за выбранный день")
                        }
                    }
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(palette.subCardBackground)
            )

            Text("Нажмите на день в календаре, чтобы выбрать его для редактирования")
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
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
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        Text("\(percent)%")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .contentTransition(.numericText())

                        Text(fractionText)
                            .font(.system(size: 9, weight: .regular, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: 92)
                }
                .padding(.vertical, 16)
            }
            .frame(minHeight: 156)

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(palette.subCardBackground)

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(currentStreak)")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .contentTransition(.numericText())

                    Text(streakUnitLabel)
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(.secondary)
                        .minimumScaleFactor(0.8)

                    Spacer(minLength: 8)

                    if let bestStreakText = viewModel.bestStreakText {
                        Text(bestStreakText)
                            .font(.system(.caption2, design: .rounded, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                    }
                }
                .padding(18)
            }
            .frame(minHeight: 156)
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
            .opacity(canDecrement ? 0.85 : 0.28)
            .accessibilityLabel("Уменьшить значение за сегодня")

            Divider()
                .frame(height: 18)

            Text(viewModel.todayCounterText ?? "Сегодня")
                .font(.system(.footnote, design: .rounded, weight: .semibold))
                .foregroundStyle(viewModel.todayValue > 0 ? palette.accent : .secondary)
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
            .opacity(canIncrement ? 0.85 : 0.28)
            .accessibilityLabel("Увеличить значение за сегодня")
        }
        .font(.system(.callout, weight: .medium))
        .foregroundStyle(.primary)
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(palette.subCardBackground.opacity(0.92))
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

#Preview("Светлая тема") {
    makeHabitDetailPreview()
        .preferredColorScheme(.light)
}

#Preview("Тёмная тема") {
    makeHabitDetailPreview()
        .preferredColorScheme(.dark)
}
