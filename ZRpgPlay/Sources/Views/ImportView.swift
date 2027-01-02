import SwiftUI
import UniformTypeIdentifiers

enum ImportPickerMode: Sendable {
    case game
    case saveRestore(GameEntry)

    var isGame: Bool {
        if case .game = self { return true }
        return false
    }
}

enum ImportAlertMode: Identifiable, Sendable {
    case error(String)
    case scan(String)
    case urlPrompt

    var id: String {
        switch self {
        case .error: return "error"
        case .scan: return "scan"
        case .urlPrompt: return "urlPrompt"
        }
    }
}

struct ImportView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var showPicker = false
    @State private var showM3UPicker = false
    @State private var pickerMode: ImportPickerMode = .game
    @State private var activeAlert: ImportAlertMode?
    @State private var zipURLInput = ""
    @State private var copiedWiFiURL = false
    @State private var exportedSaveZips: [UUID: URL] = [:]
    @StateObject private var wifiServer = WiFiUploadServer(
        uploadDir: FileManager.default.temporaryDirectory.appendingPathComponent("ZRpgWiFiUploads", isDirectory: true)
    )
    private static let supportedFormats = ["ZIP", "RPG Maker", "Ren'Py", "HTML5", "SWF", "NDS", "GBA", "SNES", "NES", "PS1", "M3U"]
    private static let utilityColumns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        VStack(spacing: 0) {
            // Pinned header safely below Dynamic Island / notch
            HStack {
                Text("Import")
                    .font(.system(size: 30, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .accessibilityAddTraits(.isHeader)
                    .foregroundStyle(AppColors.primaryText(colorScheme))
                Spacer()
                Button {
                    pickerMode = .game
                    showPicker = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(store.themeConfig.accent.startColor)
                        .frame(width: 32, height: 32)
                        .background(Color(.secondarySystemFill), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(TactilePressStyle(scale: 0.92))
                .accessibilityLabel("Import File")
                .accessibilityHint("Opens Files picker to import games or archives")
                Button {
                    store.scanGamesFolder()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(store.themeConfig.accent.startColor)
                        .frame(width: 32, height: 32)
                        .background(Color(.secondarySystemFill), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(TactilePressStyle(scale: 0.92))
                .accessibilityLabel("Scan Games Folder")
                .accessibilityHint("Scans PocketRealm Games folder for new entries")
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 10)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {

                // Hero greeting icon
                VStack(spacing: 8) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(store.themeConfig.accent.startColor.opacity(0.14))
                            .frame(width: 68, height: 68)
                        Image(systemName: "tray.and.arrow.down.fill")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(store.themeConfig.accent.startColor)
                    }
                    .accessibilityHidden(true)
                    Text("Import Games & ROMs")
                        .font(.headline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .accessibilityAddTraits(.isHeader)
                        .foregroundStyle(AppColors.primaryText(colorScheme))
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Self.supportedFormats, id: \.self) { fmt in
                                Text(fmt)
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(AppColors.surface(colorScheme), in: Capsule())
                            }
                        }
                    }
                }
                .padding(.vertical, 6)

                // Big Files Import Card (Manic EMU style)
                Button {
                    pickerMode = .game
                    showPicker = true
                } label: {
                    HStack(spacing: 16) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color(red: 0.16, green: 0.45, blue: 0.96))
                                .frame(width: 52, height: 52)
                            Image(systemName: "folder.fill")
                                .font(.system(size: 24))
                                .accessibilityHidden(true)
                                .foregroundStyle(.white)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Files")
                                .font(.headline.weight(.bold))
                                .lineLimit(1)
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                            Text("Import RPG Maker (XP/VX/VXA/MV/MZ), HTML5 .zip, Flash .swf, or Retro ROMs.")
                                .font(.caption)
                                .lineLimit(2)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                                .multilineTextAlignment(.leading)
                        }
                        .accessibilityElement(children: .combine)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(AppColors.secondaryText(colorScheme).opacity(0.6))
                            .accessibilityHidden(true)
                    }
                    .padding(16)
                    .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0.2 : 0.05), radius: 6, y: 2)
                    .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(TactilePressStyle(scale: 0.96))
                .accessibilityHint("Opens Files picker to import games or ROMs")

                // WiFi Transfer Card (Manic EMU style!)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Image(systemName: "wifi")
                            .font(.system(size: 20, weight: .semibold))
                            .accessibilityHidden(true)
                            .foregroundStyle(wifiServer.isRunning ? Color.green : AppColors.primaryText(colorScheme).opacity(0.8))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("WiFi Upload")
                                .font(.subheadline.weight(.bold))
                                .lineLimit(1)
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                            Text("Transfer .zip, .swf, or ROMs from your PC browser on the same WiFi.")
                                .font(.caption2)
                                .lineLimit(2)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                        }
                        .accessibilityElement(children: .combine)
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { wifiServer.isRunning },
                            set: { on in
                                if on { wifiServer.start() } else { wifiServer.stop() }
                            }
                        ))
                        .labelsHidden()
                        .tint(store.themeConfig.accent.startColor)
                        .accessibilityLabel("Enable WiFi Upload")
                        .accessibilityHint("Starts or stops the local HTTP browser upload server")
                    }

                    if wifiServer.isRunning && !wifiServer.serverURLString.isEmpty {
                        HStack {
                            Text(wifiServer.serverURLString)
                                .font(.caption.monospaced().weight(.bold))
                                .lineLimit(1)
                                .foregroundStyle(.green)
                                .textSelection(.enabled)
                                .accessibilityLabel("WiFi upload URL: \(wifiServer.serverURLString)")
                            Spacer()
                            Button {
                                UIPasteboard.general.string = wifiServer.serverURLString
                                copiedWiFiURL = true
                            } label: {
                                Text(copiedWiFiURL ? "Copied ✓" : "Copy URL")
                                    .font(.caption2.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Color.white.opacity(0.12), in: Capsule())
                                    .contentShape(Capsule())
                                    .foregroundStyle(copiedWiFiURL ? .green : .white)
                            }
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityLabel("Copy WiFi upload URL")
                            .accessibilityValue(copiedWiFiURL ? "Copied" : "")
                            .accessibilityHint("Copies the local WiFi upload address to clipboard")
                            .task(id: copiedWiFiURL) {
                                guard copiedWiFiURL else { return }
                                try? await Task.sleep(nanoseconds: 2_000_000_000)
                                copiedWiFiURL = false
                            }
                        }
                        .padding(10)
                        .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
                    }

                    if !wifiServer.lastStatus.isEmpty {
                        Text(wifiServer.lastStatus)
                            .font(.caption2)
                            .lineLimit(2)
                            .accessibilityAddTraits(.updatesFrequently)
                            .foregroundStyle(AppColors.secondaryText(colorScheme))
                    }
                }
                .padding(16)
                .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))

                // 2-Column Utility Tiles (Manic EMU style)
                LazyVGrid(columns: Self.utilityColumns, spacing: 12) {
                    Button {
                        store.scanGamesFolder()
                    } label: {
                        utilityTile(
                            icon: "arrow.triangle.2.circlepath",
                            iconColor: Color(red: 0.18, green: 0.82, blue: 0.56),
                            title: "Scan Folder",
                            subtitle: "Detect unzipped games in PocketRealm → Games"
                        )
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.96))
                    .accessibilityLabel("Scan Games Folder")
                    .accessibilityHint("Scans the PocketRealm Games folder for unzipped games")

                    Button {
                        if zipURLInput.isEmpty,
                           let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                           clip.lowercased().hasPrefix("http://") || clip.lowercased().hasPrefix("https://") {
                            zipURLInput = clip
                        }
                        activeAlert = .urlPrompt
                    } label: {
                        utilityTile(
                            icon: "link.badge.plus",
                            iconColor: Color(red: 0.96, green: 0.62, blue: 0.25),
                            title: "Import URL",
                            subtitle: "Download a direct .zip game link"
                        )
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.96))
                    .accessibilityLabel("Import from URL")
                    .accessibilityHint("Downloads and imports a game from a direct link")
                }

                Button {
                    showM3UPicker = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "opticaldisc")
                            .font(.title3)
                            .foregroundStyle(.purple)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Multi-Disc .m3u Builder")
                                .font(.subheadline.weight(.bold))
                                .lineLimit(1)
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                            Text("Select Disc 1, Disc 2… (.chd/.cue/.iso) to merge into one entry")
                                .font(.caption2)
                                .lineLimit(2)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                        }
                        .accessibilityElement(children: .combine)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(AppColors.secondaryText(colorScheme).opacity(0.6))
                            .accessibilityHidden(true)
                    }
                    .padding(14)
                    .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                    .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(TactilePressStyle(scale: 0.97))
                .accessibilityHint("Combines multiple disc images into a single M3U playlist")

                // Per-Game Save Backups
                if !store.games.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Save Backups")
                            .font(.subheadline.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .accessibilityAddTraits(.isHeader)
                            .foregroundStyle(AppColors.primaryText(colorScheme).opacity(0.85))
                            .padding(.top, 4)

                        ForEach(store.games) { game in
                            let files = store.saveFiles(for: game)
                            HStack(spacing: 12) {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(LinearGradient(colors: game.gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 40, height: 40)
                                    .overlay(Text(game.engine.rawValue).font(.system(size: 10, weight: .bold)).foregroundStyle(.white))
                                    .accessibilityHidden(true)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(game.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(AppColors.primaryText(colorScheme))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                    Text("\(files.count) save file\(files.count == 1 ? "" : "s") • \(game.formattedPlaytime)")
                                        .font(.caption2)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                                }
                                .accessibilityElement(children: .combine)

                                Spacer()

                                HStack(spacing: 6) {
                                    Button {
                                        pickerMode = .saveRestore(game)
                                        showPicker = true
                                    } label: {
                                        Text("Restore")
                                            .font(.caption2.weight(.semibold))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                            .foregroundStyle(AppColors.primaryText(colorScheme).opacity(0.9))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(AppColors.surface(colorScheme), in: Capsule())
                                            .contentShape(Capsule())
                                    }
                                    .buttonStyle(TactilePressStyle(scale: 0.94))
                                    .accessibilityLabel("Restore saves for \(game.title)")
                                    .accessibilityHint("Imports a save backup zip for \(game.title)")

                                    if !files.isEmpty, let zipURL = exportedSaveZips[game.id] {
                                        ShareLink(item: zipURL) {
                                            Label("Backup", systemImage: "square.and.arrow.up")
                                                .font(.caption2.weight(.semibold))
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.85)
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 6)
                                                .background(store.themeConfig.accent.gradient, in: Capsule())
                                                .contentShape(Capsule())
                                        }
                                        .accessibilityLabel("Backup saves for \(game.title)")
                                        .accessibilityHint("Exports all save files as a zip archive")
                                    }
                                }
                            }
                            .padding(12)
                            .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.7))
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 110)
        }
        }
        .fileImporter(
            isPresented: $showM3UPicker,
            allowedContentTypes: [.item],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls) where !urls.isEmpty:
                store.importMultiDiscM3U(from: urls)
            case .failure(let err):
                store.importError = err.localizedDescription
            default:
                break
            }
        }
        .fileImporter(
            isPresented: $showPicker,
            allowedContentTypes: pickerModeAllowedTypes,
            allowsMultipleSelection: pickerMode.isGame
        ) { result in
            switch result {
            case .success(let urls) where !urls.isEmpty:
                switch pickerMode {
                case .game:
                    store.importGameArchives(from: urls)
                case .saveRestore(let targetGame):
                    if let url = urls.first {
                        store.restoreSavesArchive(from: url, for: targetGame)
                    }
                }
            case .failure(let err):
                store.importError = err.localizedDescription
            default:
                break
            }
        }
        .overlay {
            if store.isImporting {
                ZStack {
                    Color.black.opacity(0.6).ignoresSafeArea()
                    VStack(spacing: 12) {
                        ProgressView()
                            .tint(.white)
                            .accessibilityHidden(true)
                        Text("Importing game archive...")
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1)
                            .foregroundStyle(.white)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                    .padding(24)
                    .background(Color(red: 0.14, green: 0.14, blue: 0.18), in: RoundedRectangle(cornerRadius: 20))
                }
                .accessibilityAddTraits(.isModal)
            }
        }
        .alert(alertTitle, isPresented: Binding(
            get: { activeAlert != nil },
            set: { if !$0 { activeAlert = nil } }
        ), presenting: activeAlert) { mode in
            switch mode {
            case .urlPrompt:
                TextField("https://example.com/game.zip", text: $zipURLInput)
                    .accessibilityLabel("Game archive URL")
                    .accessibilityHint("Paste a direct HTTP or HTTPS link to a game archive")
                    .textContentType(.URL)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.go)
                Button("Download") {
                    store.downloadAndImportZip(from: zipURLInput)
                    zipURLInput = ""
                }
                Button("Cancel", role: .cancel) { zipURLInput = "" }
            case .error, .scan:
                Button("OK", role: .cancel) {}
            }
        } message: { mode in
            switch mode {
            case .error(let msg), .scan(let msg):
                Text(msg)
            case .urlPrompt:
                Text("Paste a direct link to a .zip archive, Flash .swf, or Retro ROM.")
            }
        }
        .onChange(of: store.importError) { err in
            if let err {
                activeAlert = .error(err)
                store.importError = nil
            }
        }
        .onChange(of: store.scanMessage) { msg in
            if let msg {
                activeAlert = .scan(msg)
                store.scanMessage = nil
            }
        }
        .task(id: store.games.count) {
            exportedSaveZips = await store.buildExportedSaveZips()
        }
        .onAppear {
            wifiServer.onZipUploaded = { tempURL in
                store.importGameArchive(from: tempURL)
            }
        }
        .onDisappear {
            wifiServer.onZipUploaded = nil
            wifiServer.stop()
        }
    }

    private var pickerModeAllowedTypes: [UTType] {
        switch pickerMode {
        case .game:
            return [.item]
        case .saveRestore:
            return [.zip]
        }
    }

    private var alertTitle: String {
        switch activeAlert {
        case .error(let msg):
            return msg.contains("installed it to RTP/") ? "RTP Installed ✓" : "Import Failed"
        case .scan: return "Library Scan"
        case .urlPrompt: return "Import from URL"
        case .none: return ""
        }
    }

    private func utilityTile(icon: String, iconColor: Color, title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(iconColor)
                .accessibilityHidden(true)

            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(AppColors.primaryText(colorScheme))
                .lineLimit(1)

            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(AppColors.secondaryText(colorScheme))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
        .padding(14)
        .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
