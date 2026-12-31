import SwiftUI

@main
struct ZRpgPlayApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = AppStore()
    @State private var showSplash = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootTabView()
                    .environmentObject(store)
                    .preferredColorScheme(store.themeConfig.appearance.colorScheme)

                if showSplash {
                    AnimatedSplashView(accent: store.themeConfig.accent) {
                        showSplash = false
                    }
                    .transition(.opacity)
                    .zIndex(100)
                }
            }
            .onOpenURL { url in
                showSplash = false
                store.importGameArchive(from: url)
            }
        }
    }
}
