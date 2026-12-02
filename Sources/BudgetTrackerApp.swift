import SwiftUI

@main
struct BudgetTrackerApp: App {
    @StateObject private var store = BudgetStore()
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedMonth: Date = Date()

    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView(selectedMonth: $selectedMonth)
                    .tabItem {
                        Label("账单", systemImage: "list.bullet.rectangle.portrait")
                    }

                StatsView(selectedMonth: $selectedMonth)
                    .tabItem {
                        Label("统计", systemImage: "chart.pie.fill")
                    }

                SettingsView(selectedMonth: $selectedMonth)
                    .tabItem {
                        Label("设置", systemImage: "gearshape.fill")
                    }
            }
            .environmentObject(store)
            .onChange(of: scenePhase) { newPhase in
                if newPhase == .background {
                    store.lockPrivacyOnBackground()
                }
            }
        }
    }
}
