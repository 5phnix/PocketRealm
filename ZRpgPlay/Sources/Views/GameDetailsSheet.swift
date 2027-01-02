import SwiftUI
import UIKit
import PhotosUI
import UniformTypeIdentifiers

struct GameDetailsSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    let game: GameEntry

    @State private var showGallery = false
    @State private var showRenameAlert = false
    @State private var showBoxartSearchAlert = false
    @State private var draftBoxartQuery = ""
    @State private var boxartStatusMessage: String?
    @State private var showSaveImporter = false
    @State private var pendingDeleteSaveFile: URL?
    @State private var pendingRestoreBackup: URL?
    @State private var saveActionMessage: String?
    @State private var saveRefreshTick = 0
    @State private var exportedSavesZipURL: URL?
    @State private var draftTitle = ""
    @State private var selectedPhotoItem: PhotosPickerItem?

    private static let saveDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "dd MMM HH:mm"
        return df
    }()
    @State private var smoothScaling = true
    @State private var frameSkip = false
    @State private var fixedFramerate = 60
    @State private var mkxpStatusMessage: String?
    @State private var folderSizeText = "…"
    @State private var verifyMessage: String?
    @State private var redetectMessage: String?
    @State private var gameNotes: String = ""

    private static let allowedSaveExtensions: Set<String> = [
        "srm", "sav", "mcr", "eep", "sra", "fla", "dsv", "rvdata2", "rvdata", "rxdata", "lsd", "rpgsave", "save"
    ]

    private var liveGame: GameEntry {
        store.games.first(where: { $0.id == game.id }) ?? game
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Header Card
                    HStack(spacing: 14) {
                        ZStack {
                            if let cover = store.coverImage(for: liveGame) {
                                Image(uiImage: cover)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 72, height: 72)
                                    .clipShape(RoundedRectangle(cornerRadius: 16))
                                    .accessibilityHidden(true)
                            } else {
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(
                                        LinearGradient(
                                            colors: liveGame.gradientColors.isEmpty ? [.indigo, .purple] : liveGame.gradientColors,
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 72, height: 72)
                                Image(systemName: liveGame.engine.isNativeEngine ? "cpu.fill" : "gamecontroller.fill")
                                    .font(.title2)
                                    .foregroundStyle(.white)
                            }
                        }
                        .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 5) {
                            Text(liveGame.title)
                                .font(.headline.weight(.bold))
                                .accessibilityAddTraits(.isHeader)
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                                .lineLimit(2)
                                .minimumScaleFactor(0.85)
                            HStack(spacing: 6) {
                                Text(liveGame.engine.displayName)
                                    .font(.caption2.weight(.bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(liveGame.engine.badgeColor.opacity(0.2), in: Capsule())
                                    .foregroundStyle(liveGame.engine.badgeColor)
                                Text("\(liveGame.formattedPlaytime) • \(liveGame.lastPlayedLabel)")
                                    .font(.caption2)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                            }
                        }
                        .accessibilityElement(children: .combine)
                        Spacer()
                        Button {
                            store.toggleFavorite(for: liveGame)
                        } label: {
                            Image(systemName: liveGame.isFavorite ? "star.fill" : "star")
                                .font(.title3)
                                .foregroundStyle(liveGame.isFavorite ? .yellow : AppColors.secondaryText(colorScheme))
                                .padding(8)
                                .contentShape(Circle())
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.85))
                        .accessibilityLabel(liveGame.isFavorite ? "Remove from Favorites" : "Add to Favorites")
                        .accessibilityHint("Toggles favorite status for \(liveGame.title)")
                    }
                    .padding(16)
                    .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(AppColors.border(colorScheme), lineWidth: 0.8))

                    // Primary Actions
                    HStack(spacing: 10) {
                        Button {
                            let target = liveGame
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                store.launch(target)
                            }
                        } label: {
                            Label("Play Now", systemImage: "play.fill")
                                .font(.subheadline.weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(store.themeConfig.accent.gradient, in: RoundedRectangle(cornerRadius: 14))
                                .contentShape(RoundedRectangle(cornerRadius: 14))
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(GlowPressStyle(tint: store.themeConfig.accent.startColor))
                        .accessibilityHint("Launches \(liveGame.title)")

                        Button {
                            showGallery = true
                        } label: {
                            let shotCount = ScreenshotStore.list(for: liveGame.id).count
                            Label(shotCount > 0 ? "Gallery (\(shotCount))" : "Gallery", systemImage: "photo.on.rectangle")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(AppColors.surface(colorScheme), in: RoundedRectangle(cornerRadius: 14))
                                .contentShape(RoundedRectangle(cornerRadius: 14))
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.95))
                        .accessibilityHint("Opens saved screenshots for \(liveGame.title)")
                    }

                    // Rename & Custom Cover Art Row
                    HStack(spacing: 10) {
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label("Change Cover", systemImage: "photo.badge.plus")
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                                .contentShape(RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                        }
                        .accessibilityHint("Picks a custom cover image from Photos")

                        Button {
                            draftTitle = liveGame.title
                            showRenameAlert = true
                        } label: {
                            Label("Rename", systemImage: "pencil")
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                                .contentShape(RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.95))
                        .accessibilityHint("Changes the display title for this game")

                        Button {
                            draftBoxartQuery = liveGame.title
                            showBoxartSearchAlert = true
                        } label: {
                            Label("Boxart", systemImage: "sparkles")
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(Color.cyan.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.cyan.opacity(0.45), lineWidth: 0.8))
                                .contentShape(RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(.cyan)
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.95))
                        .accessibilityHint("Searches online for boxart cover image")
                    }

                    if let boxartStatusMessage {
                        Text(boxartStatusMessage)
                            .font(.caption2.weight(.semibold))
                            .lineLimit(2)
                            .accessibilityAddTraits(.updatesFrequently)
                            .foregroundStyle(boxartStatusMessage.contains("✓") ? .green : AppColors.secondaryText(colorScheme))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    // Manual Engine Override & Verify Card
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Engine", systemImage: "cpu")
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                            Spacer()
                            Picker("Engine", selection: Binding(
                                get: { liveGame.engine },
                                set: { store.updateEngine($0, for: liveGame) }
                            )) {
                                ForEach(GameEngine.allCases) { eng in
                                    Text(eng.displayName).tag(eng)
                                }
                            }
                            .pickerStyle(.menu)
                            .accessibilityLabel("Game Engine")
                            .accessibilityHint("Overrides the detected engine for this game")
                        }
                        Divider()
                        HStack {
                            Label("Orientation", systemImage: "rotate.right")
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                            Spacer()
                            Picker("Orientation", selection: Binding(
                                get: { store.effectiveConfig(for: liveGame).orientationMode },
                                set: { newMode in
                                    updatePerGameConfig { $0.orientationMode = newMode }
                                }
                            )) {
                                ForEach(OrientationMode.allCases) { mode in
                                    Text(mode.shortTitle).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .accessibilityLabel("Orientation")
                            .accessibilityHint("Sets orientation lock for this game")
                            .frame(maxWidth: 210)
                        }
                        Divider()
                        HStack {
                            Label("Pad Skin", systemImage: "gamecontroller")
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                            Spacer()
                            Picker("Pad Skin", selection: Binding(
                                get: { store.effectiveConfig(for: liveGame).style },
                                set: { newStyle in
                                    updatePerGameConfig { $0.style = newStyle }
                                }
                            )) {
                                ForEach(ControlStyle.allCases) { style in
                                    Text(style.rawValue).tag(style)
                                }
                            }
                            .pickerStyle(.menu)
                            .accessibilityLabel("Virtual Pad Skin")
                            .accessibilityHint("Chooses a controller skin for this game")
                        }
                        Divider()
                        Toggle("Per-Game Custom Controls", isOn: Binding(
                            get: { liveGame.useCustomConfig },
                            set: { store.setUseCustomConfig($0, for: liveGame) }
                        ))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                        .accessibilityHint("Saves separate control settings for this game only")
                        Divider()
                        HStack {
                            Label("Screen Filter", systemImage: "tv")
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                            Spacer()
                            Picker("Screen Filter", selection: Binding(
                                get: { store.effectiveConfig(for: liveGame).screenFilter },
                                set: { newFilter in
                                    updatePerGameConfig { $0.screenFilter = newFilter }
                                }
                            )) {
                                ForEach(ScreenFilter.allCases) { f in
                                    Text(f.rawValue).tag(f)
                                }
                            }
                            .pickerStyle(.menu)
                            .accessibilityLabel("Screen Filter")
                            .accessibilityHint("Selects a retro display shader for this game")
                        }
                        Divider()
                        HStack {
                            Text("Folder Size: \(folderSizeText)")
                                .font(.caption2)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                                .accessibilityAddTraits(.updatesFrequently)
                            Spacer()
                            if liveGame.totalPlaytimeSeconds > 0 {
                                Button("Reset Time") {
                                    store.resetPlaytime(for: liveGame)
                                }
                                .font(.caption2.weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(.orange)
                                .contentShape(Rectangle())
                                .buttonStyle(TactilePressStyle(scale: 0.94))
                                .accessibilityHint("Resets recorded playtime for this game to zero")
                            }
                            Button("Verify Files") {
                                verifyMessage = verifyGameFiles()
                            }
                            .font(.caption2.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.cyan)
                            .contentShape(Rectangle())
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityHint("Checks that required game files exist on disk")
                        }
                        if let verifyMessage {
                            Text(verifyMessage)
                                .font(.caption2.weight(.semibold))
                                .lineLimit(2)
                                .accessibilityAddTraits(.updatesFrequently)
                                .foregroundStyle(verifyMessage.contains("✓") ? .green : .orange)
                        }
                    }
                    .padding(14)
                    .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppColors.border(colorScheme), lineWidth: 0.8))

                    // Per-Game Notes / Puzzle Memo
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label("Game Notes", systemImage: "note.text")
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .accessibilityAddTraits(.isHeader)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                            Spacer()
                            if !gameNotes.isEmpty {
                                Button("Clear") {
                                    gameNotes = ""
                                    UserDefaults.standard.removeObject(forKey: "zrpg.gameNotes.\(liveGame.id.uuidString)")
                                }
                                .font(.caption2.weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(.red.opacity(0.85))
                                .contentShape(Rectangle())
                                .buttonStyle(TactilePressStyle(scale: 0.94))
                                .accessibilityLabel("Clear game notes")
                                .accessibilityHint("Deletes all notes saved for this game")
                            }
                        }
                        TextEditor(text: $gameNotes)
                            .font(.caption)
                            .foregroundStyle(AppColors.primaryText(colorScheme))
                            .scrollContentBackground(.hidden)
                            .frame(height: 76)
                            .padding(8)
                            .background(Color.black.opacity(colorScheme == .dark ? 0.25 : 0.05), in: RoundedRectangle(cornerRadius: 10))
                            .onChange(of: gameNotes) { newValue in
                                UserDefaults.standard.set(newValue, forKey: "zrpg.gameNotes.\(liveGame.id.uuidString)")
                            }
                            .accessibilityLabel("Game notes")
                            .accessibilityHint("Write puzzle hints, passwords, or reminders for this game")
                    }
                    .padding(14)
                    .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppColors.border(colorScheme), lineWidth: 0.8))

                    // Detected Key Mapping & Collections Info Card
                    let profile = store.detectKeyProfile(for: liveGame)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Detected Controls", systemImage: "keyboard")
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .accessibilityAddTraits(.isHeader)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                            Spacer()
                            Button("Re-Detect") {
                                let detected = store.applyAutoDetectedMappings(for: liveGame)
                                redetectMessage = "Applied \(detected.profileName) ✓"
                            }
                            .font(.caption2.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.cyan)
                            .contentShape(Rectangle())
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityHint("Scans game scripts to auto-map recommended controls")
                        }
                        Text(profile.profileName)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .foregroundStyle(AppColors.primaryText(colorScheme))
                        Text(profile.reason)
                            .font(.caption)
                            .lineLimit(2)
                            .foregroundStyle(AppColors.secondaryText(colorScheme))
                        if let redetectMessage {
                            Text(redetectMessage)
                                .font(.caption2.weight(.semibold))
                                .lineLimit(2)
                                .accessibilityAddTraits(.updatesFrequently)
                                .foregroundStyle(.green)
                        }

                        if !liveGame.collections.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(liveGame.collections, id: \.self) { col in
                                        Text("📁 \(col)")
                                            .font(.caption2.weight(.semibold))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(AppColors.surface(colorScheme), in: Capsule())
                                            .foregroundStyle(AppColors.primaryText(colorScheme))
                                            .accessibilityLabel("Collection \(col)")
                                    }
                                }
                            }
                        }

                        if liveGame.engine == .psx {
                            Divider()
                            Label("PS1 Tip: Drop optional scph5501.bin in Files → On My iPhone → PocketRealm → BIOS. For multi-disc games like FFVII, use an .m3u playlist!", systemImage: "opticaldisc")
                                .font(.caption2)
                                .lineLimit(3)
                                .foregroundStyle(.cyan.opacity(0.9))
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(AppColors.border(colorScheme), lineWidth: 0.8))

                    // Per-game Game & Battery Saves Import & Export
                    if liveGame.engine.isNativeEngine {
                        let _ = saveRefreshTick
                        let saveDir = store.saveRootURL(for: liveGame)
                        let gameDir = store.gameRootURL(for: liveGame)
                        let dirFiles = ((try? FileManager.default.contentsOfDirectory(at: saveDir, includingPropertiesForKeys: nil)) ?? [])
                        let rootSaveFiles = ((try? FileManager.default.contentsOfDirectory(at: gameDir, includingPropertiesForKeys: nil)) ?? [])
                            .filter { $0.lastPathComponent.lowercased().hasPrefix("save") }
                        let saveFiles = (dirFiles + rootSaveFiles)
                            .filter { Self.allowedSaveExtensions.contains($0.pathExtension.lowercased()) }
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Game & Battery Saves")
                                    .font(.caption.weight(.bold))
                                    .lineLimit(1)
                                    .accessibilityAddTraits(.isHeader)
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                                Spacer()
                                Button {
                                    if store.createManualSaveBackup(for: liveGame) {
                                        saveRefreshTick += 1
                                        saveActionMessage = "Created backup snapshot!"
                                    } else {
                                        saveActionMessage = "No save files in Saves/ yet."
                                    }
                                } label: {
                                    Label("Backup Now", systemImage: "clock.arrow.circlepath")
                                        .font(.caption2.weight(.bold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .foregroundStyle(.cyan)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.94))
                                .accessibilityHint("Creates a zip snapshot of current saves")
                            }
                            if let saveActionMessage {
                                Text(saveActionMessage)
                                    .font(.caption2.weight(.semibold))
                                    .lineLimit(2)
                                    .accessibilityAddTraits(.updatesFrequently)
                                    .foregroundStyle(.green)
                            }
                            HStack(spacing: 10) {
                                Button {
                                    showSaveImporter = true
                                } label: {
                                    Label("Import Save", systemImage: "square.and.arrow.down")
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 9)
                                        .background(AppColors.surface(colorScheme), in: RoundedRectangle(cornerRadius: 10))
                                        .contentShape(RoundedRectangle(cornerRadius: 10))
                                        .foregroundStyle(AppColors.primaryText(colorScheme))
                                }
                                .accessibilityHint("Imports a save file into this game's Saves folder")
                                if !dirFiles.isEmpty, let zipURL = exportedSavesZipURL {
                                    ShareLink(item: zipURL) {
                                        Label("Export All (.zip)", systemImage: "archivebox")
                                            .font(.caption.weight(.semibold))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 9)
                                            .background(Color.cyan.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
                                            .contentShape(RoundedRectangle(cornerRadius: 10))
                                            .foregroundStyle(.cyan)
                                    }
                                    .accessibilityHint("Exports all save files as a zip archive")
                                } else if let firstSave = saveFiles.first {
                                    ShareLink(item: firstSave) {
                                        Label("Export \(firstSave.lastPathComponent)", systemImage: "square.and.arrow.up")
                                            .font(.caption.weight(.semibold))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 9)
                                            .background(Color.cyan.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
                                            .contentShape(RoundedRectangle(cornerRadius: 10))
                                            .foregroundStyle(.cyan)
                                    }
                                    .accessibilityHint("Exports \(firstSave.lastPathComponent)")
                                }
                            }
                            if !saveFiles.isEmpty {
                                Divider()
                                Text("Save Files (\(saveFiles.count))")
                                    .font(.caption2.weight(.bold))
                                    .lineLimit(1)
                                    .accessibilityAddTraits(.isHeader)
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                                ForEach(saveFiles.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }), id: \.path) { file in
                                    let attrs = try? file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
                                    let bytes = attrs?.fileSize ?? 0
                                    let kb = max(1, bytes / 1024)
                                    let modStr = attrs?.contentModificationDate.map {
                                        Self.saveDateFormatter.string(from: $0)
                                    } ?? ""
                                    HStack(spacing: 8) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(file.lastPathComponent)
                                                .font(.caption2.monospaced())
                                                .foregroundStyle(AppColors.primaryText(colorScheme))
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.85)
                                            Text(modStr.isEmpty ? "\(kb) KB" : "\(kb) KB · \(modStr)")
                                                .font(.system(size: 10))
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.85)
                                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                                        }
                                        .accessibilityElement(children: .combine)
                                        Spacer()
                                        Button {
                                            let base = file.deletingPathExtension().lastPathComponent
                                            let ext = file.pathExtension
                                            let copyURL = file.deletingLastPathComponent().appendingPathComponent("\(base)_bak.\(ext)")
                                            do {
                                                try GameImporter.safeReplaceCopy(from: file, to: copyURL)
                                                saveRefreshTick += 1
                                                saveActionMessage = "Duplicated → \(copyURL.lastPathComponent)"
                                            } catch {
                                                saveActionMessage = "Duplicate failed: \(error.localizedDescription)"
                                            }
                                        } label: {
                                            Image(systemName: "doc.on.doc")
                                                .font(.caption2.weight(.bold))
                                                .padding(6)
                                                .background(AppColors.surface(colorScheme), in: Circle())
                                                .contentShape(Circle())
                                                .foregroundStyle(AppColors.primaryText(colorScheme))
                                        }
                                        .buttonStyle(TactilePressStyle(scale: 0.92))
                                        .accessibilityLabel("Duplicate \(file.lastPathComponent)")
                                        .accessibilityHint("Creates a backup copy of this save file")
                                        ShareLink(item: file) {
                                            Image(systemName: "square.and.arrow.up")
                                                .font(.caption2.weight(.bold))
                                                .padding(6)
                                                .background(Color.cyan.opacity(0.18), in: Circle())
                                                .contentShape(Circle())
                                                .foregroundStyle(.cyan)
                                        }
                                        .accessibilityLabel("Share \(file.lastPathComponent)")
                                        .accessibilityHint("Exports this save file")
                                        Button {
                                            pendingDeleteSaveFile = file
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.caption2.weight(.bold))
                                                .padding(6)
                                                .background(Color.red.opacity(0.18), in: Circle())
                                                .contentShape(Circle())
                                                .foregroundStyle(.red)
                                        }
                                        .buttonStyle(TactilePressStyle(scale: 0.92))
                                        .accessibilityLabel("Delete \(file.lastPathComponent)")
                                        .accessibilityHint("Prompts to permanently delete this save file")
                                    }
                                }
                            }
                            let autoBackups = store.listAutoBackups(for: liveGame)
                            if !autoBackups.isEmpty {
                                Divider()
                                Text("Recent Auto-Backups")
                                    .font(.caption2.weight(.bold))
                                    .lineLimit(1)
                                    .accessibilityAddTraits(.isHeader)
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                                ForEach(autoBackups.prefix(3), id: \.path) { backup in
                                    HStack(spacing: 8) {
                                        Text(backup.lastPathComponent)
                                            .font(.caption2.monospaced())
                                            .foregroundStyle(AppColors.primaryText(colorScheme))
                                            .lineLimit(1)
                                        Spacer()
                                        Button("Restore") {
                                            pendingRestoreBackup = backup
                                        }
                                        .font(.caption2.weight(.bold))
                                        .lineLimit(1)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Color.green.opacity(0.22), in: Capsule())
                                        .contentShape(Capsule())
                                        .foregroundStyle(.green)
                                        .buttonStyle(TactilePressStyle(scale: 0.94))
                                        .accessibilityHint("Prompts to restore saves from \(backup.lastPathComponent)")

                                        ShareLink(item: backup) {
                                            Image(systemName: "square.and.arrow.up")
                                                .font(.caption2.weight(.bold))
                                                .padding(6)
                                                .background(Color.cyan.opacity(0.18), in: Circle())
                                                .contentShape(Circle())
                                                .foregroundStyle(.cyan)
                                        }
                                        .accessibilityLabel("Share \(backup.lastPathComponent)")
                                        .accessibilityHint("Exports this auto-backup zip archive")
                                    }
                                }
                            }
                        }
                        .padding(16)
                        .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                    }

                    // Per-game mkxp.json Quick Settings (RPG Maker XP / VX / VX Ace)
                    if liveGame.engine == .rpgMakerXP {
                        let assetStatus = store.rpgMakerAssetStatus(for: liveGame)
                        let hasBundled = assetStatus.hasBundled
                        let hasSharedRTP = assetStatus.hasSharedRTP
                        let hasAnyRTP = hasBundled || hasSharedRTP
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("mkxp-z Engine Settings")
                                    .font(.caption.weight(.bold))
                                    .lineLimit(1)
                                    .accessibilityAddTraits(.isHeader)
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                                Spacer()
                                Label(
                                    hasSharedRTP ? "RTP ✓" : (hasBundled ? "Bundled ✓" : "RTP Missing"),
                                    systemImage: hasAnyRTP ? "checkmark.seal.fill" : "exclamationmark.triangle.fill"
                                )
                                .font(.caption2.weight(.bold))
                                .lineLimit(1)
                                .foregroundStyle(hasAnyRTP ? .green : .orange)
                            }
                            Toggle("Smooth Scaling", isOn: $smoothScaling)
                                .accessibilityHint("Enables bilinear smoothing in mkxp-z")
                            Toggle("Frame Skip", isOn: $frameSkip)
                                .accessibilityHint("Allows mkxp-z to skip frames to maintain speed")
                            Picker("Target FPS", selection: $fixedFramerate) {
                                Text("30 FPS").tag(30)
                                Text("60 FPS").tag(60)
                            }
                            .pickerStyle(.segmented)
                            .accessibilityLabel("Target FPS")
                            .accessibilityHint("Sets target frame rate for mkxp-z")
                            if let mkxpStatusMessage {
                                Text(mkxpStatusMessage)
                                    .font(.caption2.weight(.semibold))
                                    .lineLimit(2)
                                    .accessibilityAddTraits(.updatesFrequently)
                                    .foregroundStyle(.green)
                            }
                            HStack(spacing: 10) {
                                Button("Save mkxp.json") {
                                    let root = store.gameRootURL(for: liveGame)
                                    NativeEngineBridge.updateMKXPSettings(
                                        in: root,
                                        smoothScaling: smoothScaling,
                                        frameSkip: frameSkip,
                                        fixedFramerate: fixedFramerate
                                    )
                                    mkxpStatusMessage = "Saved mkxp.json ✓"
                                }
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(Color.cyan.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
                                .contentShape(RoundedRectangle(cornerRadius: 10))
                                .foregroundStyle(.cyan)
                                .buttonStyle(TactilePressStyle(scale: 0.95))
                                .accessibilityHint("Writes smooth scaling, frame skip, and FPS to mkxp.json")

                                Button("Reset") {
                                    let root = store.gameRootURL(for: liveGame)
                                    let mkxpURL = root.appendingPathComponent("mkxp.json")
                                    if FileManager.default.fileExists(atPath: mkxpURL.path) {
                                        do {
                                            try FileManager.default.removeItem(at: mkxpURL)
                                        } catch {
                                            EngineLogger.shared.log("[mkxp-z] Failed to remove mkxp.json: \(error.localizedDescription)")
                                        }
                                    }
                                    NativeEngineBridge.ensureMKXPConfig(in: root)
                                    let s = NativeEngineBridge.readMKXPSettings(in: root)
                                    smoothScaling = s.smoothScaling
                                    frameSkip = s.frameSkip
                                    fixedFramerate = s.fixedFramerate
                                    mkxpStatusMessage = "Reset mkxp.json to defaults ✓"
                                }
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)
                                .background(AppColors.surface(colorScheme), in: RoundedRectangle(cornerRadius: 10))
                                .contentShape(RoundedRectangle(cornerRadius: 10))
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                                .buttonStyle(TactilePressStyle(scale: 0.95))
                                .accessibilityLabel("Reset mkxp.json")
                                .accessibilityHint("Restores default mkxp-z engine configuration")
                            }
                        }
                        .padding(16)
                        .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                    }
                }
                .padding(16)
            }
            .background(AppColors.canvas(colorScheme).ignoresSafeArea())
            .navigationTitle("Game Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        let target = liveGame
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            store.launch(target)
                        }
                    } label: {
                        Label("Play", systemImage: "play.fill")
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .contentShape(Rectangle())
                    }
                    .accessibilityHint("Launches \(liveGame.title)")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .accessibilityHint("Closes Game Details")
                }
            }
            .sheet(isPresented: $showGallery) {
                ScreenshotGalleryView(game: liveGame)
            }
            .sheet(isPresented: $showSaveImporter) {
                SaveFileDocumentPicker { src in
                    guard let src else { return }
                    let accessed = src.startAccessingSecurityScopedResource()
                    defer { if accessed { src.stopAccessingSecurityScopedResource() } }
                    let saveDir = store.saveRootURL(for: liveGame)
                    let dest = saveDir.appendingPathComponent(src.lastPathComponent)
                    do {
                        try GameImporter.safeReplaceCopy(from: src, to: dest)
                        saveRefreshTick += 1
                        saveActionMessage = "Imported \(src.lastPathComponent)!"
                    } catch {
                        EngineLogger.shared.log("[Saves] Import failed: \(error.localizedDescription)")
                        saveActionMessage = "Import failed: \(error.localizedDescription)"
                    }
                }
            }
            .alert("Rename Game", isPresented: $showRenameAlert) {
                TextField("Game Title", text: $draftTitle)
                    .accessibilityLabel("Game title")
                    .accessibilityHint("Enter a new display title for this game")
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                Button("Save") {
                    store.renameGame(liveGame, to: draftTitle)
                }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Delete Save File?", isPresented: Binding(
                get: { pendingDeleteSaveFile != nil },
                set: { if !$0 { pendingDeleteSaveFile = nil } }
            )) {
                Button("Delete", role: .destructive) {
                    if let file = pendingDeleteSaveFile {
                        do {
                            try FileManager.default.removeItem(at: file)
                            saveRefreshTick += 1
                            saveActionMessage = "Deleted \(file.lastPathComponent)"
                        } catch {
                            saveActionMessage = "Delete failed: \(error.localizedDescription)"
                        }
                    }
                    pendingDeleteSaveFile = nil
                }
                Button("Cancel", role: .cancel) { pendingDeleteSaveFile = nil }
            } message: {
                Text(pendingDeleteSaveFile?.lastPathComponent ?? "This save file will be permanently removed.")
            }
            .alert("Restore Auto-Backup?", isPresented: Binding(
                get: { pendingRestoreBackup != nil },
                set: { if !$0 { pendingRestoreBackup = nil } }
            )) {
                Button("Restore", role: .destructive) {
                    if let backup = pendingRestoreBackup {
                        do {
                            try store.restoreAutoBackup(backup, for: liveGame)
                            saveRefreshTick += 1
                            saveActionMessage = "Restored \(backup.lastPathComponent)!"
                        } catch {
                            saveActionMessage = "Restore failed: \(error.localizedDescription)"
                        }
                    }
                    pendingRestoreBackup = nil
                }
                Button("Cancel", role: .cancel) { pendingRestoreBackup = nil }
            } message: {
                Text(restoreConfirmationMessage(for: pendingRestoreBackup))
            }
            .alert("Search Boxart", isPresented: $showBoxartSearchAlert) {
                TextField("Game Title", text: $draftBoxartQuery)
                    .accessibilityLabel("Boxart search title")
                    .accessibilityHint("Enter a game title to search for cover art")
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                Button("Fetch") {
                    let q = draftBoxartQuery.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !q.isEmpty else { return }
                    boxartStatusMessage = "Searching boxart…"
                    Task {
                        if let art = await CoverScraper.fetchBoxart(title: q, engine: liveGame.engine) {
                            store.setCustomCover(art, for: liveGame)
                            boxartStatusMessage = "Updated boxart ✓"
                        } else {
                            boxartStatusMessage = "No matching boxart found for \"\(q)\"."
                        }
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .onChange(of: selectedPhotoItem) { newItem in
                guard let newItem else { return }
                Task {
                    do {
                        if let data = try await newItem.loadTransferable(type: Data.self) {
                            store.setCustomCover(data, for: liveGame)
                            boxartStatusMessage = "Updated cover art ✓"
                        }
                    } catch {
                        EngineLogger.shared.log("[Details] Failed loading picked cover: \(error.localizedDescription)")
                    }
                    selectedPhotoItem = nil
                }
            }
            .task(id: saveRefreshTick) {
                guard liveGame.engine.isNativeEngine else { return }
                let targetGame = liveGame
                let saveDir = store.saveRootURL(for: targetGame)
                let files = (try? FileManager.default.contentsOfDirectory(at: saveDir, includingPropertiesForKeys: nil)) ?? []
                guard !files.isEmpty else {
                    exportedSavesZipURL = nil
                    return
                }
                let zipURL = await Task.detached(priority: .utility) {
                    do {
                        return try GameImporter.exportSavesZip(for: targetGame, saveDir: saveDir)
                    } catch {
                        EngineLogger.shared.log("[Details] Failed exporting saves zip for \(targetGame.title): \(error.localizedDescription)")
                        return nil
                    }
                }.value
                exportedSavesZipURL = zipURL
            }
            .onAppear {
                gameNotes = UserDefaults.standard.string(forKey: "zrpg.gameNotes.\(liveGame.id.uuidString)") ?? ""
                let root = store.gameRootURL(for: liveGame)
                if liveGame.engine == .rpgMakerXP {
                    let s = NativeEngineBridge.readMKXPSettings(in: root)
                    smoothScaling = s.smoothScaling
                    frameSkip = s.frameSkip
                    fixedFramerate = s.fixedFramerate
                }
                Task.detached(priority: .utility) {
                    let total = GameImporter.directoryByteSize(at: root)
                    let formatted = ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
                    await MainActor.run { folderSizeText = formatted }
                }
            }
        }
    }

    private func updatePerGameConfig(_ transform: (inout ControlConfig) -> Void) {
        if !liveGame.useCustomConfig {
            store.setUseCustomConfig(true, for: liveGame)
        }
        var cfg = store.effectiveConfig(for: liveGame)
        transform(&cfg)
        store.updateEffectiveConfig(cfg, for: liveGame)
    }

    private func restoreConfirmationMessage(for backup: URL?) -> String {
        guard let backup else { return "This will overwrite your current save files." }
        let saveDir = store.saveRootURL(for: liveGame)
        let currentSaves = (try? FileManager.default.contentsOfDirectory(
            at: saveDir,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: .skipsHiddenFiles
        )) ?? []
        let newestCurrentDate = currentSaves
            .compactMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }
            .max()
        let backupDate = (try? backup.resourceValues(forKeys: [.contentModificationDateKey, .creationDateKey]))
            .flatMap { $0.contentModificationDate ?? $0.creationDate }

        let currentText: String
        if currentSaves.isEmpty {
            currentText = "Current saves: none"
        } else if let newestCurrentDate {
            currentText = "Current saves: \(currentSaves.count) file(s), newest \(Self.saveDateFormatter.string(from: newestCurrentDate))"
        } else {
            currentText = "Current saves: \(currentSaves.count) file(s)"
        }

        let backupDateText = backupDate.map { " (\(Self.saveDateFormatter.string(from: $0)))" } ?? ""
        return "Restore \(backup.lastPathComponent)\(backupDateText)?\n\n\(currentText).\nThis will overwrite matching current save files."
    }

    private func verifyGameFiles() -> String {
        let fm = FileManager.default
        let root = store.gameRootURL(for: liveGame)
        switch liveGame.engine {
        case .rpgMakerXP:
            let hasLooseData = GameImporter.isRPGMakerXPFolder(root)
            let hasArchive = ((try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? [])
                .contains { GameImporter.rgssArchiveExtensions.contains($0.pathExtension.lowercased()) }
            return (hasLooseData || hasArchive)
                ? (hasArchive ? "Encrypted RGSS archive verified ✓" : "Core RPG Maker scripts & data verified ✓")
                : "Missing Data/Scripts.* or .rgss3a/.rgss2a/.rgssad"
        case .rpgMakerMV, .rpgMakerMZ, .html5:
            let hasHTML = fm.fileExists(atPath: root.appendingPathComponent("index.html").path)
                || fm.fileExists(atPath: root.appendingPathComponent("index.htm").path)
            return hasHTML ? "index.html verified ✓" : "Missing index.html"
        case .rpgMaker2k:
            return GameImporter.isRPGMaker2kFolder(root)
                ? "RPG_RT.ldb verified ✓" : "Missing RPG_RT.ldb"
        case .renpy:
            return fm.fileExists(atPath: root.appendingPathComponent("game").path)
                ? "Ren'Py game/ directory verified ✓" : "Missing game/ directory"
        case .flash:
            return fm.fileExists(atPath: root.appendingPathComponent("game.swf").path)
                ? "game.swf verified ✓" : "Missing game.swf"
        case .psx, .retro, .dos, .pce, .arcade:
            let files = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
            let roms = files.filter { GameImporter.retroExtensions.contains($0.pathExtension.lowercased()) || $0.pathExtension.lowercased() == "zip" }
            return roms.isEmpty
                ? "No ROM / disc image found in folder"
                : "Verified \(roms.count) ROM/disc file(s) (\(roms.first?.lastPathComponent ?? "")) ✓"
        default:
            let files = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
            return files.isEmpty ? "Game folder is empty" : "Game files verified (\(files.count) items) ✓"
        }
    }
}

struct SaveFileDocumentPicker: UIViewControllerRepresentable {
    let onPick: (URL?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item, .data], asCopy: true)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL?) -> Void
        init(onPick: @escaping (URL?) -> Void) { self.onPick = onPick }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { onPick(urls.first) }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { onPick(nil) }
    }
}
