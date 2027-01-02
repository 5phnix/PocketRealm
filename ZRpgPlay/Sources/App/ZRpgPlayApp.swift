import SwiftUI

@main
struct ZRpgPlayApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
                    .accessibilityAddTraits(.isModal)
                }
            }
            .onOpenURL { url in
                EngineLogger.shared.log("[App] Opened URL: \(url.lastPathComponent)")
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { showSplash = false }
                store.importGameArchive(from: url)
            }
            .onChange(of: scenePhase) { newPhase in
                if newPhase == .active {
                    EngineLogger.shared.log("[App] Scene became active")
                }
                if newPhase == .background, let active = store.activeGame {
                    EngineLogger.shared.log("[App] Background backup for \(active.title)")
                    store.backupSavesOnExit(for: active)
                }
            }
        }
    }
}
