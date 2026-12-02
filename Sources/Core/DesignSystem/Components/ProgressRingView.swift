import SwiftUI

/// Анимированное круговое кольцо прогресса.
struct ProgressRingView: View {
    @Environment(\.colorScheme) private var colorScheme

    let progress: Double
    let lineWidth: CGFloat
    let accentColor: Color
    let size: CGFloat
    private let customTrackColor: Color?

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
        self.customTrackColor = trackColor
        self.size = size
    }

    var trackColor: Color {
        customTrackColor ?? accentColor.opacity(colorScheme == .dark ? 0.24 : 0.20)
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

private struct ProgressRingPreviewGallery: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let amberPalette = HabitPalette.resolve(.amber, colorScheme: colorScheme)
        let bluePalette = HabitPalette.resolve(.blue, colorScheme: colorScheme)

        HStack(spacing: 24) {
            ProgressRingView(
                progress: 0.72,
                lineWidth: 8,
                accentColor: amberPalette.accent,
                size: 118
            )
            ProgressRingView(
                progress: 0,
                lineWidth: 8,
                accentColor: bluePalette.accent,
                size: 80
            )
        }
        .padding()
        .background(Color(.systemBackground))
    }
}

#Preview("Светлая тема") {
    ProgressRingPreviewGallery()
        .preferredColorScheme(.light)
}

#Preview("Тёмная тема") {
    ProgressRingPreviewGallery()
        .preferredColorScheme(.dark)
}
