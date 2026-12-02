import SwiftUI

/// Карточка привычки в основном списке с 7-дневной лентой отметок и быстрым счётчиком.
struct HabitCardView: View {
    @Environment(\.colorScheme) private var colorScheme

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

    private var secondaryTextColor: Color {
        Color.primary.opacity(colorScheme == .dark ? 0.65 : 0.48)
    }

    var body: some View {
        let palette = card.palette(for: colorScheme)

        VStack(alignment: .leading, spacing: 14) {
            // Заголовок и текущая серия — отдельная кнопка с borderless-стилем для безопасной работы внутри List.
            Button(action: onSelectCard) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(card.habit.displayTitle)
                        .font(.system(.headline, design: .rounded, weight: .semibold))
                        .foregroundStyle(palette.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    Spacer(minLength: 8)

                    Text(card.streakText)
                        .font(.system(.caption, design: .rounded, weight: .medium))
                        .foregroundStyle(secondaryTextColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)

            // 7-дневная лента с независимыми borderless-кнопками для каждого дня.
            HStack(spacing: 0) {
                ForEach(card.weekDays) { day in
                    Button {
                        onTapDay(day.dayKey)
                    } label: {
                        VStack(spacing: 6) {
                            Text(day.weekday.shortTitle)
                                .font(.system(.caption2, design: .rounded, weight: day.isToday ? .semibold : .medium))
                                .foregroundStyle(
                                    day.isToday
                                        ? palette.accent
                                        : Color.primary.opacity(
                                            day.isScheduled
                                                ? (colorScheme == .dark ? 0.65 : 0.46)
                                                : (colorScheme == .dark ? 0.38 : 0.28)
                                        )
                                )
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)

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
                    .buttonStyle(.borderless)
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
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(secondaryTextColor)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(palette.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(palette.accent.opacity(colorScheme == .dark ? 0.16 : 0.0), lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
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
                    .foregroundStyle(
                        card.todayValue > 0
                            ? palette.accent
                            : Color.primary.opacity(colorScheme == .dark ? 0.30 : 0.25)
                    )
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(card.todayValue <= 0)
            .accessibilityLabel("Уменьшить значение на сегодня")

            Button(action: onSelectCard) {
                Text(text)
                    .font(.system(.caption, design: .rounded, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)

            Button {
                onAdjustTodayCounter(1)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(palette.accent)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Увеличить значение на сегодня")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill(palette.subCardBackground.opacity(colorScheme == .dark ? 0.95 : 0.9))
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
        .background(Color(.systemBackground))
    }
}

#Preview("Светлая тема") {
    HabitCardPreviewGallery()
        .preferredColorScheme(.light)
}

#Preview("Тёмная тема") {
    HabitCardPreviewGallery()
        .preferredColorScheme(.dark)
}
