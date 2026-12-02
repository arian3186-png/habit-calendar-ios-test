import SwiftUI

struct HabitCardView: View {
    let habit: HabitItem

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(habit.title)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundColor(habit.theme.accent)

                Spacer()

                Text(habit.streakText)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(Color.black.opacity(0.45))
            }

            HStack(spacing: 0) {
                ForEach(habit.weekDays) { day in
                    VStack(spacing: 6) {
                        Text(day.weekday)
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(Color.black.opacity(0.45))

                        ZStack {
                            Circle()
                                .fill(day.isCompleted ? habit.theme.accent : habit.theme.mutedCircle)
                                .frame(width: 34, height: 34)

                            if day.isToday {
                                Circle()
                                    .stroke(habit.theme.accent.opacity(0.45), lineWidth: 2)
                                    .frame(width: 40, height: 40)
                            }

                            Text(day.dayNumber)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(day.isCompleted ? .white : habit.theme.accent.opacity(0.85))
                        }
                        .frame(height: 40)
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            Text(habit.summaryText)
                .font(.system(size: 12, weight: .regular, design: .rounded))
                .foregroundColor(Color.black.opacity(0.48))
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(habit.theme.cardBackground)
        )
    }
}