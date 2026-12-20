import SwiftUI

enum MainTab: String, CaseIterable {
    case games = "Games"
    case `import` = "Import"
    case settings = "Settings"

    var icon: String {
        switch self {
        case .games: return "gamecontroller.fill"
        case .import: return "tray.and.arrow.down.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct RootTabView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedTab: MainTab = .games
    @State private var showThemeSheet = false
    @State private var showControllerSheet = false

    private var baseCanvas: Color {
        colorScheme == .light
            ? Color(red: 0.95, green: 0.95, blue: 0.97)
            : Color(red: 0.055, green: 0.055, blue: 0.075)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // True edge-to-edge adaptive canvas
            baseCanvas
                .ignoresSafeArea()

            // Active tab content
            Group {
                switch selectedTab {
                case .games:
                    LibraryView(
                        openTheme: { showThemeSheet = true },
                        openControllers: { showControllerSheet = true },
                        openImport: { selectedTab = .import }
                    )
                case .import:
                    ImportView()
                case .settings:
                    SettingsView(
                        openTheme: { showThemeSheet = true },
                        openControllers: { showControllerSheet = true }
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Bottom subtle fade scrim behind the floating capsule
            LinearGradient(
                colors: [
                    Color.clear,
                    baseCanvas.opacity(0.88),
                    baseCanvas
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 100)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)

            // Manic-style expanding gradient active pill floating dock
            floatingDock
                .padding(.bottom, 10)
        }
        .sheet(isPresented: $showThemeSheet) {
            ThemeSheetView()
                .environmentObject(store)
        }
        .sheet(isPresented: $showControllerSheet) {
            ControllerSheetView()
                .environmentObject(store)
        }
        .fullScreenCover(item: $store.activeGame) { game in
            GamePlayerView(game: game)
                .environmentObject(store)
        }
    }

    private var floatingDock: some View {
        HStack(spacing: 6) {
            ForEach(MainTab.allCases, id: \.self) { tab in
                let isSelected = selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                        selectedTab = tab
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 16, weight: .semibold))
                        if isSelected {
                            Text(tab.rawValue)
                                .font(.system(size: 14, weight: .semibold))
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.6))
                    .padding(.horizontal, isSelected ? 20 : 18)
                    .frame(height: 46)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(store.themeConfig.accent.gradient)
                                .shadow(color: store.themeConfig.accent.startColor.opacity(0.45), radius: 10, y: 4)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .background(Color(red: 0.12, green: 0.12, blue: 0.15).opacity(0.92), in: Capsule())
        .overlay(
            Capsule()
                .stroke(Color.white.opacity(0.12), lineWidth: 0.9)
        )
        .shadow(color: .black.opacity(0.55), radius: 22, y: 10)
    }
}
