import SwiftUI

@main
struct BandNaviApp: App {
    @StateObject private var notificationManager = NotificationManager.shared
    @StateObject private var navigationEngine = NavigationEngine()
    @StateObject private var placesStore = SavedPlacesStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(notificationManager)
                .environmentObject(navigationEngine)
                .environmentObject(placesStore)
                .onAppear {
                    notificationManager.configure()
                    navigationEngine.requestLocationPermission()
                }
        }
    }
}
