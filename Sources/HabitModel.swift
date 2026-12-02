import SwiftUI

struct HabitDay: Identifiable {
    let id = UUID()
    let weekday: String
    let dayNumber: String
    let isCompleted: Bool
    let isToday: Bool
}

struct HabitTheme {
    let cardBackground: Color
    let detailBackground: Color
    let subCardBackground: Color
    let accent: Color
    let mutedCircle: Color
}

struct HabitItem: Identifiable {
    let id = UUID()
    let title: String
    let streakText: String
    let streakCount: Int
    let completionPercent: Int
    let summaryText: String
    let monthlyFractionText: String
    let theme: HabitTheme
    let weekDays: [HabitDay]
    let completedMonthDays: Set<Int>

    static let samples: [HabitItem] = [
        HabitItem(
            title: "Зарядка 💪",
            streakText: "14 дней подряд",
            streakCount: 14,
            completionPercent: 76,
            summaryText: "Завершено на 76% за месяц (19 из 25)",
            monthlyFractionText: "19 из 25 за месяц",
            theme: HabitTheme(
                cardBackground: Color(red: 0.99, green: 0.95, blue: 0.86),
                detailBackground: Color(red: 0.99, green: 0.96, blue: 0.89),
                subCardBackground: Color(red: 0.97, green: 0.91, blue: 0.77),
                accent: Color(red: 0.89, green: 0.61, blue: 0.16),
                mutedCircle: Color(red: 0.96, green: 0.89, blue: 0.73)
            ),
            weekDays: [
                HabitDay(weekday: "Чт", dayNumber: "15", isCompleted: true, isToday: false),
                HabitDay(weekday: "Пт", dayNumber: "16", isCompleted: true, isToday: false),
                HabitDay(weekday: "Сб", dayNumber: "17", isCompleted: true, isToday: false),
                HabitDay(weekday: "Вс", dayNumber: "18", isCompleted: true, isToday: false),
                HabitDay(weekday: "Пн", dayNumber: "19", isCompleted: true, isToday: false),
                HabitDay(weekday: "Вт", dayNumber: "20", isCompleted: true, isToday: false),
                HabitDay(weekday: "Ср", dayNumber: "21", isCompleted: true, isToday: true)
            ],
            completedMonthDays: [1, 2, 3, 5, 6, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21]
        ),
        HabitItem(
            title: "Читать 20 страниц 📖",
            streakText: "5 дней подряд",
            streakCount: 5,
            completionPercent: 60,
            summaryText: "Завершено на 60% за месяц (15 из 25)",
            monthlyFractionText: "15 из 25 за месяц",
            theme: HabitTheme(
                cardBackground: Color(red: 0.91, green: 0.95, blue: 1.0),
                detailBackground: Color(red: 0.93, green: 0.96, blue: 1.0),
                subCardBackground: Color(red: 0.84, green: 0.91, blue: 0.99),
                accent: Color(red: 0.25, green: 0.54, blue: 0.95),
                mutedCircle: Color(red: 0.82, green: 0.90, blue: 0.98)
            ),
            weekDays: [
                HabitDay(weekday: "Чт", dayNumber: "15", isCompleted: true, isToday: false),
                HabitDay(weekday: "Пт", dayNumber: "16", isCompleted: false, isToday: false),
                HabitDay(weekday: "Сб", dayNumber: "17", isCompleted: true, isToday: false),
                HabitDay(weekday: "Вс", dayNumber: "18", isCompleted: true, isToday: false),
                HabitDay(weekday: "Пн", dayNumber: "19", isCompleted: true, isToday: false),
                HabitDay(weekday: "Вт", dayNumber: "20", isCompleted: true, isToday: false),
                HabitDay(weekday: "Ср", dayNumber: "21", isCompleted: true, isToday: true)
            ],
            completedMonthDays: [1, 3, 4, 6, 7, 9, 10, 12, 14, 15, 17, 18, 19, 20, 21]
        ),
        HabitItem(
            title: "Без сладкого 🍩",
            streakText: "3 дня подряд",
            streakCount: 3,
            completionPercent: 48,
            summaryText: "Завершено на 48% за месяц (12 из 25)",
            monthlyFractionText: "12 из 25 за месяц",
            theme: HabitTheme(
                cardBackground: Color(red: 0.95, green: 0.92, blue: 1.0),
                detailBackground: Color(red: 0.96, green: 0.94, blue: 1.0),
                subCardBackground: Color(red: 0.90, green: 0.85, blue: 0.99),
                accent: Color(red: 0.52, green: 0.34, blue: 0.94),
                mutedCircle: Color(red: 0.88, green: 0.83, blue: 0.98)
            ),
            weekDays: [
                HabitDay(weekday: "Чт", dayNumber: "15", isCompleted: false, isToday: false),
                HabitDay(weekday: "Пт", dayNumber: "16", isCompleted: true, isToday: false),
                HabitDay(weekday: "Сб", dayNumber: "17", isCompleted: false, isToday: false),
                HabitDay(weekday: "Вс", dayNumber: "18", isCompleted: false, isToday: false),
                HabitDay(weekday: "Пн", dayNumber: "19", isCompleted: true, isToday: false),
                HabitDay(weekday: "Вт", dayNumber: "20", isCompleted: true, isToday: false),
                HabitDay(weekday: "Ср", dayNumber: "21", isCompleted: true, isToday: true)
            ],
            completedMonthDays: [2, 4, 5, 8, 9, 11, 13, 14, 16, 19, 20, 21]
        )
    ]
}