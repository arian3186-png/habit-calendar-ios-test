import UIKit

/// Контракт генерации тактильного отклика для пользовательских действий.
protocol HapticsProviding: Sendable {
    @MainActor func impactLight()
    @MainActor func notifySuccess()
    @MainActor func selectionChanged()
}

/// Реализация тактильного отклика на базе генераторов UIKit.
@MainActor
final class UIKitHapticService: HapticsProviding {
    nonisolated init() {}

    func impactLight() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred()
    }

    func notifySuccess() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }

    func selectionChanged() {
        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }
}

/// Заглушка тактильного отклика для тестов и SwiftUI-превью.
struct NoOpHapticService: HapticsProviding {
    init() {}

    @MainActor func impactLight() {}

    @MainActor func notifySuccess() {}

    @MainActor func selectionChanged() {}
}
