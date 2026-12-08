import SwiftUI
import UIKit

@main
struct TornFlightPlannerApp: App {
    @StateObject private var state = AppState()

    init() {
        // Force the whole app into the Matrix look: black chrome, green text.
        let nav = UINavigationBar.appearance()
        nav.backgroundColor = .black
        nav.barTintColor = .black
        nav.titleTextAttributes = [.foregroundColor: UIColor.systemGreen]
        nav.largeTitleTextAttributes = [.foregroundColor: UIColor.systemGreen]

        let tab = UITabBar.appearance()
        tab.backgroundColor = .black
        tab.barTintColor = .black
        tab.tintColor = UIColor.systemGreen
        tab.unselectedItemTintColor = UIColor.systemGreen.withAlphaComponent(0.45)

        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = .black
        tab.standardAppearance = appearance
        tab.scrollEdgeAppearance = appearance

        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithOpaqueBackground()
        navAppearance.backgroundColor = .black
        navAppearance.titleTextAttributes = [.foregroundColor: UIColor.systemGreen]
        navAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.systemGreen]
        nav.standardAppearance = navAppearance
        nav.scrollEdgeAppearance = navAppearance
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
                .preferredColorScheme(.dark)
                .task { await NotificationManager.shared.requestAuth() }
        }
    }
}
