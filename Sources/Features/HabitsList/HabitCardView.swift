import SwiftUI

/// Карточка привычки в основном списке с 7-дневной лентой отметок и быстрым счётчиком.
struct HabitCardView: View {
    let card: HabitCardPresentation
    let onSelectCard: () -> Void
    let onTapDay: (DayKey) -> Void
    let onAdjustTodayCounter: (Int) -> Void

    init(
        card: HabitCardPresentation,
        onSelectCard: @escaping () -> Void,
        onTapDay: @escaping (DayKey) -> Void,
        onAdjustTodayCounter: @escaping (Int) -> Void
    ) {
        self.card = card
        self.onSelectCard = onSelectCard
        self.onTapDay = onTapDay
        self.onAdjustTodayCounter = onAdjustTodayCounter
    }

    var body: some View {
        let palette = card.palette

        VStack(alignment: .leading, spacing: 14) {
            // Заголовок и текущая серия — отдельная кнопка, чтобы избежать вложенных кнопок в SwiftUI.
            Button(action: onSelectCard) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(card.habit.displayTitle)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.accent)
                        .lineLimit(1)

                    Spacer(minLength: 8)

                    Text(card.streakText)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.black.opacity(0.45))
                        .lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // 7-дневная лента с независимыми кнопками для каждого дня.
            HStack(spacing: 0) {
                ForEach(card.weekDays) { day in
                    Button {
                        onTapDay(day.dayKey)
                    } label: {
                        VStack(spacing: 6) {
                            Text(day.weekday.shortTitle)
                                .font(.system(size: 11, weight: day.isToday ? .semibold : .medium, design: .rounded))
                                .foregroundStyle(
                                    day.isToday
                                        ? palette.accent
                                        : Color.black.opacity(day.isScheduled ? 0.45 : 0.28)
                                )

                            DayCircleView(
                                label: day.dayNumberText,
                                progress: day.progress,
                                isCompleted: day.isCompleted,
                                isToday: day.isToday,
                                isScheduled: day.isScheduled,
                                isFuture: false,
                                palette: palette,
                                diameter: 34
                            )
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(day.weekday.shortTitle), \(day.dayNumberText)")
                    .accessibilityValue(dayAccessibilityValue(for: day))
                }
            }

            if let counterText = card.counterProgressText {
                HStack {
                    Spacer()
                    counterControlPill(text: counterText, palette: palette)
                    Spacer()
                }
            }

            Button(action: onSelectCard) {
                Text(card.summaryText)
                    .font(.system(size: 12, weight: .regular, design: .rounded))
                    .foregroundStyle(Color.black.opacity(0.48))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(palette.cardBackground)
                .onTapGesture(perform: onSelectCard)
        )
    }

    // MARK: - Subviews & Helpers

    private func counterControlPill(text: String, palette: HabitPalette) -> some View {
        HStack(spacing: 8) {
            Button {
                onAdjustTodayCounter(-1)
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(card.todayValue > 0 ? palette.accent : Color.black.opacity(0.25))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(card.todayValue <= 0)
            .accessibilityLabel("Уменьшить значение на сегодня")

            Button(action: onSelectCard) {
                Text(text)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.accent)
                    .monospacedDigit()
                    .lineLimit(1)
                    .padding(.horizontal, 4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                onAdjustTodayCounter(1)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(palette.accent)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Увеличить значение на сегодня")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill(palette.subCardBackground.opacity(0.9))
        )
    }

    private func dayAccessibilityValue(for day: HabitWeekDayState) -> String {
        if card.habit.goalType.isCounter {
            return "\(day.value) из \(day.targetValue)"
        }
        return day.isCompleted ? "Выполнено" : "Не выполнено"
    }
}

private struct HabitCardPreviewGallery: View {
    private var cards: [HabitCardPresentation] {
        let engine = CalendarEngine()
        let today = engine.dayKey(for: Date())
        let seed = StarterTemplates.starterSeed(referenceDay: today, calendarEngine: engine)
        let progress = ProgressCalculator(calendarEngine: engine)
        let streak = StreakCalculator(calendarEngine: engine)

        return seed.habits.map { habit in
            let entries = Dictionary(
                seed.entries.filter { $0.habitID == habit.id }.map { ($0.dayKey, $0.value) },
                uniquingKeysWith: { max($0, $1) }
            )
            let weekDays = progress.weekStrip(habit: habit, entriesByDay: entries, referenceDay: today)
            let streakSummary = streak.calculate(habit: habit, entriesByDay: entries, referenceDay: today)
            let monthSummary = progress.monthSummary(
                habit: habit,
                year: today.year,
                month: today.month,
                entriesByDay: entries,
                referenceDay: today
            )
            let todayValue = entries[today] ?? 0
            return HabitCardPresentation(
                habit: habit,
                theme: habit.theme,
                weekDays: weekDays,
                streakSummary: streakSummary,
                monthSummary: monthSummary,
                todayValue: todayValue,
                isScheduledToday: habit.schedule.isScheduled(on: engine.weekday(for: today)),
                streakText: HabitFormatting.streakText(for: streakSummary),
                summaryText: HabitFormatting.monthSummarySentence(for: monthSummary),
                counterProgressText: HabitFormatting.counterProgressText(value: todayValue, goalType: habit.goalType)
            )
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ForEach(cards) { card in
                    HabitCardView(
                        card: card,
                        onSelectCard: {},
                        onTapDay: { _ in },
                        onAdjustTodayCounter: { _ in }
                    )
                }
            }
            .padding(18)
        }
        .background(Color(red: 0.985, green: 0.985, blue: 0.99))
    }
}

#Preview {
    HabitCardPreviewGallery()
}
