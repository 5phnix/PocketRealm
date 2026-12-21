import SwiftUI
import ZIPFoundation

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    var openTheme: () -> Void
    var openControllers: () -> Void

    @State private var editingNickname = false
    @State private var draftNickname = ""
    @State private var showAboutSheet = false
    @State private var showLicensesSheet = false
    @State private var showPrivacySheet = false
    @State private var showTipJarSheet = false
    @State private var showSmokeTestSheet = false
    @State private var backupAllURL: URL?
    @State private var backupAlertMessage: String?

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
                    .foregroundStyle(AppColors.primaryText(colorScheme))
                    .frame(maxWidth: .infinity, alignment: .center)

                // Adventurer Card (Manic EMU style!)
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Adventurer Card")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(AppColors.primaryText(colorScheme))

                            HStack(spacing: 4) {
                                Text("Nickname:")
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                                Text(store.themeConfig.nickname)
                                    .fontWeight(.semibold)
                                    .foregroundStyle(AppColors.primaryText(colorScheme))
                            }
                            .font(.subheadline)

                            HStack(spacing: 4) {
                                Text("Play Time:")
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                                Text(store.totalPlaytimeFormatted)
                                    .foregroundStyle(AppColors.primaryText(colorScheme).opacity(0.9))
                            }
                            .font(.subheadline)

                            HStack(spacing: 4) {
                                Text("Joined:")
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                                Text(joinedFormatted)
                                    .foregroundStyle(AppColors.primaryText(colorScheme).opacity(0.9))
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
                .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                .onTapGesture {
                    draftNickname = store.themeConfig.nickname
                    editingNickname = true
                }

                // General Section
                settingsGroup(title: "General") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Appearance")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppColors.primaryText(colorScheme))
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
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button(action: openControllers) {
                        settingsRow(icon: "gamecontroller.fill", iconColor: .cyan, title: "Controllers", subtitle: "\(store.controlConfig.style.shortTitle) • \(store.controlConfig.directionalStyle.shortTitle)")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Default Rotation")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(AppColors.primaryText(colorScheme))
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
                    Toggle("Auto-Backup Saves on Exit", isOn: $store.controlConfig.autoBackupSaves)
                        .tint(store.themeConfig.accent.startColor)
                }

                // About Section
                settingsGroup(title: "About") {
                    if let discordURL = URL(string: "https://discord.gg/BgtqebFu7q") {
                        Link(destination: discordURL) {
                            settingsRow(icon: "bubble.left.and.bubble.right.fill", iconColor: Color(red: 0.345, green: 0.396, blue: 0.949), title: "Join Discord", subtitle: "Updates, help & game testing")
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.97))

                        Divider().background(Color.white.opacity(0.08))
                    }

                    Button {
                        showAboutSheet = true
                    } label: {
                        settingsRow(icon: "person.crop.circle.fill", iconColor: .indigo, title: "About Me & App", subtitle: "Created by 5phnix • v2.7.0")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        showLicensesSheet = true
                    } label: {
                        settingsRow(icon: "doc.text.fill", iconColor: .teal, title: "Open Source Licenses", subtitle: "18 bundled libraries & notices")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        showPrivacySheet = true
                    } label: {
                        settingsRow(icon: "lock.shield.fill", iconColor: .green, title: "Privacy Policy", subtitle: "100% on-device • no tracking")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        showTipJarSheet = true
                    } label: {
                        settingsRow(icon: "cup.and.saucer.fill", iconColor: .orange, title: "Support PocketRealm", subtitle: "Optional tip jar")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        showSmokeTestSheet = true
                    } label: {
                        settingsRow(icon: "checklist", iconColor: .mint, title: "iPhone Smoke-Test Guide", subtitle: "Verify engines, keys, saves & audio")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        createBackupAllZip()
                    } label: {
                        settingsRow(icon: "archivebox.fill", iconColor: .cyan, title: "Backup All Saves & Shots", subtitle: "Export one .zip before re-signing")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    if let backupAllURL {
                        ShareLink(item: backupAllURL) {
                            Label("Share Backup (.zip)", systemImage: "square.and.arrow.up")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(Color.cyan.opacity(0.2), in: RoundedRectangle(cornerRadius: 10))
                                .foregroundStyle(.cyan)
                        }
                    }

                    Divider().background(Color.white.opacity(0.08))

                    HStack {
                        Text("Engines")
                        Spacer()
                        Text("MZ / MV / XP / HTML5 / SWF").foregroundStyle(AppColors.secondaryText(colorScheme))
                    }
                    .font(.subheadline)
                    Divider().background(Color.white.opacity(0.08))
                    HStack {
                        Text("Games Installed")
                        Spacer()
                        Text("\(store.games.count)").foregroundStyle(AppColors.secondaryText(colorScheme))
                    }
                    .font(.subheadline)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 110)
        }
        .sheet(isPresented: $showAboutSheet) {
            AboutView()
                .environmentObject(store)
        }
        .sheet(isPresented: $showLicensesSheet) {
            OpenSourceLicensesView()
        }
        .sheet(isPresented: $showPrivacySheet) {
            PrivacyPolicyView()
        }
        .sheet(isPresented: $showTipJarSheet) {
            TipJarView()
                .environmentObject(store)
        }
        .sheet(isPresented: $showSmokeTestSheet) {
            SmokeTestGuideView()
        }
        .alert("Backup All", isPresented: Binding(
            get: { backupAlertMessage != nil },
            set: { if !$0 { backupAlertMessage = nil } }
        )) {
            Button("OK", role: .cancel) { backupAlertMessage = nil }
        } message: {
            Text(backupAlertMessage ?? "")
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

    private func createBackupAllZip() {
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        let prDir = docs.appendingPathComponent("PocketRealm", isDirectory: true)
        guard fm.fileExists(atPath: prDir.path) else {
            backupAlertMessage = "No PocketRealm data found yet to back up."
            return
        }
        let zipURL = fm.temporaryDirectory.appendingPathComponent("PocketRealm-FullBackup.zip")
        try? fm.removeItem(at: zipURL)
        do {
            try fm.zipItem(at: prDir, to: zipURL)
            backupAllURL = zipURL
            backupAlertMessage = "Backup ready! Tap 'Share Backup (.zip)' below to save it to Files or iCloud."
        } catch {
            backupAlertMessage = "Backup failed: \(error.localizedDescription)"
        }
    }

    private func settingsGroup<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(AppColors.secondaryText(colorScheme))
                .padding(.leading, 6)

            VStack(alignment: .leading, spacing: 12) {
                content()
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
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
                    .foregroundStyle(AppColors.primaryText(colorScheme))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(AppColors.secondaryText(colorScheme))
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.35))
        }
    }
}
