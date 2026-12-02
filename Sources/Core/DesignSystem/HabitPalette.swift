import SwiftUI

/// Режим оформления интерфейса приложения.
enum AppAppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    static let storageKey = "habit_calendar.appearance_mode"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system:
            return "Системная"
        case .light:
            return "Светлая"
        case .dark:
            return "Тёмная"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

/// Визуальная палитра карточки и детального экрана, привязанная к HabitThemeToken.
struct HabitPalette: Equatable, Sendable {
    let cardBackground: Color
    let detailBackground: Color
    let subCardBackground: Color
    let accent: Color
    let mutedCircle: Color

    /// Контрастный цвет текста и иконок поверх заполненного акцентного фона.
    var accentContrastForeground: Color { .white }

    static func resolve(
        _ token: HabitThemeToken,
        colorScheme: ColorScheme = .light
    ) -> HabitPalette {
        switch colorScheme {
        case .dark:
            return darkPalette(for: token)
        default:
            return lightPalette(for: token)
        }
    }

    private static func lightPalette(for token: HabitThemeToken) -> HabitPalette {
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

    private static func darkPalette(for token: HabitThemeToken) -> HabitPalette {
        switch token {
        case .amber:
            return HabitPalette(
                cardBackground: Color(red: 0.18, green: 0.16, blue: 0.12),
                detailBackground: Color(red: 0.13, green: 0.11, blue: 0.09),
                subCardBackground: Color(red: 0.24, green: 0.21, blue: 0.15),
                accent: Color(red: 0.93, green: 0.65, blue: 0.20),
                mutedCircle: Color(red: 0.29, green: 0.25, blue: 0.18)
            )
        case .blue:
            return HabitPalette(
                cardBackground: Color(red: 0.12, green: 0.16, blue: 0.21),
                detailBackground: Color(red: 0.09, green: 0.12, blue: 0.16),
                subCardBackground: Color(red: 0.17, green: 0.22, blue: 0.29),
                accent: Color(red: 0.36, green: 0.64, blue: 0.99),
                mutedCircle: Color(red: 0.22, green: 0.28, blue: 0.36)
            )
        case .violet:
            return HabitPalette(
                cardBackground: Color(red: 0.16, green: 0.14, blue: 0.21),
                detailBackground: Color(red: 0.12, green: 0.10, blue: 0.16),
                subCardBackground: Color(red: 0.22, green: 0.19, blue: 0.29),
                accent: Color(red: 0.64, green: 0.48, blue: 0.98),
                mutedCircle: Color(red: 0.27, green: 0.24, blue: 0.36)
            )
        case .mint:
            return HabitPalette(
                cardBackground: Color(red: 0.11, green: 0.18, blue: 0.15),
                detailBackground: Color(red: 0.08, green: 0.13, blue: 0.11),
                subCardBackground: Color(red: 0.15, green: 0.24, blue: 0.20),
                accent: Color(red: 0.24, green: 0.76, blue: 0.54),
                mutedCircle: Color(red: 0.20, green: 0.30, blue: 0.26)
            )
        case .coral:
            return HabitPalette(
                cardBackground: Color(red: 0.20, green: 0.13, blue: 0.13),
                detailBackground: Color(red: 0.14, green: 0.10, blue: 0.10),
                subCardBackground: Color(red: 0.26, green: 0.18, blue: 0.18),
                accent: Color(red: 0.96, green: 0.46, blue: 0.43),
                mutedCircle: Color(red: 0.32, green: 0.22, blue: 0.22)
            )
        case .indigo:
            return HabitPalette(
                cardBackground: Color(red: 0.14, green: 0.15, blue: 0.22),
                detailBackground: Color(red: 0.10, green: 0.11, blue: 0.16),
                subCardBackground: Color(red: 0.19, green: 0.20, blue: 0.30),
                accent: Color(red: 0.48, green: 0.53, blue: 0.96),
                mutedCircle: Color(red: 0.24, green: 0.26, blue: 0.37)
            )
        }
    }
}
