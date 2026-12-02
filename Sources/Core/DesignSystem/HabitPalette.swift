import SwiftUI

/// Визуальная палитра карточки и детального экрана, привязанная к HabitThemeToken.
struct HabitPalette: Equatable, Sendable {
    let cardBackground: Color
    let detailBackground: Color
    let subCardBackground: Color
    let accent: Color
    let mutedCircle: Color

    static func resolve(_ token: HabitThemeToken) -> HabitPalette {
        switch token {
        case .amber:
            return HabitPalette(
                cardBackground: Color(red: 0.99, green: 0.95, blue: 0.86),
                detailBackground: Color(red: 0.99, green: 0.96, blue: 0.89),
                subCardBackground: Color(red: 0.97, green: 0.91, blue: 0.77),
                accent: Color(red: 0.89, green: 0.61, blue: 0.16),
                mutedCircle: Color(red: 0.96, green: 0.89, blue: 0.73)
            )
        case .blue:
            return HabitPalette(
                cardBackground: Color(red: 0.91, green: 0.95, blue: 1.0),
                detailBackground: Color(red: 0.93, green: 0.96, blue: 1.0),
                subCardBackground: Color(red: 0.84, green: 0.91, blue: 0.99),
                accent: Color(red: 0.25, green: 0.54, blue: 0.95),
                mutedCircle: Color(red: 0.82, green: 0.90, blue: 0.98)
            )
        case .violet:
            return HabitPalette(
                cardBackground: Color(red: 0.95, green: 0.92, blue: 1.0),
                detailBackground: Color(red: 0.96, green: 0.94, blue: 1.0),
                subCardBackground: Color(red: 0.90, green: 0.85, blue: 0.99),
                accent: Color(red: 0.52, green: 0.34, blue: 0.94),
                mutedCircle: Color(red: 0.88, green: 0.83, blue: 0.98)
            )
        case .mint:
            return HabitPalette(
                cardBackground: Color(red: 0.90, green: 0.97, blue: 0.93),
                detailBackground: Color(red: 0.92, green: 0.98, blue: 0.95),
                subCardBackground: Color(red: 0.82, green: 0.94, blue: 0.87),
                accent: Color(red: 0.16, green: 0.65, blue: 0.44),
                mutedCircle: Color(red: 0.80, green: 0.92, blue: 0.85)
            )
        case .coral:
            return HabitPalette(
                cardBackground: Color(red: 1.0, green: 0.93, blue: 0.92),
                detailBackground: Color(red: 1.0, green: 0.95, blue: 0.94),
                subCardBackground: Color(red: 0.99, green: 0.86, blue: 0.84),
                accent: Color(red: 0.91, green: 0.37, blue: 0.34),
                mutedCircle: Color(red: 0.98, green: 0.84, blue: 0.82)
            )
        case .indigo:
            return HabitPalette(
                cardBackground: Color(red: 0.92, green: 0.93, blue: 0.99),
                detailBackground: Color(red: 0.94, green: 0.95, blue: 1.0),
                subCardBackground: Color(red: 0.85, green: 0.87, blue: 0.98),
                accent: Color(red: 0.34, green: 0.39, blue: 0.88),
                mutedCircle: Color(red: 0.83, green: 0.85, blue: 0.96)
            )
        }
    }
}
