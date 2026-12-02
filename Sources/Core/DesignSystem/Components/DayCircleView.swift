import SwiftUI

/// Индикатор календарного дня с поддержкой частичного прогресса, выделения «сегодня» и неактивных дней.
struct DayCircleView: View {
    let label: String
    let progress: Double
    let isCompleted: Bool
    let isToday: Bool
    let isScheduled: Bool
    let isFuture: Bool
    let palette: HabitPalette
    let diameter: CGFloat
    let incompleteTextColor: Color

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
        self.incompleteTextColor = incompleteTextColor ?? palette.accent.opacity(0.85)
    }

    private var clampedProgress: Double {
        guard progress.isFinite else { return 0 }
        return min(1.0, max(0.0, progress))
    }

    private var hasPartialProgress: Bool {
        !isCompleted && clampedProgress > 0 && clampedProgress < 1
    }

    private var circleFillColor: Color {
        if isCompleted {
            return palette.accent
        }
        if isFuture {
            return palette.mutedCircle.opacity(0.35)
        }
        if !isScheduled {
            return palette.mutedCircle.opacity(0.48)
        }
        return palette.mutedCircle
    }

    private var labelColor: Color {
        if isCompleted {
            return .white
        }
        if isFuture {
            return incompleteTextColor.opacity(0.45)
        }
        if !isScheduled {
            return incompleteTextColor.opacity(0.55)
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
                        palette.accent.opacity(isFuture ? 0.12 : 0.18),
                        lineWidth: 2.2
                    )
                    .frame(width: arcSize, height: arcSize)

                Circle()
                    .trim(from: 0, to: clampedProgress)
                    .stroke(
                        palette.accent.opacity(isFuture ? 0.45 : 0.85),
                        style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: arcSize, height: arcSize)
            }

            if isToday {
                Circle()
                    .stroke(
                        palette.accent.opacity(isCompleted ? 0.55 : 0.45),
                        lineWidth: 1.8
                    )
                    .frame(width: diameter + 6, height: diameter + 6)
            }

            Text(label)
                .font(.system(size: max(10, diameter * 0.37), weight: .semibold, design: .rounded))
                .foregroundStyle(labelColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(width: diameter + 6, height: diameter + 6)
        .animation(.spring(response: 0.3, dampingFraction: 0.82), value: clampedProgress)
        .animation(.easeInOut(duration: 0.2), value: isCompleted)
    }
}

private struct DayCirclePreviewGallery: View {
    private let palette = HabitPalette.resolve(.blue)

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

#Preview {
    DayCirclePreviewGallery()
}
