import SwiftUI

/// Анимированное круговое кольцо прогресса.
struct ProgressRingView: View {
    let progress: Double
    let lineWidth: CGFloat
    let accentColor: Color
    let trackColor: Color
    let size: CGFloat

    init(
        progress: Double,
        lineWidth: CGFloat = 8,
        accentColor: Color,
        trackColor: Color? = nil,
        size: CGFloat = 118
    ) {
        self.progress = progress
        self.lineWidth = lineWidth
        self.accentColor = accentColor
        self.trackColor = trackColor ?? accentColor.opacity(0.2)
        self.size = size
    }

    private var clampedProgress: Double {
        guard progress.isFinite else { return 0 }
        return min(1.0, max(0.0, progress))
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: clampedProgress)
                .stroke(
                    accentColor,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .opacity(clampedProgress > 0 ? 1 : 0)
        }
        .frame(width: size, height: size)
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: clampedProgress)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Прогресс")
        .accessibilityValue("\(Int((clampedProgress * 100).rounded()))%")
    }
}

#Preview {
    HStack(spacing: 24) {
        ProgressRingView(
            progress: 0.72,
            lineWidth: 8,
            accentColor: HabitPalette.resolve(.amber).accent,
            trackColor: HabitPalette.resolve(.amber).accent.opacity(0.2),
            size: 118
        )
        ProgressRingView(
            progress: 0,
            lineWidth: 8,
            accentColor: HabitPalette.resolve(.blue).accent,
            trackColor: HabitPalette.resolve(.blue).accent.opacity(0.2),
            size: 80
        )
    }
    .padding()
}
