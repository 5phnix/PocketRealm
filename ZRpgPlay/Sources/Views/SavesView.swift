import SwiftUI

struct SavesView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var searchText = ""
    @State private var importTargetGame: GameEntry?
    @State private var pendingDeleteSave: URL?
    @State private var saveRefreshTick = 0
    @State private var exportedSaveZips: [UUID: URL] = [:]
    @State private var statusBanner: String?

    private static let relativeFormatter = RelativeDateTimeFormatter()

    private var filteredGames: [GameEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return store.games }
        return store.games.filter { $0.title.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("Saves")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .accessibilityAddTraits(.isHeader)
                .foregroundStyle(AppColors.primaryText(colorScheme))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 8)

            if !store.games.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                        .accessibilityHidden(true)
                    TextField("Filter games...", text: $searchText)
                        .accessibilityLabel("Filter games by title")
                        .accessibilityHint("Filters save cards by game title")
                        .foregroundStyle(AppColors.primaryText(colorScheme))
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                                .contentShape(Circle())
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.92))
                        .accessibilityLabel("Clear save filter")
                        .accessibilityHint("Clears the game title filter")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Color(.secondarySystemFill), in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 18)
                .padding(.bottom, 10)
            }

            if let statusBanner {
                Text(statusBanner)
                    .font(.caption.weight(.medium))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .foregroundStyle(statusBanner.contains("failed") ? .red : .green)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.updatesFrequently)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 6)
                    .contentShape(Rectangle())
                    .onTapGesture { self.statusBanner = nil }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint("Tap to dismiss status message")
                    .task(id: statusBanner) {
                        let current = statusBanner
                        try? await Task.sleep(nanoseconds: 1_000_000_000)
                        if self.statusBanner == current {
                            self.statusBanner = nil
                        }
                    }
            }

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    let _ = saveRefreshTick

                if store.games.isEmpty {
                    Text("Import a game to manage and back up its save slots here. Saves are also accessible via the Files app under PocketRealm → Saves.")
                        .font(.subheadline)
                        .lineLimit(4)
                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                } else if filteredGames.isEmpty {
                    Text("No games match \"\(searchText)\".")
                        .font(.subheadline)
                        .lineLimit(2)
                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                } else {
                    ForEach(filteredGames) { game in
                        let files = store.saveFiles(for: game)
                        let totalBytes = files.reduce(Int64(0)) { acc, u in
                            acc + Int64((try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
                        }
                        let totalSizeStr = totalBytes > 0
                            ? " • " + ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
                            : ""
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(game.title)
                                        .font(.headline.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .accessibilityAddTraits(.isHeader)
                                        .foregroundStyle(AppColors.primaryText(colorScheme))
                                    Text("\(files.count) save file\(files.count == 1 ? "" : "s")\(totalSizeStr)")
                                        .font(.caption)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                                }
                                .accessibilityElement(children: .combine)

                                Spacer()

                                if !files.isEmpty {
                                    Button {
                                        if store.createManualSaveBackup(for: game) {
                                            statusBanner = "Saved snapshot for \(game.title) ✓"
                                        } else {
                                            statusBanner = "Snapshot failed: no save files found."
                                        }
                                    } label: {
                                        Image(systemName: "clock.arrow.circlepath")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.green)
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 6)
                                            .background(Color.green.opacity(0.14), in: Capsule())
                                            .contentShape(Capsule())
                                    }
                                    .buttonStyle(TactilePressStyle(scale: 0.94))
                                    .accessibilityLabel("Create Save Snapshot")
                                    .accessibilityHint("Saves a timestamped backup snapshot of current save files")
                                }

                                Button {
                                    importTargetGame = game
                                } label: {
                                    Label("Import", systemImage: "square.and.arrow.down")
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .foregroundStyle(AppColors.primaryText(colorScheme))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(AppColors.surface(colorScheme), in: Capsule())
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.94))
                                .accessibilityLabel("Import save file for \(game.title)")
                                .accessibilityHint("Imports a save file into \(game.title)")

                                if !files.isEmpty, let zipURL = exportedSaveZips[game.id] {
                                    ShareLink(item: zipURL) {
                                        Label("Backup", systemImage: "square.and.arrow.up")
                                            .font(.caption.weight(.semibold))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                            .foregroundStyle(AppColors.primaryText(colorScheme))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(AppColors.surface(colorScheme), in: Capsule())
                                            .contentShape(Capsule())
                                    }
                                    .accessibilityLabel("Backup saves for \(game.title)")
                                    .accessibilityHint("Exports all save files as a zip archive")
                                }
                            }

                            if files.isEmpty {
                                Text("No local save files yet.")
                                    .font(.caption)
                                    .lineLimit(2)
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                            } else {
                                ForEach(files, id: \.path) { file in
                                    let vals = try? file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
                                    let sizeKB = Double(vals?.fileSize ?? 0) / 1024.0
                                    let modStr = vals?.contentModificationDate.map {
                                        Self.relativeFormatter.localizedString(for: $0, relativeTo: Date())
                                    } ?? ""
                                    HStack {
                                        Image(systemName: "doc.fill")
                                            .foregroundStyle(game.engine.badgeColor)
                                            .accessibilityHidden(true)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(file.lastPathComponent)
                                                .font(.subheadline)
                                                .foregroundStyle(AppColors.primaryText(colorScheme))
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.85)
                                            Text(String(format: "%.1f KB%@", sizeKB, modStr.isEmpty ? "" : " • \(modStr)"))
                                                .font(.caption2)
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.85)
                                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                                        }
                                        .accessibilityElement(children: .combine)
                                        Spacer()
                                        ShareLink(item: file) {
                                            Image(systemName: "square.and.arrow.up")
                                                .font(.caption)
                                                .foregroundStyle(.cyan.opacity(0.9))
                                                .padding(6)
                                                .contentShape(Rectangle())
                                        }
                                        .accessibilityLabel("Export \(file.lastPathComponent)")
                                        .accessibilityHint("Shares this save file")
                                        Button(role: .destructive) {
                                            pendingDeleteSave = file
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.caption)
                                                .foregroundStyle(.red.opacity(0.85))
                                                .padding(6)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(TactilePressStyle(scale: 0.92))
                                        .accessibilityLabel("Delete \(file.lastPathComponent)")
                                        .accessibilityHint("Prompts to permanently delete this save file")
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                        .padding(16)
                        .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .padding(.bottom, 110)
        }
        .refreshable {
            saveRefreshTick += 1
        }
        .task(id: saveRefreshTick) {
            exportedSaveZips = await store.buildExportedSaveZips()
        }
        }
        .sheet(item: $importTargetGame) { game in
            SaveFileDocumentPicker { src in
                guard let src else { return }
                let accessed = src.startAccessingSecurityScopedResource()
                defer { if accessed { src.stopAccessingSecurityScopedResource() } }
                let saveDir = store.saveRootURL(for: game)
                let dest = saveDir.appendingPathComponent(src.lastPathComponent)
                do {
                    try GameImporter.safeReplaceCopy(from: src, to: dest)
                    saveRefreshTick += 1
                    statusBanner = "Imported \(src.lastPathComponent) into \(game.title)"
                } catch {
                    EngineLogger.shared.log("[Saves] Import failed: \(error.localizedDescription)")
                    statusBanner = "Import failed: \(error.localizedDescription)"
                }
            }
        }
        .alert("Delete Save File?", isPresented: Binding(
            get: { pendingDeleteSave != nil },
            set: { if !$0 { pendingDeleteSave = nil } }
        )) {
            Button("Delete", role: .destructive) {
                if let file = pendingDeleteSave {
                    store.deleteSaveFile(file)
                    saveRefreshTick += 1
                    statusBanner = "Deleted \(file.lastPathComponent)"
                }
                pendingDeleteSave = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDeleteSave = nil
            }
        } message: {
            Text(pendingDeleteSave?.lastPathComponent ?? "This save file will be permanently removed.")
        }
    }
}
