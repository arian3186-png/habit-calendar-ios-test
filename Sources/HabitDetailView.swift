import SwiftUI

struct HabitDetailView: View {
    let habit: HabitItem
    @Environment(\.dismiss) private var dismiss

    private let weekdays = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
    private let leadingEmptySlots = 3 // Октябрь 2026 начинается в четверг
    private let daysInMonth = 31

    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)
    }

    var body: some View {
        ZStack {
            habit.theme.detailBackground
                .ignoresSafeArea()

            VStack(spacing: 22) {
                // Верхняя панель
                HStack {
                    Button("Изменить") {
                        // Заглушка для тестового UI
                    }
                    .font(.system(size: 16, weight: .regular, design: .rounded))
                    .foregroundColor(.primary)

                    Spacer()

                    Text(habit.title)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(habit.theme.accent)

                    Spacer()

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.primary)
                            .frame(width: 30, height: 30)
                    }
                }
                .padding(.top, 8)

                // Заголовок месяца
                HStack {
                    Spacer()
                    Text("Октябрь 2026")
                        .font(.system(size: 17, weight: .medium, design: .rounded))
                        .foregroundColor(.primary)
                    Spacer()
                }
                .overlay(alignment: .trailing) {
                    HStack(spacing: 18) {
                        Image(systemName: "chevron.left")
                        Image(systemName: "chevron.right")
                    }
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Color.black.opacity(0.6))
                }

                // Сетка календаря
                VStack(spacing: 12) {
                    LazyVGrid(columns: gridColumns, spacing: 10) {
                        ForEach(weekdays, id: \.self) { name in
                            Text(name)
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundColor(Color.black.opacity(0.42))
                                .frame(maxWidth: .infinity)
                        }
                    }

                    LazyVGrid(columns: gridColumns, spacing: 10) {
                        ForEach(0..<leadingEmptySlots, id: \.self) { _ in
                            Color.clear
                                .frame(height: 38)
                        }

                        ForEach(1...daysInMonth, id: \.self) { day in
                            let isCompleted = habit.completedMonthDays.contains(day)
                            let isToday = day == 21
                            let label = String(format: "%02d", day)

                            ZStack {
                                Circle()
                                    .fill(isCompleted ? habit.theme.accent : habit.theme.mutedCircle.opacity(0.65))
                                    .frame(width: 36, height: 36)

                                if isToday {
                                    Circle()
                                        .stroke(habit.theme.accent.opacity(0.65), lineWidth: 2)
                                        .frame(width: 42, height: 42)
                                }

                                Text(label)
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundColor(isCompleted ? .white : .white.opacity(0.9))
                            }
                            .frame(height: 38)
                        }
                    }
                }

                // Карточки статистики
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(habit.theme.subCardBackground)

                        ZStack {
                            Circle()
                                .stroke(habit.theme.accent.opacity(0.2), lineWidth: 8)
                                .frame(width: 118, height: 118)

                            Circle()
                                .trim(from: 0, to: CGFloat(habit.completionPercent) / 100.0)
                                .stroke(habit.theme.accent, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                                .frame(width: 118, height: 118)

                            VStack(spacing: 2) {
                                Text("Завершено на")
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .foregroundColor(Color.black.opacity(0.45))

                                Text("\(habit.completionPercent)%")
                                    .font(.system(size: 28, weight: .bold, design: .rounded))
                                    .foregroundColor(.primary)

                                Text(habit.monthlyFractionText)
                                    .font(.system(size: 9, weight: .regular, design: .rounded))
                                    .foregroundColor(Color.black.opacity(0.45))
                            }
                        }
                    }
                    .frame(height: 156)

                    ZStack(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(habit.theme.subCardBackground)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(habit.streakCount)")
                                .font(.system(size: 30, weight: .bold, design: .rounded))
                                .foregroundColor(.primary)

                            Text("Дней\nподряд")
                                .font(.system(size: 12, weight: .regular, design: .rounded))
                                .foregroundColor(Color.black.opacity(0.5))
                        }
                        .padding(18)
                    }
                    .frame(height: 156)
                }

                // Нижняя кнопка - / +
                HStack(spacing: 24) {
                    Image(systemName: "minus")
                    Divider()
                        .frame(height: 18)
                    Image(systemName: "plus")
                }
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(Color.black.opacity(0.35))
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(
                    Capsule()
                        .fill(habit.theme.subCardBackground.opacity(0.85))
                )

                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
    }
}