import SwiftData
import SwiftUI
import UIKit

@main
struct DaylistApp: App {
    @Environment(\.scenePhase) private var scenePhase

    private let modelContainer: ModelContainer
    @State private var store: DaylistStore
    @State private var reminderManager = ReminderManager()

    init() {
        Self.configureSolidAppearance()
        let container = SharedModelContainer.makeContainer()
        self.modelContainer = container
        self._store = State(initialValue: DaylistStore(modelContext: container.mainContext))
    }

    var body: some Scene {
        WindowGroup {
            RootTabView(store: store, reminderManager: reminderManager)
                .preferredColorScheme(.light)
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        store.checkDayChange()
                        syncReminders()
                    }
                }
                .onChange(of: store.todoRecords.count) { _, _ in
                    syncReminders()
                }
                .task {
                    syncReminders()
                }
        }
        .modelContainer(modelContainer)
    }

    private func syncReminders() {
        let today = DaylistLogic.todayKey()
        let active = store.activeTodos
        let todayPending = active.filter { $0.dateKey == today && !$0.done }.count
        let overdueCount = DaylistLogic.overdueTodos(from: active, today: today).count
        Task {
            await reminderManager.syncSchedule(todayPendingCount: todayPending, overdueCount: overdueCount)
        }
    }

    private static func configureSolidAppearance() {
        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithOpaqueBackground()
        tabAppearance.backgroundColor = UIColor(Theme.surface)
        tabAppearance.shadowColor = UIColor(Theme.line)
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance

        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithOpaqueBackground()
        navAppearance.backgroundColor = UIColor(Theme.bg)
        navAppearance.shadowColor = .clear
        navAppearance.titleTextAttributes = [.foregroundColor: UIColor(Theme.ink)]
        navAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor(Theme.ink)]
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
        UINavigationBar.appearance().compactAppearance = navAppearance
    }
}
