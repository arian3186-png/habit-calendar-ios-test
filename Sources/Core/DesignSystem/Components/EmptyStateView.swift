import SwiftUI

/// Универсальное пустое состояние для списка привычек, поиска и архива.
struct EmptyStateView: View {
    @ScaledMetric(relativeTo: .title2) private var iconBadgeSize: CGFloat = 68

    let title: String
    let subtitle: String
    let systemImage: String
    let primaryButtonTitle: String?
    let onPrimaryAction: (() -> Void)?

    init(
        title: String,
        subtitle: String,
        systemImage: String,
        primaryButtonTitle: String? = nil,
        onPrimaryAction: (() -> Void)? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.primaryButtonTitle = primaryButtonTitle
        self.onPrimaryAction = onPrimaryAction
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(.title2, design: .rounded, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: min(iconBadgeSize, 96), height: min(iconBadgeSize, 96))
                .background(
                    Circle()
                        .fill(Color(.secondarySystemFill))
                )
                .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text(title)
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(subtitle)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(Color.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let primaryButtonTitle,
               !primaryButtonTitle.isEmpty,
               let onPrimaryAction {
                Button(action: onPrimaryAction) {
                    Text(primaryButtonTitle)
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(Color(.systemBackground))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                        .background(
                            Capsule()
                                .fill(Color.primary)
                        )
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 36)
        .frame(maxWidth: .infinity)
    }
}

#Preview("С кнопкой") {
    EmptyStateView(
        title: "Пока нет привычек",
        subtitle: "Добавьте первую привычку, чтобы отслеживать прогресс каждый день.",
        systemImage: "calendar.badge.plus",
        primaryButtonTitle: "Создать привычку",
        onPrimaryAction: {}
    )
}

#Preview("Тёмная тема") {
    EmptyStateView(
        title: "Пока нет привычек",
        subtitle: "Добавьте первую привычку, чтобы отслеживать прогресс каждый день.",
        systemImage: "calendar.badge.plus",
        primaryButtonTitle: "Создать привычку",
        onPrimaryAction: {}
    )
    .background(Color(.systemBackground))
    .preferredColorScheme(.dark)
}

#Preview("Без кнопки") {
    EmptyStateView(
        title: "Ничего не найдено",
        subtitle: "Попробуйте изменить поисковый запрос.",
        systemImage: "magnifyingglass"
    )
}
