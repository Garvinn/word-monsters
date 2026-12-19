import SwiftUI

@main
struct WordMonstersApp: App {
    @State private var appState = AppState()
    @State private var auth = AuthStore()
    @State private var router = AppRouter()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
                .environment(auth)
                .environment(router)
                .tint(WMColor.orange.base)
                .preferredColorScheme(.light)
        }
    }
}
