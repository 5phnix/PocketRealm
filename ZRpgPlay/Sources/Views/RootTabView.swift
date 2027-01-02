import SwiftUI

enum MainTab: String, CaseIterable, Sendable {
    case games = "Games"
    case discover = "Discover"
    case `import` = "Import"
    case settings = "Settings"

    var displayTitle: String {
        switch self {
        case .games: return "Library"
        default: return rawValue
        }
    }

    var icon: String {
        switch self {
        case .games: return "square.grid.2x2.fill"
        case .discover: return "sparkles"
        case .import: return "arrow.down.circle.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct RootTabView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedTab: MainTab = .games
    @State private var showThemeSheet = false
    @State private var showControllerSheet = false
    @State private var showDiscordPrompt = false
    @AppStorage("zrpg.hideDiscordPrompt.v1") private var hideDiscordPrompt = false
    @ObservedObject private var updateChecker = UpdateChecker.shared

    private static let tabFeedback = UIImpactFeedbackGenerator(style: .light)

    private var baseCanvas: Color {
        AppColors.canvas(colorScheme)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // True edge-to-edge adaptive canvas
            baseCanvas
                .ignoresSafeArea()
                .accessibilityHidden(true)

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
            .transition(reduceMotion ? .opacity : .asymmetric(
                insertion: .opacity.combined(with: .offset(y: 8)),
                removal: .opacity
            ))

            // Native iOS-style translucent tab bar
            nativeTabBar

            if showDiscordPrompt {
                DiscordPromptView(
                    onDismiss: {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.85)) {
                            showDiscordPrompt = false
                        }
                    },
                    onDontShowAgain: {
                        hideDiscordPrompt = true
                        withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.85)) {
                            showDiscordPrompt = false
                        }
                    }
                )
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.94)))
                .zIndex(50)
            }
        }
        .onAppear {
            if !hideDiscordPrompt {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                    guard !hideDiscordPrompt, store.activeGame == nil else { return }
                    withAnimation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.82)) {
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

    private var nativeTabBar: some View {
        HStack(spacing: 0) {
            ForEach(MainTab.allCases, id: \.self) { tab in
                let isSelected = selectedTab == tab
                Button {
                    if selectedTab != tab {
                        Self.tabFeedback.prepare()
                        Self.tabFeedback.impactOccurred()
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 19, weight: isSelected ? .semibold : .regular))
                                .accessibilityHidden(true)
                            if tab == .settings, updateChecker.availableUpdate != nil, !updateChecker.dismissed {
                                Circle()
                                    .fill(Color.cyan)
                                    .frame(width: 7, height: 7)
                                    .offset(x: 4, y: -2)
                                    .accessibilityHidden(true)
                            }
                        }
                        Text(tab.displayTitle)
                            .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(isSelected ? store.themeConfig.accent.startColor : AppColors.secondaryText(colorScheme))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(TactilePressStyle(scale: 0.94))
                .accessibilityLabel(tab.displayTitle)
                .accessibilityValue((tab == .settings && updateChecker.availableUpdate != nil && !updateChecker.dismissed) ? "Update available" : "")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityHint("Switches to \(tab.displayTitle) tab")
            }
        }
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppColors.border(colorScheme))
                .frame(height: 0.5)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tab bar")
    }
}
