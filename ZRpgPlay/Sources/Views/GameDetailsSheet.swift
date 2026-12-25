import SwiftUI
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
    @State private var showSaveImporter = false
    @State private var saveActionMessage: String?
    @State private var draftTitle = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var smoothScaling = true
    @State private var frameSkip = false
    @State private var fixedFramerate = 60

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

                        VStack(alignment: .leading, spacing: 5) {
                            Text(liveGame.title)
                                .font(.headline.weight(.bold))
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                                .lineLimit(2)
                            HStack(spacing: 6) {
                                Text(liveGame.engine.displayName)
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(liveGame.engine.badgeColor.opacity(0.2), in: Capsule())
                                    .foregroundStyle(liveGame.engine.badgeColor)
                                Text(liveGame.formattedPlaytime)
                                    .font(.caption2)
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                            }
                        }
                        Spacer()
                        Button {
                            store.toggleFavorite(for: liveGame)
                        } label: {
                            Image(systemName: liveGame.isFavorite ? "star.fill" : "star")
                                .font(.title3)
                                .foregroundStyle(liveGame.isFavorite ? .yellow : AppColors.secondaryText(colorScheme))
                                .padding(8)
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.85))
                    }
                    .padding(16)
                    .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(AppColors.border(colorScheme), lineWidth: 0.8))

                    // Primary Actions
                    HStack(spacing: 10) {
                        Button {
                            dismiss()
                            store.launch(liveGame)
                        } label: {
                            Label("Play Now", systemImage: "play.fill")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(store.themeConfig.accent.gradient, in: RoundedRectangle(cornerRadius: 14))
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(GlowPressStyle(tint: store.themeConfig.accent.startColor))

                        Button {
                            showGallery = true
                        } label: {
                            Label("Gallery", systemImage: "photo.on.rectangle")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(AppColors.surface(colorScheme), in: RoundedRectangle(cornerRadius: 14))
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.95))
                    }

                    // Rename & Custom Cover Art Row
                    HStack(spacing: 10) {
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label("Change Cover", systemImage: "photo.badge.plus")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                        }

                        Button {
                            draftTitle = liveGame.title
                            showRenameAlert = true
                        } label: {
                            Label("Rename", systemImage: "pencil")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.95))

                        if liveGame.engine == .psx || liveGame.engine == .gamecube || liveGame.engine == .wii || liveGame.engine == .n64 || liveGame.engine == .psp || liveGame.engine == .ps2 || liveGame.engine == .dreamcast || liveGame.engine == .n3ds || liveGame.engine == .saturn || liveGame.engine == .arcade || liveGame.engine == .dos || liveGame.engine == .pce || liveGame.engine == .vita || liveGame.engine == .retro {
                            Button {
                                draftBoxartQuery = liveGame.title
                                showBoxartSearchAlert = true
                            } label: {
                                Label("Boxart", systemImage: "sparkles")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(Color.cyan.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.cyan.opacity(0.45), lineWidth: 0.8))
                                    .foregroundStyle(.cyan)
                            }
                            .buttonStyle(TactilePressStyle(scale: 0.95))
                        }
                    }

                    // Manual Engine Override Card
                    HStack {
                        Label("Engine", systemImage: "cpu")
                            .font(.caption.weight(.bold))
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
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                            Spacer()
                            Button("Re-Detect") {
                                _ = store.applyAutoDetectedMappings(for: liveGame)
                            }
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.cyan)
                        }
                        Text(profile.profileName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText(colorScheme))
                        Text(profile.reason)
                            .font(.caption)
                            .foregroundStyle(AppColors.secondaryText(colorScheme))

                        if !liveGame.collections.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(liveGame.collections, id: \.self) { col in
                                        Text("📁 \(col)")
                                            .font(.caption2.weight(.semibold))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color.white.opacity(0.08), in: Capsule())
                                            .foregroundStyle(AppColors.primaryText(colorScheme))
                                    }
                                }
                            }
                        }

                        if liveGame.engine == .psx {
                            Divider().background(Color.white.opacity(0.08))
                            Label("PS1 Tip: Drop optional scph5501.bin in Files → On My iPhone → PocketRealm → BIOS. For multi-disc games like FFVII, use an .m3u playlist!", systemImage: "opticaldisc")
                                .font(.caption2)
                                .foregroundStyle(.cyan.opacity(0.9))
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(AppColors.border(colorScheme), lineWidth: 0.8))

                    // Per-game Battery Save (.srm / .sav) Import & Export
                    if liveGame.engine.isNativeEngine {
                        let saveDir = store.saveRootURL(for: liveGame)
                        let saveFiles = ((try? FileManager.default.contentsOfDirectory(at: saveDir, includingPropertiesForKeys: nil)) ?? [])
                            .filter { ["srm", "sav", "mcr", "eep", "sra", "fla", "dsv"].contains($0.pathExtension.lowercased()) }
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Battery Saves (.srm / .sav)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                            if let saveActionMessage {
                                Text(saveActionMessage)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.green)
                            }
                            HStack(spacing: 10) {
                                Button {
                                    showSaveImporter = true
                                } label: {
                                    Label("Import Save", systemImage: "square.and.arrow.down")
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 9)
                                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                                        .foregroundStyle(AppColors.primaryText(colorScheme))
                                }
                                if let firstSave = saveFiles.first {
                                    ShareLink(item: firstSave) {
                                        Label("Export \(firstSave.lastPathComponent)", systemImage: "square.and.arrow.up")
                                            .font(.caption.weight(.semibold))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 9)
                                            .background(Color.cyan.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
                                            .foregroundStyle(.cyan)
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
                        VStack(alignment: .leading, spacing: 10) {
                            Text("mkxp-z Engine Settings")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                            Toggle("Smooth Scaling", isOn: $smoothScaling)
                            Toggle("Frame Skip", isOn: $frameSkip)
                            Picker("Target FPS", selection: $fixedFramerate) {
                                Text("30 FPS").tag(30)
                                Text("60 FPS").tag(60)
                            }
                            .pickerStyle(.segmented)
                            Button("Save mkxp.json") {
                                let root = store.gameRootURL(for: liveGame)
                                NativeEngineBridge.updateMKXPSettings(
                                    in: root,
                                    smoothScaling: smoothScaling,
                                    frameSkip: frameSkip,
                                    fixedFramerate: fixedFramerate
                                )
                            }
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(Color.cyan.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.cyan)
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
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showGallery) {
                ScreenshotGalleryView(game: liveGame)
            }
            .fileImporter(
                isPresented: $showSaveImporter,
                allowedContentTypes: [.item],
                allowsMultipleSelection: false
            ) { result in
                guard case .success(let urls) = result, let src = urls.first else { return }
                let accessed = src.startAccessingSecurityScopedResource()
                defer { if accessed { src.stopAccessingSecurityScopedResource() } }
                let saveDir = store.saveRootURL(for: liveGame)
                let dest = saveDir.appendingPathComponent(src.lastPathComponent)
                do {
                    try FileManager.default.createDirectory(at: saveDir, withIntermediateDirectories: true)
                    if FileManager.default.fileExists(atPath: dest.path) {
                        try FileManager.default.removeItem(at: dest)
                    }
                    try FileManager.default.copyItem(at: src, to: dest)
                    saveActionMessage = "Imported \(src.lastPathComponent)!"
                } catch {
                    saveActionMessage = "Import failed: \(error.localizedDescription)"
                }
            }
            .alert("Rename Game", isPresented: $showRenameAlert) {
                TextField("Game Title", text: $draftTitle)
                Button("Save") {
                    store.renameGame(liveGame, to: draftTitle)
                }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Search Boxart", isPresented: $showBoxartSearchAlert) {
                TextField("Game Title", text: $draftBoxartQuery)
                Button("Fetch") {
                    let q = draftBoxartQuery
                    Task {
                        if let art = await CoverScraper.fetchBoxart(title: q, engine: liveGame.engine) {
                            await MainActor.run {
                                store.setCustomCover(art, for: liveGame)
                            }
                        }
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .onChange(of: selectedPhotoItem) { newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self) {
                        await MainActor.run {
                            store.setCustomCover(data, for: liveGame)
                        }
                    }
                }
            }
            .onAppear {
                if liveGame.engine == .rpgMakerXP {
                    let s = NativeEngineBridge.readMKXPSettings(in: store.gameRootURL(for: liveGame))
                    smoothScaling = s.smoothScaling
                    frameSkip = s.frameSkip
                    fixedFramerate = s.fixedFramerate
                }
            }
        }
    }
}
