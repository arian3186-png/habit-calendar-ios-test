import SwiftUI

/// Основные вкладки нижней панели навигации приложения.
enum AppTab: Hashable, Sendable {
    case habits
    case stats
    case settings
}

/// Корневая оболочка приложения с 3 вкладками: Привычки, Статистика и Настройки.
@MainActor
struct MainTabView: View {
    let container: AppContainer

    @State private var selectedTab: AppTab = .habits
    @State private var router = AppRouter()
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let surface = AppSurfacePalette.resolve(colorScheme: colorScheme)

        TabView(selection: $selectedTab) {
            HabitsListView(container: container, router: router)
                .tabItem {
                    Label("Привычки", systemImage: "checkmark.circle")
                }
                .tag(AppTab.habits)

            StatsView(
                container: container,
                onSelectHabit: { id in
                    selectedTab = .habits
                    router.openDetail(habitID: id)
                }
            )
            .tabItem {
                Label("Статистика", systemImage: "chart.bar.xaxis")
            }
            .tag(AppTab.stats)

            SettingsView(container: container, showsDismissButton: false)
                .tabItem {
                    Label("Настройки", systemImage: "gearshape")
                }
                .tag(AppTab.settings)
        }
        .tint(surface.warmAccent)
        .onAppear {
            handlePendingDeepLinkIfNeeded()
        }
        .onChange(of: container.pendingDeepLinkHabitID) { _, _ in
            handlePendingDeepLinkIfNeeded()
        }
    }

    private func handlePendingDeepLinkIfNeeded() {
        guard let habitID = container.consumePendingDeepLinkHabitID() else { return }
        selectedTab = .habits
        router.openDetail(habitID: habitID)
    }
}

#Preview("Светлая тема") {
    MainTabView(container: AppContainer.makePreview())
        .preferredColorScheme(.light)
}

#Preview("Тёмная тема") {
    MainTabView(container: AppContainer.makePreview())
        .preferredColorScheme(.dark)
}
