import SwiftUI

enum MainTab: String, CaseIterable {
    case games = "Games"
    case discover = "Discover"
    case `import` = "Import"
    case settings = "Settings"

    var icon: String {
        switch self {
        case .games: return "gamecontroller.fill"
        case .discover: return "sparkles"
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
    @State private var showDiscordPrompt = false
    @AppStorage("zrpg.hideDiscordPrompt.v1") private var hideDiscordPrompt = false
    @Namespace private var dockNamespace

    private var baseCanvas: Color {
        AppColors.canvas(colorScheme)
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
                case .discover:
                    DiscoverView(openImport: { selectedTab = .import })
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
            .id(selectedTab)
            .transition(.asymmetric(
                insertion: .opacity.combined(with: .offset(y: 8)),
                removal: .opacity
            ))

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

            if showDiscordPrompt {
                DiscordPromptView(
                    onDismiss: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            showDiscordPrompt = false
                        }
                    },
                    onDontShowAgain: {
                        hideDiscordPrompt = true
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            showDiscordPrompt = false
                        }
                    }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.94)))
                .zIndex(50)
            }
        }
        .onAppear {
            if !hideDiscordPrompt {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        showDiscordPrompt = true
                    }
                }
            }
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
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.76)) {
                        selectedTab = tab
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 16, weight: .semibold))
                            .scaleEffect(isSelected ? 1.08 : 1.0)
                        if isSelected {
                            Text(tab.rawValue)
                                .font(.system(size: 14, weight: .semibold))
                                .lineLimit(1)
                                .transition(.opacity.combined(with: .scale(scale: 0.85)))
                        }
                    }
                    .foregroundStyle(isSelected ? Color.white : AppColors.secondaryText(colorScheme))
                    .padding(.horizontal, isSelected ? 20 : 18)
                    .frame(height: 46)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(store.themeConfig.accent.gradient)
                                .matchedGeometryEffect(id: "activeDockPill", in: dockNamespace)
                                .shadow(color: store.themeConfig.accent.startColor.opacity(0.45), radius: 10, y: 4)
                        }
                    }
                }
                .buttonStyle(TactilePressStyle(scale: 0.91, haptics: false))
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .background(AppColors.card(colorScheme).opacity(0.95), in: Capsule())
        .overlay(
            Capsule()
                .stroke(AppColors.border(colorScheme), lineWidth: 0.9)
        )
        .shadow(color: .black.opacity(0.55), radius: 22, y: 10)
    }
}
