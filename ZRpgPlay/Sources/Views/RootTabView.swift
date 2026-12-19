import SwiftUI

enum MainTab: String, CaseIterable {
    case library = "Library"
    case saves = "Saves"
    case settings = "Settings"

    var icon: String {
        switch self {
        case .library: return "square.stack.fill"
        case .saves: return "arrow.down.doc.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct RootTabView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedTab: MainTab = .library

    var body: some View {
        ZStack(alignment: .bottom) {
            // Deep obsidian base with blurred real cover art ambient glow
            Color(red: 0.04, green: 0.045, blue: 0.07)
                .ignoresSafeArea()

            if let featured = store.featuredGame, let cover = store.coverImage(for: featured) {
                Image(uiImage: cover)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .blur(radius: 65)
                    .opacity(0.32)
                    .ignoresSafeArea()
            } else {
                RadialGradient(
                    colors: [
                        (store.featuredGame?.gradientColors.first ?? Color(red: 0.28, green: 0.25, blue: 0.65)).opacity(0.3),
                        Color.clear
                    ],
                    center: .top,
                    startRadius: 20,
                    endRadius: 420
                )
                .ignoresSafeArea()
            }

            // Active tab content
            Group {
                switch selectedTab {
                case .library:
                    LibraryView(openSettings: { selectedTab = .settings })
                case .saves:
                    SavesView()
                case .settings:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Subtle bottom fade so scrolled cards soften cleanly behind the floating pill
            LinearGradient(
                colors: [
                    Color.clear,
                    Color(red: 0.04, green: 0.045, blue: 0.07).opacity(0.85),
                    Color(red: 0.04, green: 0.045, blue: 0.07)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 110)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)

            // Concept 2 floating Liquid Glass pill tab bar
            floatingTabBar
                .padding(.bottom, 8)
        }
        .fullScreenCover(item: $store.activeGame) { game in
            GamePlayerView(game: game)
                .environmentObject(store)
        }
    }

    private var floatingTabBar: some View {
        HStack(spacing: 6) {
            ForEach(MainTab.allCases, id: \.self) { tab in
                let isSelected = selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 16, weight: .semibold))
                        Text(tab.rawValue)
                            .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                    }
                    .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.55))
                    .frame(width: 92, height: 50)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(Color.white.opacity(0.18))
                                .overlay(
                                    Capsule()
                                        .stroke(Color.white.opacity(0.25), lineWidth: 0.8)
                                )
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule()
                .stroke(Color.white.opacity(0.18), lineWidth: 0.8)
        )
        .shadow(color: .black.opacity(0.45), radius: 20, y: 10)
    }
}
