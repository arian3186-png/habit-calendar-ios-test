import SwiftUI

/// Индикатор календарного дня с поддержкой частичного прогресса, выделения «сегодня» и неактивных дней.
struct DayCircleView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .caption) private var textScaleBase: CGFloat = 10

    let label: String
    let progress: Double
    let isCompleted: Bool
    let isToday: Bool
    let isScheduled: Bool
    let isFuture: Bool
    let palette: HabitPalette
    let diameter: CGFloat
    private let customIncompleteTextColor: Color?

    init(
        label: String,
        progress: Double = 0,
        isCompleted: Bool = false,
        isToday: Bool = false,
        isScheduled: Bool = true,
        isFuture: Bool = false,
        palette: HabitPalette,
        diameter: CGFloat = 34,
        incompleteTextColor: Color? = nil
    ) {
        self.label = label
        self.progress = progress
        self.isCompleted = isCompleted
        self.isToday = isToday
        self.isScheduled = isScheduled
        self.isFuture = isFuture
        self.palette = palette
        self.diameter = diameter
        self.customIncompleteTextColor = incompleteTextColor
    }

    var incompleteTextColor: Color {
        customIncompleteTextColor ?? palette.accent.opacity(colorScheme == .dark ? 0.95 : 0.85)
    }

    private var clampedProgress: Double {
        guard progress.isFinite else { return 0 }
        return min(1.0, max(0.0, progress))
    }

    private var hasPartialProgress: Bool {
        !isCompleted && clampedProgress > 0 && clampedProgress < 1
    }

    private var scaledFontSize: CGFloat {
        let baseSize = max(10, diameter * 0.37)
        let scale = min(1.2, max(0.9, textScaleBase / 10))
        return baseSize * scale
    }

    private var circleFillColor: Color {
        if isCompleted {
            return palette.accent
        }
        if isFuture {
            return palette.mutedCircle.opacity(colorScheme == .dark ? 0.42 : 0.35)
        }
        if !isScheduled {
            return palette.mutedCircle.opacity(colorScheme == .dark ? 0.56 : 0.48)
        }
        return palette.mutedCircle
    }

    private var labelColor: Color {
        if isCompleted {
            return palette.accentContrastForeground
        }
        if isFuture {
            return incompleteTextColor.opacity(colorScheme == .dark ? 0.50 : 0.45)
        }
        if !isScheduled {
            return incompleteTextColor.opacity(colorScheme == .dark ? 0.62 : 0.55)
        }
        return incompleteTextColor
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(circleFillColor)
                .frame(width: diameter, height: diameter)

            if hasPartialProgress {
                let arcSize = diameter + 1.5
                Circle()
                    .stroke(
                        palette.accent.opacity(isFuture ? 0.14 : (colorScheme == .dark ? 0.24 : 0.18)),
                        lineWidth: 2.2
                    )
                    .frame(width: arcSize, height: arcSize)

                Circle()
                    .trim(from: 0, to: clampedProgress)
                    .stroke(
                        palette.accent.opacity(isFuture ? 0.50 : (colorScheme == .dark ? 0.95 : 0.85)),
                        style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: arcSize, height: arcSize)
            }

            if isToday {
                Circle()
                    .stroke(
                        palette.accent.opacity(
                            isCompleted
                                ? (colorScheme == .dark ? 0.68 : 0.55)
                                : (colorScheme == .dark ? 0.58 : 0.45)
                        ),
                        lineWidth: 1.8
                    )
                    .frame(width: diameter + 6, height: diameter + 6)
            }

            Text(label)
                .font(.system(size: scaledFontSize, weight: .semibold, design: .rounded))
                .foregroundStyle(labelColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 2)
        }
        .frame(width: diameter + 6, height: diameter + 6)
        .animation(.spring(response: 0.3, dampingFraction: 0.82), value: clampedProgress)
        .animation(.easeInOut(duration: 0.2), value: isCompleted)
    }
}

private struct DayCirclePreviewGallery: View {
    @Environment(\.colorScheme) private var colorScheme

    private var palette: HabitPalette {
        HabitPalette.resolve(.blue, colorScheme: colorScheme)
    }

    var body: some View {
        HStack(spacing: 12) {
            DayCircleView(
                label: "18",
                progress: 1,
                isCompleted: true,
                isToday: false,
                isScheduled: true,
                isFuture: false,
                palette: palette
            )
            DayCircleView(
                label: "19",
                progress: 0.5,
                isCompleted: false,
                isToday: true,
                isScheduled: true,
                isFuture: false,
                palette: palette
            )
            DayCircleView(
                label: "20",
                progress: 0,
                isCompleted: false,
                isToday: false,
                isScheduled: false,
                isFuture: false,
                palette: palette
            )
            DayCircleView(
                label: "21",
                progress: 0,
                isCompleted: false,
                isToday: false,
                isScheduled: true,
                isFuture: true,
                palette: palette
            )
        }
        .padding()
        .background(palette.cardBackground)
    }
}

#Preview("Светлая тема") {
    DayCirclePreviewGallery()
        .preferredColorScheme(.light)
}

#Preview("Тёмная тема") {
    DayCirclePreviewGallery()
        .preferredColorScheme(.dark)
}
