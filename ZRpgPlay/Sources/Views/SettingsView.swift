import SwiftUI
import ZIPFoundation
import UniformTypeIdentifiers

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
    @State private var showEngineLogSheet = false
    @State private var engineLogText = ""
    @State private var copiedEngineLog = false
    @State private var copiedNetplayIP = false
    @State private var showAssignSkinSheet = false
    @State private var showBIOSManager = false
    @State private var showRestoreBackupPicker = false
    @State private var showRASheet = false
    @State private var showWebDAVSheet = false
    @State private var showRemotePlaySheet = false
    @State private var showNetplaySheet = false
    @ObservedObject private var cloudSync = CloudSyncManager.shared
    @ObservedObject private var raManager = RetroAchievementsManager.shared
    @ObservedObject private var webdavSync = WebDAVSyncManager.shared
    @ObservedObject private var netplay = NetplayManager.shared
    @ObservedObject private var updateChecker = UpdateChecker.shared
    @State private var backupAllURL: URL?
    @State private var backupAlertMessage: String?
    @State private var storageSummary = "Calculating…"
    @State private var engineLogSizeText = "0 KB"

    private static let joinedDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "dd MMM yyyy"
        return df
    }()

    private var joinedFormatted: String {
        Self.joinedDateFormatter.string(from: store.themeConfig.joinedDate)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Pinned Settings header safely below Dynamic Island / notch
            Text("Settings")
                .font(.system(size: 30, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .accessibilityAddTraits(.isHeader)
                .foregroundStyle(AppColors.primaryText(colorScheme))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 10)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {

                // Adventurer Card (Manic EMU style with gold left bars)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Adventurer Card")
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                        .foregroundStyle(AppColors.secondaryText(colorScheme))

                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            adventurerStatBar(label: "Nickname", value: store.themeConfig.nickname)
                            adventurerStatBar(label: "Play Time", value: store.totalPlaytimeFormatted)
                            adventurerStatBar(label: "Joined", value: joinedFormatted)
                        }

                        Spacer()

                        ZStack {
                            Circle()
                                .fill(store.themeConfig.accent.previewGradient)
                                .frame(width: 72, height: 72)
                            Image(systemName: "gamecontroller.fill")
                                .font(.system(size: 30))
                                .foregroundStyle(.white)
                        }
                        .accessibilityHidden(true)
                    }

                    // Adventurer Milestones & Badges strip
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(store.adventurerBadges) { badge in
                                HStack(spacing: 5) {
                                    Image(systemName: badge.icon)
                                        .font(.system(size: 10, weight: .bold))
                                        .accessibilityHidden(true)
                                    Text(badge.title)
                                        .font(.system(size: 10, weight: .semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                }
                                .foregroundStyle(badge.unlocked ? badge.color : AppColors.secondaryText(colorScheme).opacity(0.55))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    badge.unlocked ? badge.color.opacity(0.16) : AppColors.surface(colorScheme),
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule().strokeBorder(
                                        badge.unlocked ? badge.color.opacity(0.45) : AppColors.border(colorScheme),
                                        lineWidth: 0.7
                                    )
                                )
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("\(badge.title), \(badge.unlocked ? "Unlocked" : "Locked")")
                            }
                        }
                    }
                    .padding(.top, 4)
                }
                .padding(16)
                .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .onTapGesture {
                    draftNickname = store.themeConfig.nickname
                    editingNickname = true
                }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Tap to edit your adventurer nickname")

                // General Section (Manic EMU style: small colored logo icon on every row!)
                settingsGroup(title: "General") {
                    HStack(spacing: 12) {
                        settingsIconBadge("circle.lefthalf.filled", color: Color(red: 0.55, green: 0.52, blue: 0.98))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Appearance")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                            Text(store.themeConfig.appearance.rawValue)
                                .font(.caption)
                                .lineLimit(1)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                        }
                        .accessibilityElement(children: .combine)
                        Spacer()
                        HStack(spacing: 4) {
                            appearanceIconPill("moon.fill", active: store.themeConfig.appearance == .dark, hint: "Switches app appearance to Dark Mode") {
                                store.themeConfig.appearance = .dark
                            }
                            .accessibilityLabel("Dark Mode")
                            .accessibilityAddTraits(store.themeConfig.appearance == .dark ? .isSelected : [])
                            appearanceIconPill("sun.max.fill", active: store.themeConfig.appearance == .light, hint: "Switches app appearance to Light Mode") {
                                store.themeConfig.appearance = .light
                            }
                            .accessibilityLabel("Light Mode")
                            .accessibilityAddTraits(store.themeConfig.appearance == .light ? .isSelected : [])
                            appearanceIconPill("circle.lefthalf.filled", active: store.themeConfig.appearance == .system, hint: "Matches system Dark or Light appearance") {
                                store.themeConfig.appearance = .system
                            }
                            .accessibilityLabel("System Appearance")
                            .accessibilityAddTraits(store.themeConfig.appearance == .system ? .isSelected : [])
                        }
                        .padding(3)
                        .background(AppColors.surface(colorScheme), in: Capsule())
                    }
                    .padding(.vertical, 2)

                    Divider()

                    Button(action: openTheme) {
                        settingsRow(icon: "paintpalette", iconColor: .orange, title: "Theme", subtitle: "\(store.themeConfig.accent.rawValue) • \(store.themeConfig.gamesPerRow) per row")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Customizes accent theme, card corners, and grid columns")

                    Divider()

                    Button {
                        showAssignSkinSheet = true
                    } label: {
                        settingsRow(icon: "tshirt", iconColor: .pink, title: "Assign Skin", subtitle: "Per-engine controller skins & previews")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Assigns controller skins per game engine")

                    Divider()

                    Button(action: openControllers) {
                        settingsRow(icon: "gamecontroller", iconColor: .cyan, title: "Controllers", subtitle: "\(store.controlConfig.style.shortTitle) • \(store.controlConfig.directionalStyle.shortTitle)")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Configures virtual pad layout and physical controllers")

                    Divider()

                    settingsToggleRow(icon: "externaldrive.badge.checkmark", color: .green, title: "Auto-Backup Saves", subtitle: "Save .zip snapshot on exit", isOn: $store.controlConfig.autoBackupSaves)

                    Divider()

                    settingsToggleRow(icon: "icloud.and.arrow.up.fill", color: .cyan, title: "Auto-Sync Saves on Exit", subtitle: "Sync iCloud & WebDAV after closing a game", isOn: $store.controlConfig.autoSyncOnExit)

                    Divider()

                    Button {
                        showBIOSManager = true
                    } label: {
                        settingsRow(icon: "memorychip", iconColor: .purple, title: "BIOS & RTP Manager", subtitle: "PS1, NDS, GBA & RPG Maker RTP")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Manages system BIOS files and RPG Maker RTP packs")

                    Divider()

                    Button {
                        cloudSync.syncNow()
                    } label: {
                        settingsRow(icon: "icloud.and.arrow.up", iconColor: .blue, title: "iCloud / Mirror Save Sync", subtitle: cloudSync.lastSyncStatus)
                    }
                    .disabled(cloudSync.isSyncing)
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Syncs save files with iCloud Drive or local CloudMirror")

                    Divider()

                    Button {
                        showRASheet = true
                    } label: {
                        settingsRow(icon: "trophy.fill", iconColor: .yellow, title: "RetroAchievements", subtitle: raManager.statusText)
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Configures RetroAchievements account and API key")

                    Divider()

                    Button {
                        showWebDAVSheet = true
                    } label: {
                        settingsRow(icon: "server.rack", iconColor: .teal, title: "WebDAV Save Sync", subtitle: webdavSync.statusText)
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Configures WebDAV server for cloud save backups")

                    Divider()

                    Button {
                        showRemotePlaySheet = true
                    } label: {
                        settingsRow(icon: "play.tv.fill", iconColor: .blue, title: "PS4 / PC Remote Play", subtitle: "Stream PS4 or PC at 60 FPS (Chiaki / Moonlight)")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Opens PS4 and PC Remote Play configuration")

                    Divider()

                    Button {
                        showNetplaySheet = true
                    } label: {
                        settingsRow(icon: "person.2.wave.2.fill", iconColor: .mint, title: "Wi-Fi Netplay (2P Co-op)", subtitle: netplay.statusText)
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Opens 2-player Wi-Fi Netplay host and join settings")

                    Divider()

                    settingsToggleRow(icon: "waveform", color: .purple, title: "Haptic Feedback", subtitle: nil, isOn: $store.controlConfig.hapticsEnabled)

                    Divider()

                    settingsToggleRow(icon: "sparkles", color: .yellow, title: "Auto-Fade Controls", subtitle: nil, isOn: $store.controlConfig.autoFadeControls)

                    Divider()

                    settingsToggleRow(icon: "keyboard", color: .blue, title: "Extra Keys (Menu / Shift / F5)", subtitle: nil, isOn: $store.controlConfig.showExtraKeys)

                    Divider()

                    settingsToggleRow(icon: "dot.radiowaves.left.and.right", color: .indigo, title: "Hide Pad on Bluetooth", subtitle: nil, isOn: $store.controlConfig.hideOnController)

                    Divider()

                    settingsToggleRow(icon: "speaker.slash.fill", color: .red, title: "Start Games Muted", subtitle: "Launch with audio muted by default", isOn: $store.controlConfig.startMuted)
                }

                // About Section
                settingsGroup(title: "About") {
                    Link(destination: SupportLinks.discordURL) {
                        settingsRow(icon: "bubble.left.and.bubble.right.fill", iconColor: Color(red: 0.345, green: 0.396, blue: 0.949), title: "Join Discord", subtitle: "Updates, help & game testing")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Opens PocketRealm Discord invite in Safari")

                    Divider()

                    Button {
                        showAboutSheet = true
                    } label: {
                        settingsRow(icon: "person.crop.circle.fill", iconColor: .indigo, title: "About Me & App", subtitle: "Created by 5phnix • v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "3.0.0")")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Shows app version, creator info, and supported engines")

                    Divider()

                    Button {
                        showLicensesSheet = true
                    } label: {
                        settingsRow(icon: "doc.text.fill", iconColor: .teal, title: "Open Source Licenses", subtitle: "26 bundled libraries & notices")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Lists bundled open-source libraries and licenses")

                    Divider()

                    Button {
                        showPrivacySheet = true
                    } label: {
                        settingsRow(icon: "lock.shield.fill", iconColor: .green, title: "Privacy Policy", subtitle: "100% on-device • no tracking")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Shows PocketRealm's on-device privacy policy")

                    Divider()

                    Button {
                        showTipJarSheet = true
                    } label: {
                        settingsRow(icon: "cup.and.saucer.fill", iconColor: .orange, title: "Support PocketRealm", subtitle: "Optional tip jar")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Opens optional supporter links and AltStore feed")

                    Divider()

                    Button {
                        updateChecker.checkIfNeeded(force: true)
                    } label: {
                        settingsRow(icon: "arrow.triangle.2.circlepath", iconColor: .cyan, title: "Check for Updates", subtitle: updateChecker.checkStatusMessage ?? "Checks GitHub Releases for newer IPAs")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Checks GitHub for a newer PocketRealm release")

                    Divider()

                    Button {
                        showSmokeTestSheet = true
                    } label: {
                        settingsRow(icon: "checklist", iconColor: .mint, title: "iPhone Smoke-Test Guide", subtitle: "Verify engines, keys, saves & audio")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Opens interactive on-device verification checklist")

                    Divider()

                    Button {
                        engineLogText = EngineLogger.shared.readLog()
                        copiedEngineLog = false
                        showEngineLogSheet = true
                    } label: {
                        settingsRow(icon: "doc.text.magnifyingglass", iconColor: .orange, title: "Engine Debug Log", subtitle: "View & copy logs (\(engineLogSizeText))")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Opens diagnostic engine startup and error logs")

                    Divider()

                    Button {
                        createBackupAllZip()
                    } label: {
                        settingsRow(icon: "archivebox.fill", iconColor: .cyan, title: "Backup All Saves & Shots", subtitle: "Export one .zip before re-signing")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Creates a single zip archive of all saves and screenshots")

                    if let backupAllURL {
                        ShareLink(item: backupAllURL) {
                            Label("Share Backup (.zip)", systemImage: "square.and.arrow.up")
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(Color.cyan.opacity(0.2), in: RoundedRectangle(cornerRadius: 10))
                                .contentShape(RoundedRectangle(cornerRadius: 10))
                                .foregroundStyle(.cyan)
                        }
                        .accessibilityHint("Opens iOS Share sheet for the full backup archive")
                    }

                    Divider()

                    Button {
                        showRestoreBackupPicker = true
                    } label: {
                        settingsRow(icon: "arrow.counterclockwise.circle.fill", iconColor: .green, title: "Restore Full Backup (.zip)", subtitle: "Restore saves & library from a backup")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Imports a PocketRealm backup zip archive")

                    Divider()

                    Button {
                        cleanOrphanSaves()
                    } label: {
                        settingsRow(icon: "trash.circle.fill", iconColor: .orange, title: "Clean Orphan Save Folders", subtitle: "Remove leftover saves, backups & screenshots")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Removes save and screenshot folders for deleted games")

                    Divider()

                    Button {
                        clearTempCache()
                    } label: {
                        settingsRow(icon: "sparkles.rectangle.stack.fill", iconColor: .teal, title: "Clear Temp Cache", subtitle: "Remove temporary zip/export files")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))
                    .accessibilityHint("Deletes temporary files in app cache")

                    Divider()

                    infoSummaryRow("Engines", value: "Zero-JIT Native + Web")
                    Divider()
                    infoSummaryRow("Games Installed", value: "\(store.games.count)")
                    Divider()
                    infoSummaryRow("Total Playtime", value: store.totalPlaytimeFormatted)
                    Divider()
                    infoSummaryRow("Storage Used", value: storageSummary)
                        .accessibilityAddTraits(.updatesFrequently)
                    .onAppear {
                        refreshStorageSummary()
                        engineLogSizeText = EngineLogger.shared.logFileSizeFormatted()
                    }
                    .onChange(of: store.games.count) { _ in refreshStorageSummary() }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 110)
        }
        .refreshable {
            refreshStorageSummary()
            updateChecker.checkIfNeeded(force: true)
        }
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
        .sheet(isPresented: $showEngineLogSheet) {
            NavigationStack {
                ScrollViewReader { proxy in
                    ScrollView {
                        Text(engineLogText)
                            .font(.system(.caption, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .textSelection(.enabled)
                        Color.clear.frame(height: 1).id("settingsLogBottom")
                    }
                    .onAppear {
                        proxy.scrollTo("settingsLogBottom", anchor: .bottom)
                    }
                }
                .navigationTitle("Engine Debug Log")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Clear") {
                            EngineLogger.shared.clear()
                            engineLogText = "(Cleared)"
                            engineLogSizeText = "0 KB"
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundStyle(.red)
                        .buttonStyle(TactilePressStyle(scale: 0.94))
                        .accessibilityHint("Clears the saved engine debug log")
                    }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        ShareLink(item: EngineLogger.shared.logURL) {
                            Image(systemName: "square.and.arrow.up")
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Share engine debug log")
                        .accessibilityHint("Exports the engine debug log file")
                        Button(copiedEngineLog ? "Copied!" : "Copy") {
                            UIPasteboard.general.string = engineLogText
                            copiedEngineLog = true
                        }
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .buttonStyle(TactilePressStyle(scale: 0.94))
                        .accessibilityHint("Copies the engine debug log text to clipboard")
                        .task(id: copiedEngineLog) {
                            guard copiedEngineLog else { return }
                            try? await Task.sleep(nanoseconds: 1_500_000_000)
                            copiedEngineLog = false
                        }
                        Button("Done") { showEngineLogSheet = false }
                            .fontWeight(.semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityHint("Closes the engine debug log viewer")
                    }
                }
            }
        }
        .sheet(isPresented: $showAssignSkinSheet) {
            AssignSkinView()
                .environmentObject(store)
        }
        .sheet(isPresented: $showBIOSManager) {
            BIOSManagerView()
        }
        .sheet(isPresented: $showRASheet) {
            NavigationStack {
                Form {
                    Section("RetroAchievements Account") {
                        TextField("Username", text: $raManager.username)
                            .accessibilityLabel("RetroAchievements username")
                            .accessibilityHint("Enter your RetroAchievements account username")
                            .textContentType(.username)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .submitLabel(.next)
                        SecureField("Web API Key", text: $raManager.apiKey)
                            .accessibilityLabel("RetroAchievements Web API key")
                            .accessibilityHint("Enter your RetroAchievements Web API key")
                            .textContentType(.password)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .submitLabel(.done)
                        Button(raManager.isVerifying ? "Verifying…" : "Verify & Connect") {
                            Task {
                                await raManager.verifyCredentials()
                            }
                        }
                        .lineLimit(1)
                        .disabled(raManager.isVerifying || !raManager.isConfigured)
                        .accessibilityHint("Verifies your RetroAchievements username and Web API key")
                        if raManager.isConfigured {
                            Button("Sign Out", role: .destructive) {
                                raManager.signOut()
                            }
                            .lineLimit(1)
                            .accessibilityHint("Clears saved RetroAchievements credentials")
                        }
                    }
                    Section("Status") {
                        Text(raManager.statusText)
                            .foregroundStyle(.secondary)
                            .accessibilityAddTraits(.updatesFrequently)
                        if raManager.totalTruePoints > 0 {
                            Text("RetroRatio / True Points: \(raManager.totalTruePoints)")
                                .font(.caption)
                                .lineLimit(1)
                                .foregroundStyle(.secondary)
                        }
                        if !raManager.motto.isEmpty {
                            Text("\"\(raManager.motto)\"")
                                .font(.caption.italic())
                                .lineLimit(2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .navigationTitle("RetroAchievements")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { showRASheet = false }
                            .fontWeight(.semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityHint("Closes RetroAchievements settings")
                    }
                }
            }
        }
        .sheet(isPresented: $showWebDAVSheet) {
            NavigationStack {
                Form {
                    Section("WebDAV Server") {
                        TextField("https://dav.example.com/PocketRealm", text: $webdavSync.serverURL)
                            .accessibilityLabel("WebDAV server URL")
                            .accessibilityHint("Enter your WebDAV server base URL")
                            .textContentType(.URL)
                            .keyboardType(.URL)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .submitLabel(.next)
                        TextField("Username", text: $webdavSync.username)
                            .accessibilityLabel("WebDAV username")
                            .accessibilityHint("Enter your WebDAV username")
                            .textContentType(.username)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .submitLabel(.next)
                        SecureField("Password", text: $webdavSync.password)
                            .accessibilityLabel("WebDAV password")
                            .accessibilityHint("Enter your WebDAV password")
                            .textContentType(.password)
                            .submitLabel(.done)
                        Button(webdavSync.isSyncing ? "Testing…" : "Test Connection") {
                            Task { await webdavSync.testConnection() }
                        }
                        .lineLimit(1)
                        .disabled(webdavSync.isSyncing)
                        .accessibilityHint("Tests connectivity to your WebDAV server")
                        Button(webdavSync.isSyncing ? "Uploading…" : "Upload Saves Backup") {
                            Task { await webdavSync.uploadBackupZip() }
                        }
                        .lineLimit(1)
                        .disabled(webdavSync.isSyncing)
                        .accessibilityHint("Uploads a zip of local saves to your WebDAV server")
                        Button(webdavSync.isSyncing ? "Downloading…" : "Download & Restore Saves") {
                            Task { await webdavSync.downloadAndRestoreZip() }
                        }
                        .lineLimit(1)
                        .disabled(webdavSync.isSyncing)
                        .accessibilityHint("Downloads and restores saves from your WebDAV server")
                    }
                    Section("Status") {
                        Text(webdavSync.statusText)
                            .foregroundStyle(.secondary)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                }
                .navigationTitle("WebDAV Save Sync")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { showWebDAVSheet = false }
                            .fontWeight(.semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityHint("Closes WebDAV Save Sync settings")
                    }
                }
            }
        }
        .fileImporter(
            isPresented: $showRestoreBackupPicker,
            allowedContentTypes: [.zip, .archive, .data, .item],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    restoreBackupZip(from: url)
                }
            case .failure(let err):
                backupAlertMessage = "Restore failed: \(err.localizedDescription)"
            }
        }
        .sheet(isPresented: $showRemotePlaySheet) {
            RemotePlayView()
        }
        .sheet(isPresented: $showNetplaySheet) {
            NavigationStack {
                Form {
                    Section("Host Game (Player 1)") {
                        Button(netplay.isHosting ? "Stop Hosting" : "Host P2 Session") {
                            if netplay.isHosting { netplay.stop() } else { netplay.startHosting() }
                        }
                        .lineLimit(1)
                        .accessibilityHint("Starts or stops hosting a 2-player Wi-Fi Netplay session")
                        if netplay.isHosting, let ip = WiFiUploadServer.localIPAddress() {
                            Button {
                                UIPasteboard.general.string = ip
                                copiedNetplayIP = true
                            } label: {
                                HStack {
                                    Text("Your IP: \(ip) · UDP 55435")
                                        .font(.caption.monospaced())
                                        .lineLimit(1)
                                        .foregroundStyle(.green)
                                    Spacer()
                                    Label(copiedNetplayIP ? "Copied!" : "Copy", systemImage: copiedNetplayIP ? "checkmark" : "doc.on.doc")
                                        .font(.caption2.weight(.semibold))
                                        .lineLimit(1)
                                        .foregroundStyle(copiedNetplayIP ? .green : .accentColor)
                                }
                                .contentShape(Rectangle())
                            }
                            .accessibilityLabel("Copy Netplay host IP \(ip)")
                            .accessibilityHint("Copies your local IP address to clipboard")
                            .task(id: copiedNetplayIP) {
                                guard copiedNetplayIP else { return }
                                try? await Task.sleep(nanoseconds: 1_500_000_000)
                                copiedNetplayIP = false
                            }
                        }
                    }
                    Section("Join as Player 2") {
                        TextField("Host IP (e.g. 192.168.1.100)", text: $netplay.hostIP)
                            .accessibilityLabel("Netplay host IP")
                            .accessibilityHint("Enter the Player 1 host IP address")
                            .textContentType(.URL)
                            .keyboardType(.URL)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .submitLabel(.done)
                        Button(netplay.isConnected ? "Disconnect" : "Connect to Host") {
                            if netplay.isConnected { netplay.stop() } else { netplay.connectToHost() }
                        }
                        .lineLimit(1)
                        .disabled(!netplay.isConnected && netplay.hostIP.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityHint("Connects to or disconnects from the Netplay host IP")
                    }
                    Section("Status") {
                        Text(netplay.statusText)
                            .foregroundStyle(.secondary)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                }
                .navigationTitle("Wi-Fi Netplay")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { showNetplaySheet = false }
                            .fontWeight(.semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityHint("Closes Wi-Fi Netplay settings")
                    }
                }
            }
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
                .accessibilityLabel("Adventurer nickname")
                .accessibilityHint("Enter your display nickname for the Adventurer Card")
                .textContentType(.nickname)
                .submitLabel(.done)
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
        guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else {
            backupAlertMessage = "Documents directory unavailable."
            return
        }
        let prDir = docs.appendingPathComponent("PocketRealm", isDirectory: true)
        guard fm.fileExists(atPath: prDir.path) else {
            backupAlertMessage = "No PocketRealm data found yet to back up."
            return
        }
        let zipURL = fm.temporaryDirectory.appendingPathComponent("PocketRealm-FullBackup.zip")
        backupAlertMessage = "Creating backup archive… Please wait."
        Task.detached(priority: .userInitiated) {
            let bgFM = FileManager.default
            try? bgFM.removeItem(at: zipURL)
            do {
                try bgFM.zipItem(at: prDir, to: zipURL)
                await MainActor.run {
                    backupAllURL = zipURL
                    backupAlertMessage = "Backup ready! Tap 'Share Backup (.zip)' below to save it to Files or iCloud."
                }
            } catch {
                EngineLogger.shared.log("[Backup] Full backup failed: \(error.localizedDescription)")
                await MainActor.run {
                    backupAlertMessage = "Backup failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private func refreshStorageSummary() {
        let dirs = [store.gamesDirectory, store.savesDirectory, store.backupsDirectory, store.rtpDirectory]
        Task.detached(priority: .utility) {
            let totalBytes = dirs.reduce(Int64(0)) { $0 + GameImporter.directoryByteSize(at: $1) }
            let formatted = ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
            await MainActor.run {
                storageSummary = formatted
            }
        }
    }

    private nonisolated static func removeMatchingItems(
        in directory: URL,
        skipsHidden: Bool = false,
        matching predicate: (URL) -> Bool
    ) -> Int {
        let fm = FileManager.default
        let options: FileManager.DirectoryEnumerationOptions = skipsHidden ? .skipsHiddenFiles : []
        guard let items = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil, options: options) else {
            return 0
        }
        var removed = 0
        for item in items where predicate(item) {
            do {
                try fm.removeItem(at: item)
                removed += 1
            } catch {
                EngineLogger.shared.log("[Settings] Failed to remove \(item.lastPathComponent): \(error.localizedDescription)")
            }
        }
        return removed
    }

    private func clearTempCache() {
        backupAllURL = nil
        Task.detached(priority: .userInitiated) {
            let removed = Self.removeMatchingItems(in: FileManager.default.temporaryDirectory) { _ in true }
            await MainActor.run {
                refreshStorageSummary()
                backupAlertMessage = removed == 0
                    ? "Temp cache is already clean."
                    : "Cleared \(removed) temporary cache item\(removed == 1 ? "" : "s")."
            }
        }
    }

    private func cleanOrphanSaves() {
        let validIds = Set(store.games.map { $0.id.uuidString })
        let savesDir = store.savesDirectory
        let backupsDir = store.backupsDirectory
        Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else {
                await MainActor.run {
                    backupAlertMessage = "Documents directory unavailable."
                }
                return
            }
            let screenshotsDir = docs.appendingPathComponent("PocketRealm/Screenshots", isDirectory: true)
            let thumbnailsDir = docs.appendingPathComponent("PocketRealm/SaveThumbnails", isDirectory: true)
            let removed = [savesDir, backupsDir, screenshotsDir, thumbnailsDir].reduce(0) { count, dir in
                count + Self.removeMatchingItems(in: dir, skipsHidden: true) { !validIds.contains($0.lastPathComponent) }
            }
            await MainActor.run {
                refreshStorageSummary()
                backupAlertMessage = removed == 0
                    ? "No orphan save or backup folders found — your storage is clean!"
                    : "Removed \(removed) orphan folder(s)."
            }
        }
    }

    private func restoreBackupZip(from url: URL) {
        backupAlertMessage = "Restoring backup… Please wait."
        Task.detached(priority: .userInitiated) {
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            let fm = FileManager.default
            guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else {
                await MainActor.run {
                    backupAlertMessage = "Restore failed: documents directory unavailable."
                }
                return
            }
            let tempDir = fm.temporaryDirectory.appendingPathComponent("PocketRealmRestore-\(UUID().uuidString.prefix(6))", isDirectory: true)
            defer {
                if fm.fileExists(atPath: tempDir.path) {
                    do {
                        try fm.removeItem(at: tempDir)
                    } catch {
                        EngineLogger.shared.log("[Backup] Temp cleanup failed: \(error.localizedDescription)")
                    }
                }
            }
            do {
                try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
                try fm.unzipItem(at: url, to: tempDir)
                let restoredRoot = fm.fileExists(atPath: tempDir.appendingPathComponent("PocketRealm").path)
                    ? tempDir.appendingPathComponent("PocketRealm")
                    : tempDir
                let destRoot = docs.appendingPathComponent("PocketRealm", isDirectory: true)
                try fm.createDirectory(at: destRoot, withIntermediateDirectories: true)
                if let items = try? fm.contentsOfDirectory(at: restoredRoot, includingPropertiesForKeys: nil, options: .skipsHiddenFiles) {
                    for item in items where item.lastPathComponent != "__MACOSX" && !item.lastPathComponent.hasPrefix("._") {
                        let target = destRoot.appendingPathComponent(item.lastPathComponent)
                        try GameImporter.safeReplaceCopy(from: item, to: target)
                    }
                }
                EngineLogger.shared.log("[Backup] Restored full backup archive")
                await MainActor.run {
                    store.scanGamesFolder()
                    refreshStorageSummary()
                    backupAlertMessage = "Backup restored! Restart or scan to see all restored saves and games."
                }
            } catch {
                EngineLogger.shared.log("[Backup] Restore failed: \(error.localizedDescription)")
                await MainActor.run {
                    backupAlertMessage = "Restore failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private func settingsGroup<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(AppColors.secondaryText(colorScheme))
                .padding(.leading, 6)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 12) {
                content()
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
        }
    }

    private func adventurerStatBar(label: String, value: String) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(red: 0.96, green: 0.72, blue: 0.22))
                .frame(width: 3, height: 18)
                .accessibilityHidden(true)
            HStack(spacing: 4) {
                Text("\(label):")
                    .lineLimit(1)
                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                Text(value)
                    .fontWeight(.semibold)
                    .foregroundStyle(AppColors.primaryText(colorScheme))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .font(.caption)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(AppColors.surface(colorScheme).opacity(0.55), in: RoundedRectangle(cornerRadius: 6))
        .accessibilityElement(children: .combine)
    }

    private func settingsIconBadge(_ systemName: String, color: Color) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 30, height: 30)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
            .accessibilityHidden(true)
    }

    private func appearanceIconPill(_ systemName: String, active: Bool, hint: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(active ? AppColors.primaryText(colorScheme) : AppColors.secondaryText(colorScheme))
                .frame(width: 26, height: 24)
                .background(active ? AppColors.card(colorScheme) : Color.clear, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(TactilePressStyle(scale: 0.92))
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityHint(hint)
    }

    private func settingsToggleRow(icon: String, color: Color, title: String, subtitle: String?, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            settingsIconBadge(icon, color: color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText(colorScheme))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .lineLimit(2)
                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                }
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(store.themeConfig.accent.startColor)
                .accessibilityLabel(title)
                .accessibilityHint(subtitle ?? "Toggles \(title)")
        }
    }

    private func infoSummaryRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(AppColors.secondaryText(colorScheme))
        }
        .font(.subheadline)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
        .accessibilityValue(value)
    }

    private func settingsRow(icon: String, iconColor: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            settingsIconBadge(icon, color: iconColor)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText(colorScheme))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(subtitle)
                    .font(.caption)
                    .lineLimit(2)
                    .foregroundStyle(AppColors.secondaryText(colorScheme))
            }
            .accessibilityElement(children: .combine)

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppColors.secondaryText(colorScheme).opacity(0.6))
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }
}
