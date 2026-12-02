import SwiftUI

/// Интерактивная 7-колоночная сетка календарного месяца для детального экрана привычки.
struct MonthCalendarGridView: View {
    @Environment(\.colorScheme) private var colorScheme

    let summary: HabitMonthSummary
    let palette: HabitPalette
    let selectedDay: DayKey?
    let onTapDay: (DayKey) -> Void

    private let gridColumns = Array(
        repeating: GridItem(.flexible(), spacing: 4),
        count: 7
    )
    private let cellHeight: CGFloat = 46

    init(
        summary: HabitMonthSummary,
        palette: HabitPalette,
        selectedDay: DayKey? = nil,
        onTapDay: @escaping (DayKey) -> Void
    ) {
        self.summary = summary
        self.palette = palette
        self.selectedDay = selectedDay
        self.onTapDay = onTapDay
    }

    var body: some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: gridColumns, spacing: 10) {
                ForEach(Weekday.mondayFirstOrder) { weekday in
                    Text(weekday.shortTitle)
                        .font(.system(.caption, design: .rounded, weight: .medium))
                        .foregroundStyle(Color.primary.opacity(colorScheme == .dark ? 0.55 : 0.45))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: gridColumns, spacing: 8) {
                ForEach(0..<max(0, summary.leadingEmptySlots), id: \.self) { _ in
                    Color.clear
                        .frame(height: cellHeight)
                        .accessibilityHidden(true)
                }

                ForEach(summary.days) { day in
                    dayCell(for: day)
                }
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: selectedDay)
    }

    private func dayCell(for day: HabitMonthDayState) -> some View {
        let isSelected = selectedDay == day.dayKey && !day.isFuture

        return Button {
            onTapDay(day.dayKey)
        } label: {
            ZStack {
                DayCircleView(
                    label: day.label,
                    progress: day.progress,
                    isCompleted: day.isCompleted,
                    isToday: day.isToday,
                    isScheduled: day.isScheduled,
                    isFuture: day.isFuture,
                    palette: palette,
                    diameter: 36
                )

                if isSelected {
                    Circle()
                        .stroke(palette.accent, lineWidth: 2.2)
                        .frame(width: 42, height: 42)
                }
            }
            .frame(maxWidth: .infinity, minHeight: cellHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(day.isFuture)
        .accessibilityLabel(dayAccessibilityLabel(for: day, isSelected: isSelected))
        .accessibilityValue(dayAccessibilityValue(for: day))
        .accessibilityHint(dayAccessibilityHint(for: day, isSelected: isSelected))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func dayAccessibilityLabel(for day: HabitMonthDayState, isSelected: Bool) -> String {
        var parts = ["День \(day.dayNumber)"]
        if day.isToday {
            parts.append("сегодня")
        } else if day.isFuture {
            parts.append("будущий день")
        }
        if isSelected {
            parts.append("выбран")
        }
        return parts.joined(separator: ", ")
    }

    private func dayAccessibilityValue(for day: HabitMonthDayState) -> String {
        if day.isFuture {
            return "Недоступно"
        }
        if day.isCompleted {
            return "Выполнено"
        }
        if day.targetValue > 1 && day.value > 0 {
            return "\(day.value) из \(day.targetValue)"
        }
        return "Не выполнено"
    }

    private func dayAccessibilityHint(for day: HabitMonthDayState, isSelected: Bool) -> String {
        guard !day.isFuture else { return "" }
        if selectedDay != nil {
            return isSelected
                ? "Нажмите, чтобы увеличить значение"
                : "Нажмите, чтобы выбрать день для редактирования"
        }
        return day.isCompleted
            ? "Нажмите, чтобы снять отметку"
            : "Нажмите, чтобы отметить выполнение"
    }
}

private struct MonthGridPreviewContainer: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let engine = CalendarEngine()
        let calculator = ProgressCalculator(calendarEngine: engine)
        let habit = Habit(
            title: "Чтение",
            emoji: "📖",
            theme: .blue,
            goalType: .counter(target: 20, unit: "стр"),
            schedule: .daily,
            createdAt: DayKey(year: 2026, month: 10, day: 1)
        )
        let referenceDay = DayKey(year: 2026, month: 10, day: 21)
        let selected = DayKey(year: 2026, month: 10, day: 19)
        let summary = calculator.monthSummary(
            habit: habit,
            year: 2026,
            month: 10,
            entriesByDay: [
                DayKey(year: 2026, month: 10, day: 18): 20,
                DayKey(year: 2026, month: 10, day: 19): 10,
                DayKey(year: 2026, month: 10, day: 20): 20,
                DayKey(year: 2026, month: 10, day: 21): 12
            ],
            referenceDay: referenceDay
        )
        let palette = HabitPalette.resolve(habit.theme, colorScheme: colorScheme)

        MonthCalendarGridView(
            summary: summary,
            palette: palette,
            selectedDay: selected,
            onTapDay: { _ in }
        )
        .padding(20)
        .background(palette.detailBackground)
    }
}

#Preview("Светлая тема") {
    MonthGridPreviewContainer()
        .preferredColorScheme(.light)
}

#Preview("Тёмная тема") {
    MonthGridPreviewContainer()
        .preferredColorScheme(.dark)
}
