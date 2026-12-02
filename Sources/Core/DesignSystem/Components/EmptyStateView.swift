import SwiftUI

/// Универсальное пустое состояние для списка привычек, поиска и архива.
struct EmptyStateView: View {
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
                .font(.system(size: 28, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(width: 68, height: 68)
                .background(
                    Circle()
                        .fill(Color.secondary.opacity(0.12))
                )
                .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 19, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(subtitle)
                    .font(.system(size: 14, weight: .regular, design: .rounded))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let primaryButtonTitle,
               !primaryButtonTitle.isEmpty,
               let onPrimaryAction {
                Button(action: onPrimaryAction) {
                    Text(primaryButtonTitle)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.background)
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

#Preview("Без кнопки") {
    EmptyStateView(
        title: "Ничего не найдено",
        subtitle: "Попробуйте изменить поисковый запрос.",
        systemImage: "magnifyingglass"
    )
}
