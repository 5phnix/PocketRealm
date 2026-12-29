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
    @State private var showAssignSkinSheet = false
    @State private var showBIOSManager = false
    @State private var showRestoreBackupPicker = false
    @State private var showRASheet = false
    @State private var showWebDAVSheet = false
    @State private var showRemotePlaySheet = false
    @State private var showNetplaySheet = false
    @State private var showJITGuideSheet = false
    @ObservedObject private var cloudSync = CloudSyncManager.shared
    @ObservedObject private var raManager = RetroAchievementsManager.shared
    @ObservedObject private var webdavSync = WebDAVSyncManager.shared
    @ObservedObject private var netplay = NetplayManager.shared
    @State private var jitActive = JITHelper.isJITEnabled
    @State private var backupAllURL: URL?
    @State private var backupAlertMessage: String?

    private var joinedFormatted: String {
        let df = DateFormatter()
        df.dateFormat = "dd MMM yyyy"
        return df.string(from: store.themeConfig.joinedDate)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Pinned Settings header safely below Dynamic Island / notch
            Text("Settings")
                .font(.system(size: 30, weight: .bold))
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
                    }

                    // Adventurer Milestones & Badges strip
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(store.adventurerBadges) { badge in
                                HStack(spacing: 5) {
                                    Image(systemName: badge.icon)
                                        .font(.system(size: 10, weight: .bold))
                                    Text(badge.title)
                                        .font(.system(size: 10, weight: .semibold))
                                }
                                .foregroundStyle(badge.unlocked ? badge.color : AppColors.secondaryText(colorScheme).opacity(0.55))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    badge.unlocked ? badge.color.opacity(0.16) : Color.white.opacity(0.05),
                                    in: Capsule()
                                )
                                .overlay(
                                    Capsule().strokeBorder(
                                        badge.unlocked ? badge.color.opacity(0.45) : Color.white.opacity(0.08),
                                        lineWidth: 0.7
                                    )
                                )
                            }
                        }
                    }
                    .padding(.top, 4)
                }
                .padding(16)
                .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                .onTapGesture {
                    draftNickname = store.themeConfig.nickname
                    editingNickname = true
                }

                // General Section (Manic EMU style: small colored logo icon on every row!)
                settingsGroup(title: "General") {
                    HStack(spacing: 12) {
                        settingsIconBadge("circle.lefthalf.filled", color: Color(red: 0.55, green: 0.52, blue: 0.98))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Appearance")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                            Text(store.themeConfig.appearance.rawValue)
                                .font(.caption)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                        }
                        Spacer()
                        HStack(spacing: 4) {
                            appearanceIconPill("moon.fill", active: store.themeConfig.appearance == .dark) {
                                store.themeConfig.appearance = .dark
                            }
                            appearanceIconPill("sun.max.fill", active: store.themeConfig.appearance == .light) {
                                store.themeConfig.appearance = .light
                            }
                            appearanceIconPill("circle.lefthalf.filled", active: store.themeConfig.appearance == .system) {
                                store.themeConfig.appearance = .system
                            }
                        }
                        .padding(3)
                        .background(Color.white.opacity(0.08), in: Capsule())
                    }
                    .padding(.vertical, 2)

                    Divider().background(Color.white.opacity(0.08))

                    Button(action: openTheme) {
                        settingsRow(icon: "paintpalette", iconColor: .orange, title: "Theme", subtitle: "\(store.themeConfig.accent.rawValue) • \(store.themeConfig.gamesPerRow) per row")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        showAssignSkinSheet = true
                    } label: {
                        settingsRow(icon: "tshirt", iconColor: .pink, title: "Assign Skin", subtitle: "Per-engine controller skins & previews")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button(action: openControllers) {
                        settingsRow(icon: "gamecontroller", iconColor: .cyan, title: "Controllers", subtitle: "\(store.controlConfig.style.shortTitle) • \(store.controlConfig.directionalStyle.shortTitle)")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    settingsToggleRow(icon: "externaldrive.badge.checkmark", color: .green, title: "Auto-Backup Saves", subtitle: "Save .zip snapshot on exit", isOn: $store.controlConfig.autoBackupSaves)

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        showBIOSManager = true
                    } label: {
                        settingsRow(icon: "memorychip", iconColor: .purple, title: "BIOS & RTP Manager", subtitle: "PS1, NDS, Dreamcast, GBA & RPG Maker RTP")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        cloudSync.syncNow()
                    } label: {
                        settingsRow(icon: "icloud.and.arrow.up", iconColor: .blue, title: "iCloud / Mirror Save Sync", subtitle: cloudSync.lastSyncStatus)
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        showRASheet = true
                    } label: {
                        settingsRow(icon: "trophy.fill", iconColor: .yellow, title: "RetroAchievements", subtitle: raManager.statusText)
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        showWebDAVSheet = true
                    } label: {
                        settingsRow(icon: "server.rack", iconColor: .teal, title: "WebDAV Save Sync", subtitle: webdavSync.statusText)
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        showRemotePlaySheet = true
                    } label: {
                        settingsRow(icon: "play.tv.fill", iconColor: .blue, title: "PS4 / PC Remote Play", subtitle: "Stream PS4 or PC at 60 FPS (Chiaki / Moonlight)")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        showNetplaySheet = true
                    } label: {
                        settingsRow(icon: "person.2.wave.2.fill", iconColor: .mint, title: "Wi-Fi Netplay (2P Co-op)", subtitle: netplay.statusText)
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    settingsToggleRow(icon: "waveform", color: .purple, title: "Haptic Feedback", subtitle: nil, isOn: $store.controlConfig.hapticsEnabled)

                    Divider().background(Color.white.opacity(0.08))

                    settingsToggleRow(icon: "sparkles", color: .yellow, title: "Auto-Fade Controls", subtitle: nil, isOn: $store.controlConfig.autoFadeControls)

                    Divider().background(Color.white.opacity(0.08))

                    settingsToggleRow(icon: "keyboard", color: .blue, title: "Extra Keys (Menu / Shift / F5)", subtitle: nil, isOn: $store.controlConfig.showExtraKeys)

                    Divider().background(Color.white.opacity(0.08))

                    settingsToggleRow(icon: "dot.radiowaves.left.and.right", color: .indigo, title: "Hide Pad on Bluetooth", subtitle: nil, isOn: $store.controlConfig.hideOnController)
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
                        settingsRow(icon: "person.crop.circle.fill", iconColor: .indigo, title: "About Me & App", subtitle: "Created by 5phnix • v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "3.0.0")")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        showLicensesSheet = true
                    } label: {
                        settingsRow(icon: "doc.text.fill", iconColor: .teal, title: "Open Source Licenses", subtitle: "24 bundled libraries & notices")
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
                        UpdateChecker.shared.checkIfNeeded(force: true)
                    } label: {
                        settingsRow(icon: "arrow.triangle.2.circlepath", iconColor: .cyan, title: "Check for Updates", subtitle: "Checks GitHub Releases for newer IPAs")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        jitActive = JITHelper.isJITEnabled
                        if JITHelper.isStikJITInstalled && !jitActive {
                            JITHelper.launchStikJIT()
                        } else {
                            showJITGuideSheet = true
                        }
                    } label: {
                        settingsRow(
                            icon: jitActive ? "bolt.circle.fill" : "bolt.badge.clock.fill",
                            iconColor: jitActive ? .green : .yellow,
                            title: jitActive ? "JIT Active" : "Enable JIT (1-Tap StikJIT)",
                            subtitle: jitActive ? "Hardware JIT attached for this session" : (JITHelper.isStikJITInstalled ? "Tap to attach JIT via StikJIT" : "Zero-JIT active · Tap for StikJIT setup")
                        )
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
                        engineLogText = EngineLogger.shared.readLog()
                        copiedEngineLog = false
                        showEngineLogSheet = true
                    } label: {
                        settingsRow(icon: "doc.text.magnifyingglass", iconColor: .orange, title: "Engine Debug Log", subtitle: "View & copy mkxp-z / Dolphin / Metal logs")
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

                    Button {
                        showRestoreBackupPicker = true
                    } label: {
                        settingsRow(icon: "arrow.counterclockwise.circle.fill", iconColor: .green, title: "Restore Full Backup (.zip)", subtitle: "Restore saves & library from a backup")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    Button {
                        cleanOrphanSaves()
                    } label: {
                        settingsRow(icon: "trash.circle.fill", iconColor: .orange, title: "Clean Orphan Save Folders", subtitle: "Remove leftover saves from deleted games")
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.97))

                    Divider().background(Color.white.opacity(0.08))

                    HStack {
                        Text("Engines")
                        Spacer()
                        Text("9 Zero-JIT Native + Web").foregroundStyle(AppColors.secondaryText(colorScheme))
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
            .padding(.top, 6)
            .padding(.bottom, 110)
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
                ScrollView {
                    Text(engineLogText)
                        .font(.system(.caption, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .textSelection(.enabled)
                }
                .navigationTitle("Engine Debug Log")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Clear") {
                            EngineLogger.shared.clear()
                            engineLogText = "(Cleared)"
                        }
                        .foregroundStyle(.red)
                    }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        ShareLink(item: EngineLogger.shared.logURL) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        Button(copiedEngineLog ? "Copied!" : "Copy") {
                            UIPasteboard.general.string = engineLogText
                            copiedEngineLog = true
                        }
                        .fontWeight(.semibold)
                        Button("Done") { showEngineLogSheet = false }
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
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                        SecureField("Web API Key", text: $raManager.apiKey)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                        Button("Verify & Connect") {
                            Task { await raManager.verifyCredentials() }
                        }
                    }
                    Section("Status") {
                        Text(raManager.statusText)
                            .foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("RetroAchievements")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { showRASheet = false }
                    }
                }
            }
        }
        .sheet(isPresented: $showWebDAVSheet) {
            NavigationStack {
                Form {
                    Section("WebDAV Server") {
                        TextField("https://dav.example.com/PocketRealm", text: $webdavSync.serverURL)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                        TextField("Username", text: $webdavSync.username)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                        SecureField("Password", text: $webdavSync.password)
                        Button(webdavSync.isSyncing ? "Uploading…" : "Upload Saves Backup") {
                            Task { await webdavSync.uploadBackupZip() }
                        }
                        .disabled(webdavSync.isSyncing)
                        Button(webdavSync.isSyncing ? "Downloading…" : "Download & Restore Saves") {
                            Task { await webdavSync.downloadAndRestoreZip() }
                        }
                        .disabled(webdavSync.isSyncing)
                    }
                    Section("Status") {
                        Text(webdavSync.statusText)
                            .foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("WebDAV Save Sync")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { showWebDAVSheet = false }
                    }
                }
            }
        }
        .fileImporter(
            isPresented: $showRestoreBackupPicker,
            allowedContentTypes: [.zip],
            allowsMultipleSelection: false
        ) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            restoreBackupZip(from: url)
        }
        .sheet(isPresented: $showJITGuideSheet) {
            JITSetupGuideSheet(jitActive: $jitActive)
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
                    }
                    Section("Join as Player 2") {
                        TextField("Host IP (e.g. 192.168.1.100)", text: $netplay.hostIP)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                        Button(netplay.isConnected ? "Disconnect" : "Connect to Host") {
                            if netplay.isConnected { netplay.stop() } else { netplay.connectToHost() }
                        }
                    }
                    Section("Status") {
                        Text(netplay.statusText)
                            .foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("Wi-Fi Netplay")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { showNetplaySheet = false }
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            jitActive = JITHelper.isJITEnabled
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

    private func cleanOrphanSaves() {
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        let savesDir = docs.appendingPathComponent("PocketRealm/Saves", isDirectory: true)
        let validIds = Set(store.games.map { $0.id.uuidString })
        var removed = 0
        if let items = try? fm.contentsOfDirectory(at: savesDir, includingPropertiesForKeys: nil) {
            for item in items where !validIds.contains(item.lastPathComponent) {
                try? fm.removeItem(at: item)
                removed += 1
            }
        }
        backupAlertMessage = removed == 0
            ? "No orphan save folders found — your storage is clean!"
            : "Removed \(removed) orphan save folder(s)."
    }

    private func restoreBackupZip(from url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        let tempDir = fm.temporaryDirectory.appendingPathComponent("PocketRealmRestore-\(UUID().uuidString.prefix(6))", isDirectory: true)
        do {
            try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
            try fm.unzipItem(at: url, to: tempDir)
            let restoredRoot = fm.fileExists(atPath: tempDir.appendingPathComponent("PocketRealm").path)
                ? tempDir.appendingPathComponent("PocketRealm")
                : tempDir
            let destRoot = docs.appendingPathComponent("PocketRealm", isDirectory: true)
            try fm.createDirectory(at: destRoot, withIntermediateDirectories: true)
            if let items = try? fm.contentsOfDirectory(at: restoredRoot, includingPropertiesForKeys: nil) {
                for item in items {
                    let target = destRoot.appendingPathComponent(item.lastPathComponent)
                    if fm.fileExists(atPath: target.path) {
                        try? fm.removeItem(at: target)
                    }
                    try fm.copyItem(at: item, to: target)
                }
            }
            try? fm.removeItem(at: tempDir)
            store.scanGamesFolder()
            backupAlertMessage = "Backup restored! Restart or scan to see all restored saves and games."
        } catch {
            try? fm.removeItem(at: tempDir)
            backupAlertMessage = "Restore failed: \(error.localizedDescription)"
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

    private func adventurerStatBar(label: String, value: String) -> some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(red: 0.96, green: 0.72, blue: 0.22))
                .frame(width: 3, height: 18)
            HStack(spacing: 4) {
                Text("\(label):")
                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                Text(value)
                    .fontWeight(.semibold)
                    .foregroundStyle(AppColors.primaryText(colorScheme))
            }
            .font(.caption)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
    }

    private func settingsIconBadge(_ systemName: String, color: Color) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 30, height: 30)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
    }

    private func appearanceIconPill(_ systemName: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(active ? .white : .white.opacity(0.55))
                .frame(width: 26, height: 24)
                .background(active ? Color.white.opacity(0.22) : Color.clear, in: Circle())
        }
        .buttonStyle(.plain)
    }

    private func settingsToggleRow(icon: String, color: Color, title: String, subtitle: String?, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            settingsIconBadge(icon, color: color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.primaryText(colorScheme))
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                }
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(store.themeConfig.accent.startColor)
        }
    }

    private func settingsRow(icon: String, iconColor: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            settingsIconBadge(icon, color: iconColor)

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

private struct JITSetupGuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var jitActive: Bool

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: jitActive ? "bolt.circle.fill" : "checkmark.shield.fill")
                            .font(.title2)
                            .foregroundStyle(jitActive ? .green : .cyan)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(jitActive ? "JIT is Active" : "Zero-JIT Mode Active")
                                .font(.headline)
                            Text(jitActive
                                 ? "Hardware JIT is attached for this app session."
                                 : "All 9 built-in engines (PS1, NDS, GBA, SNES, NES, Genesis, RPG Maker, Ren'Py) already run smoothly without JIT.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("1-Tap On-Device JIT (Optional)") {
                    stepRow(num: "1", title: "Install StikJIT", detail: "Sideload StikJIT via AltStore or SideStore once.")
                    stepRow(num: "2", title: "Import Pairing File", detail: "Add your device pairing file in StikJIT and enable its local VPN.")
                    stepRow(num: "3", title: "Tap Enable JIT", detail: "Return to PocketRealm → Settings → Enable JIT for 1-tap activation.")
                }

                Section {
                    if JITHelper.isStikJITInstalled {
                        Button {
                            dismiss()
                            JITHelper.launchStikJIT()
                        } label: {
                            Label("Enable JIT with StikJIT Now", systemImage: "bolt.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                        }
                    } else {
                        Link(destination: JITHelper.stikJITReleaseURL) {
                            Label("Download StikJIT (GitHub Releases)", systemImage: "arrow.down.circle.fill")
                                .font(.headline)
                        }
                    }
                }
            }
            .navigationTitle("JIT & StikJIT Setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func stepRow(num: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(num)
                .font(.caption.weight(.bold))
                .frame(width: 24, height: 24)
                .background(Color.accentColor.opacity(0.18), in: Circle())
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
