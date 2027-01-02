import SwiftUI

struct ThemeSheetView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    // Accent Color Swatches
                    sectionCard(title: "Theme Colors") {
                        Picker("Appearance", selection: $store.themeConfig.appearance) {
                            ForEach(AppearanceMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel("App appearance mode")
                        .accessibilityHint("Switches between System, Dark, and Light appearance")

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(AccentTheme.allCases) { theme in
                                    let selected = store.themeConfig.accent == theme
                                    Button {
                                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.78)) {
                                            store.themeConfig.accent = theme
                                        }
                                    } label: {
                                        VStack(spacing: 5) {
                                            Circle()
                                                .fill(theme.previewGradient)
                                                .frame(width: 42, height: 42)
                                                .overlay(
                                                    Circle()
                                                        .stroke(selected ? Color.white : Color.clear, lineWidth: 2.5)
                                                        .padding(-3)
                                                )
                                            Text(theme.rawValue)
                                                .font(.system(size: 10, weight: selected ? .bold : .medium))
                                                .foregroundStyle(selected ? .white : .white.opacity(0.55))
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.8)
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(TactilePressStyle(scale: 0.9))
                                    .accessibilityLabel("\(theme.rawValue) Theme")
                                    .accessibilityHint("Applies \(theme.rawValue) accent theme")
                                    .accessibilityAddTraits(selected ? .isSelected : [])
                                }
                            }
                            .padding(.horizontal, 4)
                            .padding(.vertical, 4)
                        }
                    }

                    // Cover Card Live Preview + Corner Radius
                    sectionCard(title: "Card Style & Corners") {
                        VStack(spacing: 14) {
                            ZStack(alignment: .topLeading) {
                                RoundedRectangle(cornerRadius: CGFloat(store.themeConfig.cardCornerRadius), style: .continuous)
                                    .fill(store.themeConfig.accent.previewGradient)
                                    .frame(width: 112, height: 112)
                                    .overlay(
                                        Image(systemName: "sparkles")
                                            .font(.title)
                                            .foregroundStyle(.white.opacity(0.8))
                                            .accessibilityHidden(true)
                                    )
                                if !store.themeConfig.hideEngineBadge {
                                    Text("MZ")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(Color.black.opacity(0.55), in: Capsule())
                                        .padding(7)
                                        .accessibilityHidden(true)
                                }
                            }
                            if !store.themeConfig.hideGameTitle {
                                Text("Sample Game")
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                    .foregroundStyle(.white.opacity(0.9))
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Card corner radius preview")

                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Corner Radius").font(.subheadline).lineLimit(1)
                                Spacer()
                                Text("\(Int(store.themeConfig.cardCornerRadius)) pt").font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.65))
                            }
                            .accessibilityHidden(true)
                            Slider(value: $store.themeConfig.cardCornerRadius, in: 4...28)
                                .tint(store.themeConfig.accent.startColor)
                                .accessibilityLabel("Card corner radius")
                                .accessibilityValue("\(Int(store.themeConfig.cardCornerRadius)) points")
                        }

                        Toggle("Hide Game Title", isOn: $store.themeConfig.hideGameTitle)
                            .accessibilityHint("Hides game titles below library cards")
                        Toggle("Hide Engine Badge", isOn: $store.themeConfig.hideEngineBadge)
                            .accessibilityHint("Hides engine badges on library cards")
                        Toggle("Show Playtime on Cards", isOn: $store.themeConfig.showPlaytimeOnCards)
                            .accessibilityHint("Displays recorded playtime on library cards")
                    }

                    // Games per Row (Manic EMU 2 / 3 / 4 / 5!)
                    sectionCard(title: "Game Library") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Games per Row")
                                .font(.subheadline)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(.white.opacity(0.9))
                                .accessibilityHidden(true)
                            Picker("Games per Row", selection: $store.themeConfig.gamesPerRow) {
                                Text("2").tag(2)
                                Text("3").tag(3)
                                Text("4").tag(4)
                                Text("5").tag(5)
                            }
                            .pickerStyle(.segmented)
                            .accessibilityLabel("Games per row")
                            .accessibilityHint("Sets the number of game cards per row in the library grid")
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Sort By")
                                .font(.subheadline)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(.white.opacity(0.9))
                                .accessibilityHidden(true)
                            Picker("Sort By", selection: $store.themeConfig.sortBy) {
                                ForEach(GameSortMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .accessibilityLabel("Sort games by")
                            .accessibilityHint("Chooses how games are sorted in the library")
                        }
                    }

                    Button {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.78)) {
                            store.themeConfig.resetAppearanceToDefaults()
                        }
                    } label: {
                        Text("Reset Theme to Defaults")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.96))
                    .accessibilityHint("Restores default colors, radius, and layout")
                }
                .padding(16)
            }
            .background(Color(red: 0.055, green: 0.055, blue: 0.075).ignoresSafeArea())
            .navigationTitle("Theme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.white.opacity(0.7))
                            .contentShape(Circle())
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.92))
                    .accessibilityLabel("Close Theme")
                    .accessibilityHint("Closes the theme settings")
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func sectionCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(.white.opacity(0.55))
                .textCase(.uppercase)
                .accessibilityAddTraits(.isHeader)

            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 0.8))
    }
}
