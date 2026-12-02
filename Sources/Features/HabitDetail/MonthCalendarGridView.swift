import SwiftUI

/// Интерактивная 7-колоночная сетка календарного месяца для детального экрана привычки.
struct MonthCalendarGridView: View {
    let summary: HabitMonthSummary
    let palette: HabitPalette
    let onTapDay: (DayKey) -> Void

    private let gridColumns = Array(
        repeating: GridItem(.flexible(), spacing: 8),
        count: 7
    )
    private let cellHeight: CGFloat = 42

    var body: some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: gridColumns, spacing: 10) {
                ForEach(Weekday.mondayFirstOrder) { weekday in
                    Text(weekday.shortTitle)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.black.opacity(0.42))
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: gridColumns, spacing: 10) {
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
    }

    private func dayCell(for day: HabitMonthDayState) -> some View {
        Button {
            onTapDay(day.dayKey)
        } label: {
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
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .disabled(day.isFuture)
        .accessibilityLabel(dayAccessibilityLabel(for: day))
        .accessibilityValue(dayAccessibilityValue(for: day))
    }

    private func dayAccessibilityLabel(for day: HabitMonthDayState) -> String {
        var parts = ["День \(day.dayNumber)"]
        if day.isToday {
            parts.append("сегодня")
        } else if day.isFuture {
            parts.append("будущий день")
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
}

private func makeMonthGridPreview() -> some View {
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
    let palette = HabitPalette.resolve(habit.theme)

    return MonthCalendarGridView(
        summary: summary,
        palette: palette,
        onTapDay: { _ in }
    )
    .padding(20)
    .background(palette.detailBackground)
}

#Preview {
    makeMonthGridPreview()
}
