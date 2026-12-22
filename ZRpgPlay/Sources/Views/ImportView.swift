import SwiftUI
import UniformTypeIdentifiers

enum ImportPickerMode {
    case game
    case saveRestore(GameEntry)
}

enum ImportAlertMode: Identifiable {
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
    @State private var showPicker = false
    @State private var pickerMode: ImportPickerMode = .game
    @State private var activeAlert: ImportAlertMode?
    @State private var zipURLInput = ""
    @StateObject private var wifiServer = WiFiUploadServer(
        uploadDir: FileManager.default.temporaryDirectory.appendingPathComponent("ZRpgWiFiUploads", isDirectory: true)
    )

    var body: some View {
        VStack(spacing: 0) {
            // Pinned header safely below Dynamic Island / notch
            HStack {
                Button {
                    pickerMode = .game
                    showPicker = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Color(red: 0.13, green: 0.13, blue: 0.16), in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 0.8))
                }
                Spacer()
                Text("Import")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    store.scanGamesFolder()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Color(red: 0.13, green: 0.13, blue: 0.16), in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.12), lineWidth: 0.8))
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 10)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {

                // Hero greeting icon
                VStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(store.themeConfig.accent.previewGradient.opacity(0.24))
                            .frame(width: 78, height: 78)
                        Image(systemName: "sparkles")
                            .font(.system(size: 34, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    Text("Your adventure begins here!")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white)
                }
                .padding(.vertical, 8)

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
                                .foregroundStyle(.white)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Files")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(.white)
                            Text("Import RPG Maker, Ren'Py, PS1 (.chd/.pbp/.m3u), GBA/SNES/NES, HTML5 .zip, or Flash .swf.")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.62))
                                .multilineTextAlignment(.leading)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(.white.opacity(0.35))
                    }
                    .padding(16)
                    .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.09), lineWidth: 0.8))
                }
                .buttonStyle(TactilePressStyle(scale: 0.96))

                // WiFi Transfer Card (Manic EMU style!)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Image(systemName: "wifi")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(wifiServer.isRunning ? Color.green : Color.white.opacity(0.8))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("WiFi Upload")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                            Text("Transfer .zip games from your PC browser on the same WiFi.")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.58))
                        }
                        Spacer()
                        Toggle("", isOn: Binding(
                            get: { wifiServer.isRunning },
                            set: { on in
                                if on { wifiServer.start() } else { wifiServer.stop() }
                            }
                        ))
                        .labelsHidden()
                        .tint(store.themeConfig.accent.startColor)
                    }

                    if wifiServer.isRunning && !wifiServer.serverURLString.isEmpty {
                        HStack {
                            Text(wifiServer.serverURLString)
                                .font(.caption.monospaced().weight(.bold))
                                .foregroundStyle(.green)
                            Spacer()
                            Button {
                                UIPasteboard.general.string = wifiServer.serverURLString
                            } label: {
                                Text("Copy URL")
                                    .font(.caption2.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Color.white.opacity(0.12), in: Capsule())
                                    .foregroundStyle(.white)
                            }
                        }
                        .padding(10)
                        .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 12))
                    }

                    if !wifiServer.lastStatus.isEmpty {
                        Text(wifiServer.lastStatus)
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
                .padding(16)
                .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 0.8))

                // 2-Column Utility Tiles (Manic EMU style)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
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
                    .buttonStyle(.plain)

                    Button {
                        activeAlert = .urlPrompt
                    } label: {
                        utilityTile(
                            icon: "link.badge.plus",
                            iconColor: Color(red: 0.96, green: 0.62, blue: 0.25),
                            title: "Import URL",
                            subtitle: "Download a direct .zip game link"
                        )
                    }
                    .buttonStyle(.plain)
                }

                // Per-Game Save Backups
                if !store.games.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Save Backups")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.top, 4)

                        ForEach(store.games) { game in
                            let files = store.saveFiles(for: game)
                            HStack(spacing: 12) {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(LinearGradient(colors: game.gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 40, height: 40)
                                    .overlay(Text(game.engine.rawValue).font(.system(size: 10, weight: .bold)).foregroundStyle(.white))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(game.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text("\(files.count) save file\(files.count == 1 ? "" : "s") • \(game.formattedPlaytime)")
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.55))
                                }

                                Spacer()

                                HStack(spacing: 6) {
                                    Button {
                                        pickerMode = .saveRestore(game)
                                        showPicker = true
                                    } label: {
                                        Text("Restore")
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(.white.opacity(0.9))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(Color.white.opacity(0.12), in: Capsule())
                                    }

                                    if !files.isEmpty, let zipURL = store.exportSavesArchive(for: game) {
                                        ShareLink(item: zipURL) {
                                            Label("Backup", systemImage: "square.and.arrow.up")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 6)
                                                .background(store.themeConfig.accent.gradient, in: Capsule())
                                        }
                                    }
                                }
                            }
                            .padding(12)
                            .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 0.7))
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
            isPresented: $showPicker,
            allowedContentTypes: pickerModeAllowedTypes,
            allowsMultipleSelection: false
        ) { result in
            guard case .success(let urls) = result, let url = urls.first else { return }
            switch pickerMode {
            case .game:
                store.importGameArchive(from: url)
            case .saveRestore(let targetGame):
                store.restoreSavesArchive(from: url, for: targetGame)
            }
        }
        .overlay {
            if store.isImporting {
                ZStack {
                    Color.black.opacity(0.6).ignoresSafeArea()
                    VStack(spacing: 12) {
                        ProgressView().tint(.white)
                        Text("Extracting game archive...")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white)
                    }
                    .padding(24)
                    .background(Color(red: 0.14, green: 0.14, blue: 0.18), in: RoundedRectangle(cornerRadius: 20))
                }
            }
        }
        .alert(alertTitle, isPresented: Binding(
            get: { activeAlert != nil },
            set: { if !$0 { activeAlert = nil } }
        ), presenting: activeAlert) { mode in
            switch mode {
            case .urlPrompt:
                TextField("https://example.com/game.zip", text: $zipURLInput)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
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
                Text("Paste a direct link to an RPG Maker MZ/MV or HTML5 .zip archive.")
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
        .onAppear {
            wifiServer.onZipUploaded = { tempURL in
                store.importGameArchive(from: tempURL)
            }
        }
        .onDisappear {
            wifiServer.stop()
        }
    }

    private var pickerModeAllowedTypes: [UTType] {
        switch pickerMode {
        case .game:
            let exts = ["swf"] + Array(GameImporter.retroExtensions)
            let customTypes = exts.compactMap { UTType(filenameExtension: $0) }
            return [.zip, .data] + customTypes
        case .saveRestore:
            return [.zip]
        }
    }

    private var alertTitle: String {
        switch activeAlert {
        case .error: return "Import Failed"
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

            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)

            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.58))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
        .padding(14)
        .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 0.8))
    }
}
