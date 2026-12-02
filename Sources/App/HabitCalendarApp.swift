import Combine
import SwiftUI
import UIKit

@main
@MainActor
struct HabitCalendarApp: App {
    @State private var container = AppContainer.makeLive()

    var body: some Scene {
        WindowGroup {
            HabitsListView(container: container)
                .preferredColorScheme(container.appearanceMode.colorScheme)
                .task {
                    await container.syncAllReminders()
                }
                .onReceive(
                    NotificationCenter.default
                        .publisher(for: .NSCalendarDayChanged)
                        .receive(on: RunLoop.main)
                ) { _ in
                    container.notifyDataChanged()
                }
                .onReceive(
                    NotificationCenter.default
                        .publisher(for: UIApplication.significantTimeChangeNotification)
                        .receive(on: RunLoop.main)
                ) { _ in
                    container.notifyDataChanged()
                }
        }
    }
}
