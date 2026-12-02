import SwiftData
import SwiftUI

@main
@MainActor
struct HabitCalendarApp: App {
    @State private var container = AppContainer.makeLive()

    var body: some Scene {
        WindowGroup {
            HabitsListView(container: container)
                .preferredColorScheme(.light)
                .task {
                    await container.syncAllReminders()
                }
        }
        .modelContainer(container.modelContainer)
    }
}
