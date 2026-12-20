import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    var openTheme: () -> Void
    var openControllers: () -> Void

    @State private var editingNickname = false
    @State private var draftNickname = ""

    private var joinedFormatted: String {
        let df = DateFormatter()
        df.dateFormat = "dd MMM yyyy"
        return df.string(from: store.themeConfig.joinedDate)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text("Settings")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .center)

                // Adventurer Card (Manic EMU style!)
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Adventurer Card")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(.white)

                            HStack(spacing: 4) {
                                Text("Nickname:")
                                    .foregroundStyle(.white.opacity(0.6))
                                Text(store.themeConfig.nickname)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.white)
                            }
                            .font(.subheadline)

                            HStack(spacing: 4) {
                                Text("Play Time:")
                                    .foregroundStyle(.white.opacity(0.6))
                                Text(store.totalPlaytimeFormatted)
                                    .foregroundStyle(.white.opacity(0.9))
                            }
                            .font(.subheadline)

                            HStack(spacing: 4) {
                                Text("Joined:")
                                    .foregroundStyle(.white.opacity(0.6))
                                Text(joinedFormatted)
                                    .foregroundStyle(.white.opacity(0.9))
                            }
                            .font(.subheadline)
                        }

                        Spacer()

                        ZStack {
                            Circle()
                                .fill(store.themeConfig.accent.previewGradient)
                                .frame(width: 68, height: 68)
                            Image(systemName: "gamecontroller.fill")
                                .font(.system(size: 28))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .padding(18)
                .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.09), lineWidth: 0.8))
                .onTapGesture {
                    draftNickname = store.themeConfig.nickname
                    editingNickname = true
                }

                // General Section
                settingsGroup(title: "General") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Appearance")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white)
                        Picker("Appearance", selection: $store.themeConfig.appearance) {
                            ForEach(AppearanceMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.vertical, 4)

                    Divider().background(Color.white.opacity(0.08))

                    Button(action: openTheme) {
                        settingsRow(icon: "paintpalette.fill", iconColor: .purple, title: "Theme", subtitle: "\(store.themeConfig.accent.rawValue) • \(store.themeConfig.gamesPerRow) per row")
                    }
                    .buttonStyle(.plain)

                    Divider().background(Color.white.opacity(0.08))

                    Button(action: openControllers) {
                        settingsRow(icon: "gamecontroller.fill", iconColor: .cyan, title: "Controllers", subtitle: "\(store.controlConfig.style.shortTitle) • \(store.controlConfig.directionalStyle.shortTitle)")
                    }
                    .buttonStyle(.plain)

                    Divider().background(Color.white.opacity(0.08))

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Default Rotation")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white)
                        Picker("Rotation", selection: $store.controlConfig.orientationMode) {
                            ForEach(OrientationMode.allCases) { mode in
                                Text(mode.shortTitle).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(.vertical, 4)

                    Divider().background(Color.white.opacity(0.08))

                    Toggle("Haptic Feedback", isOn: $store.controlConfig.hapticsEnabled)
                        .tint(store.themeConfig.accent.startColor)
                    Toggle("Auto-Fade Idle Controls", isOn: $store.controlConfig.autoFadeControls)
                        .tint(store.themeConfig.accent.startColor)
                    Toggle("Show Extra Keys (Menu / Shift / F5)", isOn: $store.controlConfig.showExtraKeys)
                        .tint(store.themeConfig.accent.startColor)
                    Toggle("Hide Pad on Bluetooth Controller", isOn: $store.controlConfig.hideOnController)
                        .tint(store.themeConfig.accent.startColor)
                }

                // About Section
                settingsGroup(title: "About") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.6.2").foregroundStyle(.white.opacity(0.55))
                    }
                    .font(.subheadline)
                    Divider().background(Color.white.opacity(0.08))
                    HStack {
                        Text("Engines")
                        Spacer()
                        Text("RPG Maker MZ / MV / HTML5 / SWF").foregroundStyle(.white.opacity(0.55))
                    }
                    .font(.subheadline)
                    Divider().background(Color.white.opacity(0.08))
                    HStack {
                        Text("Games Installed")
                        Spacer()
                        Text("\(store.games.count)").foregroundStyle(.white.opacity(0.55))
                    }
                    .font(.subheadline)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 110)
        }
        .alert("Edit Nickname", isPresented: $editingNickname) {
            TextField("Nickname", text: $draftNickname)
            Button("Save") {
                let trimmed = draftNickname.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    store.themeConfig.nickname = trimmed
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func settingsGroup<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white.opacity(0.5))
                .padding(.leading, 6)

            VStack(alignment: .leading, spacing: 12) {
                content()
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 0.8))
        }
    }

    private func settingsRow(icon: String, iconColor: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(iconColor)
                .frame(width: 30, height: 30)
                .background(iconColor.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.55))
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.35))
        }
    }
}
