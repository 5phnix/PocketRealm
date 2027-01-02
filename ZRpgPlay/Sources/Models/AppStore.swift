import Foundation
import SwiftUI
import UIKit
import ZIPFoundation

@MainActor
final class AppStore: ObservableObject {
    @Published var games: [GameEntry] = []
    @Published var controlConfig: ControlConfig = ControlConfig() {
        didSet { saveControlConfig() }
    }
    @Published var themeConfig: ThemeConfig = ThemeConfig() {
        didSet { saveThemeConfig() }
    }
    @Published var activeGame: GameEntry?
    @Published var isImporting: Bool = false
    @Published var importError: String?
    @Published var scanMessage: String?
    @Published var collections: [String] = ["Horror RPGs", "Visual Novels", "GBA Classics"] {
        didSet { saveCollections() }
    }

    private var sessionStartDate: Date?
    private var keyProfileCache: [UUID: DetectedKeyProfile] = [:]
    private var isLoadingState = false
    private let gamesKey = "zrpg.games.v1"
    private let configKey = "zrpg.controlConfig.v1"
    private let themeKey = "zrpg.themeConfig.v1"
    private let collectionsKey = "zrpg.collections.v1"

    var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
    }

    var gamesDirectory: URL {
        documentsDirectory.appendingPathComponent("Games", isDirectory: true)
    }

    var savesDirectory: URL {
        documentsDirectory.appendingPathComponent("Saves", isDirectory: true)
    }

    var coversDirectory: URL {
        documentsDirectory.appendingPathComponent("Covers", isDirectory: true)
    }

    var backupsDirectory: URL {
        documentsDirectory.appendingPathComponent("Backups", isDirectory: true)
    }

    var biosDirectory: URL {
        documentsDirectory.appendingPathComponent("BIOS", isDirectory: true)
    }

    var rtpDirectory: URL {
        documentsDirectory.appendingPathComponent("RTP", isDirectory: true)
    }

    init() {
        ensureDirectories()
        loadState()
        refreshMissingCovers()
    }

    private func ensureDirectories() {
        let fm = FileManager.default
        EngineLogger.shared.log("[Store] Ensuring PocketRealm directories")
        for dir in [gamesDirectory, savesDirectory, coversDirectory, backupsDirectory, biosDirectory, rtpDirectory] {
            do {
                try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            } catch {
                EngineLogger.shared.log("[Store] Failed creating \(dir.lastPathComponent): \(error.localizedDescription)")
            }
        }
    }

    func gameRootURL(for game: GameEntry) -> URL {
        gamesDirectory.appendingPathComponent(game.relativeFolderPath, isDirectory: true)
    }

    func saveRootURL(for game: GameEntry) -> URL {
        if game.engine == .rpgMakerXP {
            return gameRootURL(for: game).appendingPathComponent("Saves", isDirectory: true)
        }
        return savesDirectory.appendingPathComponent(game.id.uuidString, isDirectory: true)
    }

    func coverImage(for game: GameEntry) -> UIImage? {
        let customFile = coversDirectory.appendingPathComponent("\(game.id.uuidString).jpg")
        if let custom = UIImage(contentsOfFile: customFile.path) {
            return custom
        }
        guard let rel = game.coverRelativePath else { return nil }
        let url = gamesDirectory.appendingPathComponent(rel)
        return UIImage(contentsOfFile: url.path)
    }

    func setCustomCover(_ data: Data, for game: GameEntry) {
        guard !data.isEmpty, let img = UIImage(data: data),
              let jpeg = img.jpegData(compressionQuality: 0.85) else { return }
        do {
            try FileManager.default.createDirectory(at: coversDirectory, withIntermediateDirectories: true)
            let customFile = coversDirectory.appendingPathComponent("\(game.id.uuidString).jpg")
            try jpeg.write(to: customFile, options: .atomic)
        } catch {
            EngineLogger.shared.log("[Store] Failed to save cover for \(game.title): \(error.localizedDescription)")
        }
        objectWillChange.send()
    }

    func downloadAndImportZip(from urlString: String) {
        guard !isImporting else { return }
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            importError = "Please enter a valid http:// or https:// .zip URL."
            return
        }

        isImporting = true
        importError = nil
        let targetDir = gamesDirectory

        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            do {
                let (tempURL, response) = try await URLSession.shared.download(from: url)
                if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                    do {
                        try FileManager.default.removeItem(at: tempURL)
                    } catch {
                        EngineLogger.shared.log("[Import] Failed removing HTTP temp file: \(error.localizedDescription)")
                    }
                    throw NSError(domain: "PocketRealm", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Server returned HTTP \(http.statusCode)."])
                }
                let rawName = ((response.suggestedFilename ?? url.lastPathComponent) as NSString).lastPathComponent
                let destName = rawName.isEmpty || rawName == "/" || rawName == "." || rawName == ".." ? "downloaded.zip" : rawName
                let destTemp = FileManager.default.temporaryDirectory.appendingPathComponent(destName)
                try? FileManager.default.removeItem(at: destTemp)
                try FileManager.default.moveItem(at: tempURL, to: destTemp)
                defer {
                    do {
                        if FileManager.default.fileExists(atPath: destTemp.path) {
                            try FileManager.default.removeItem(at: destTemp)
                        }
                    } catch {
                        EngineLogger.shared.log("[Import] Failed removing temp download: \(error.localizedDescription)")
                    }
                }
                let entry = try Self.importSingleFile(from: destTemp, gamesDirectory: targetDir)
                await self.finishGameImport(entry, sourceFilename: destName)
            } catch {
                await MainActor.run {
                    EngineLogger.shared.log("[Import] Download failed: \(error.localizedDescription)")
                    self.importError = "Download failed: \(error.localizedDescription)"
                    self.isImporting = false
                }
            }
        }
    }

    func effectiveConfig(for game: GameEntry) -> ControlConfig {
        if game.useCustomConfig, let custom = game.customConfig {
            return custom
        }
        var cfg = controlConfig
        if cfg.autoLayoutByEngine {
            cfg.style = cfg.engineSkins[game.engine.rawValue] ?? ControlStyle.recommended(for: game.engine)
        }
        if cfg.autoDetectMappings {
            let detected = detectKeyProfile(for: game)
            cfg.buttonMappings = detected.mappings
        }
        return cfg
    }

    func detectKeyProfile(for game: GameEntry, forceRefresh: Bool = false) -> DetectedKeyProfile {
        if !forceRefresh, let cached = keyProfileCache[game.id] {
            return cached
        }
        let root = gameRootURL(for: game)
        let profile = KeyMappingDetector.detect(for: game.engine, at: root)
        keyProfileCache[game.id] = profile
        return profile
    }

    func applyAutoDetectedMappings(for game: GameEntry) -> DetectedKeyProfile {
        let profile = detectKeyProfile(for: game, forceRefresh: true)
        if let idx = games.firstIndex(where: { $0.id == game.id }), games[idx].useCustomConfig {
            var updated = games[idx].customConfig ?? controlConfig
            updated.buttonMappings = profile.mappings
            games[idx].customConfig = updated
            saveGames()
        } else {
            var updated = controlConfig
            updated.buttonMappings = profile.mappings
            controlConfig = updated
        }
        return profile
    }

    func updateEffectiveConfig(_ config: ControlConfig, for game: GameEntry) {
        if let idx = games.firstIndex(where: { $0.id == game.id }), games[idx].useCustomConfig {
            games[idx].customConfig = config
            saveGames()
        } else {
            controlConfig = config
        }
    }

    func toggleFavorite(for game: GameEntry) {
        guard let idx = games.firstIndex(where: { $0.id == game.id }) else { return }
        games[idx].isFavorite.toggle()
        EngineLogger.shared.log("[Store] Favorite=\(games[idx].isFavorite) for \(games[idx].title)")
        saveGames()
    }

    func addCollection(_ name: String) {
        let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard !trimmed.isEmpty, !collections.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) else { return }
        collections.append(trimmed)
        EngineLogger.shared.log("[Store] Created collection: \(trimmed)")
    }

    func removeCollection(_ name: String) {
        collections.removeAll { $0 == name }
        EngineLogger.shared.log("[Store] Removed collection: \(name)")
        for idx in games.indices {
            games[idx].collections.removeAll { $0 == name }
        }
        saveGames()
    }

    func toggleGame(_ game: GameEntry, inCollection name: String) {
        guard !name.isEmpty, let idx = games.firstIndex(where: { $0.id == game.id }) else { return }
        if games[idx].collections.contains(name) {
            games[idx].collections.removeAll { $0 == name }
        } else {
            games[idx].collections.append(name)
        }
        saveGames()
    }

    struct AdventurerBadge: Identifiable, Sendable {
        let id: String
        let title: String
        let icon: String
        let color: Color
        let unlocked: Bool
    }

    var adventurerBadges: [AdventurerBadge] {
        let uniqueEngines = Set(games.map(\.engine)).count
        let totalHours = games.reduce(0) { $0 + $1.totalPlaytimeSeconds } / 3600.0
        let favCount = games.filter(\.isFavorite).count
        return [
            AdventurerBadge(id: "first", title: "First Quest", icon: "flag.fill", color: .cyan, unlocked: !games.isEmpty),
            AdventurerBadge(id: "collector", title: "Collector (5+)", icon: "square.stack.3d.up.fill", color: .purple, unlocked: games.count >= 5),
            AdventurerBadge(id: "poly", title: "Multi-Engine", icon: "cpu.fill", color: .orange, unlocked: uniqueEngines >= 2),
            AdventurerBadge(id: "star", title: "Curator", icon: "star.fill", color: .yellow, unlocked: favCount >= 1),
            AdventurerBadge(id: "hour", title: "1h+ Played", icon: "clock.fill", color: .green, unlocked: totalHours >= 1.0)
        ]
    }

    func setUseCustomConfig(_ enabled: Bool, for game: GameEntry) {
        guard let idx = games.firstIndex(where: { $0.id == game.id }),
              games[idx].useCustomConfig != enabled else { return }
        games[idx].useCustomConfig = enabled
        if enabled && games[idx].customConfig == nil {
            games[idx].customConfig = controlConfig
        }
        saveGames()
    }

    var featuredGame: GameEntry? {
        games.max {
            ($0.lastPlayedAt ?? $0.addedAt) < ($1.lastPlayedAt ?? $1.addedAt)
        }
    }

    var totalPlaytimeFormatted: String {
        let total = games.reduce(0) { $0 + $1.totalPlaytimeSeconds }
        let mins = max(0, Int(total / 60))
        if mins < 60 { return "\(mins) min" }
        return String(format: "%.1f hrs", total / 3600.0)
    }

    var sortedGames: [GameEntry] {
        switch themeConfig.sortBy {
        case .recent:
            return games.sorted { ($0.lastPlayedAt ?? $0.addedAt) > ($1.lastPlayedAt ?? $1.addedAt) }
        case .title:
            return games.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .playtime:
            return games.sorted { $0.totalPlaytimeSeconds > $1.totalPlaytimeSeconds }
        }
    }

    var recentlyPlayed: [GameEntry] {
        sortedGames
    }

    func launch(_ game: GameEntry) {
        guard activeGame == nil else { return }
        sessionStartDate = Date()
        let targetMode: OrientationMode
        if let idx = games.firstIndex(where: { $0.id == game.id }) {
            games[idx].lastPlayedAt = Date()
            saveGames()
            activeGame = games[idx]
            EngineLogger.shared.log("[Launch] \(games[idx].title) (\(games[idx].engine.rawValue))")
            targetMode = effectiveConfig(for: games[idx]).orientationMode
        } else {
            activeGame = game
            targetMode = controlConfig.orientationMode
        }
        let launchedGameID = game.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard self?.activeGame?.id == launchedGameID else { return }
            AppDelegate.applyOrientation(targetMode)
        }
    }

    func closeActiveGame() {
        if let active = activeGame, let start = sessionStartDate {
            let elapsed = max(0, Date().timeIntervalSince(start))
            if let idx = games.firstIndex(where: { $0.id == active.id }) {
                games[idx].totalPlaytimeSeconds += elapsed
                EngineLogger.shared.log("[Session] Closed \(active.title) after \(Int(elapsed))s")
                saveGames()
            }
            backupSavesOnExit(for: active)
        }
        sessionStartDate = nil
        activeGame = nil
        MKXPZCheatSession.shared.clearCache()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard self?.activeGame == nil else { return }
            AppDelegate.applyOrientation(.auto)
        }
    }

    func backupSavesOnExit(for game: GameEntry) {
        if controlConfig.autoBackupSaves {
            autoBackupSaves(for: game)
        }
        if controlConfig.autoSyncOnExit {
            syncSavesOnExit()
        }
    }

    private func syncSavesOnExit() {
        Task { @MainActor in
            CloudSyncManager.shared.syncNow()
            if !WebDAVSyncManager.shared.serverURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                await WebDAVSyncManager.shared.uploadBackupZip()
            }
        }
    }

    @discardableResult
    func createManualSaveBackup(for game: GameEntry) -> Bool {
        let saveDir = saveRootURL(for: game)
        let files = (try? FileManager.default.contentsOfDirectory(at: saveDir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        guard !files.isEmpty else { return false }
        autoBackupSaves(for: game)
        return true
    }

    func backupDirectory(for game: GameEntry) -> URL {
        backupsDirectory.appendingPathComponent(game.id.uuidString, isDirectory: true)
    }

    func listAutoBackups(for game: GameEntry) -> [URL] {
        let dir = backupDirectory(for: game)
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.creationDateKey],
            options: .skipsHiddenFiles
        ) else { return [] }
        return items
            .filter { $0.pathExtension.lowercased() == "zip" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    func restoreAutoBackup(_ zipURL: URL, for game: GameEntry) throws {
        let fm = FileManager.default
        let saveDir = saveRootURL(for: game)
        try fm.createDirectory(at: saveDir, withIntermediateDirectories: true)
        let tempDir = fm.temporaryDirectory.appendingPathComponent("restore-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer {
            do {
                if fm.fileExists(atPath: tempDir.path) {
                    try fm.removeItem(at: tempDir)
                }
            } catch {
                EngineLogger.shared.log("[Backup] Failed removing restore tempDir: \(error.localizedDescription)")
            }
        }
        try fm.unzipItem(at: zipURL, to: tempDir)
        let files = try fm.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
        for src in files {
            let dest = saveDir.appendingPathComponent(src.lastPathComponent)
            try GameImporter.safeReplaceCopy(from: src, to: dest)
        }
    }

    private static let backupDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return df
    }()

    private func autoBackupSaves(for game: GameEntry) {
        let fm = FileManager.default
        let saveDir = saveRootURL(for: game)
        guard let files = try? fm.contentsOfDirectory(at: saveDir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles),
              !files.isEmpty else { return }
        let gameBackupDir = backupDirectory(for: game)
        do {
            try fm.createDirectory(at: gameBackupDir, withIntermediateDirectories: true)
            let zipURL = gameBackupDir.appendingPathComponent("backup-\(Self.backupDateFormatter.string(from: Date())).zip")
            let tempZip = try GameImporter.exportSavesZip(for: game, saveDir: saveDir)
            try? fm.removeItem(at: zipURL)
            try fm.copyItem(at: tempZip, to: zipURL)
            EngineLogger.shared.log("[Backup] Saved \(zipURL.lastPathComponent) for \(game.title)")
            try? fm.removeItem(at: tempZip)
        } catch {
            EngineLogger.shared.log("[Backup] Failed for \(game.title): \(error.localizedDescription)")
        }
        // Keep only the 5 newest backups per game
        if let existing = try? fm.contentsOfDirectory(at: gameBackupDir, includingPropertiesForKeys: [.creationDateKey], options: .skipsHiddenFiles) {
            let zips = existing.filter { $0.pathExtension.lowercased() == "zip" }
            if zips.count > 5 {
                let sorted = zips.sorted {
                    let d0 = (try? $0.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                    let d1 = (try? $1.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                    return d0 < d1
                }
                for old in sorted.prefix(zips.count - 5) {
                    do {
                        try fm.removeItem(at: old)
                    } catch {
                        EngineLogger.shared.log("[Backup] Failed pruning \(old.lastPathComponent): \(error.localizedDescription)")
                    }
                }
            }
        }
    }

    func scanGamesFolder() {
        guard !isImporting else { return }
        let existing = Set(games.map { $0.relativeFolderPath })
        let targetDir = gamesDirectory
        isImporting = true
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            let found = GameImporter.scanFolderForGames(gamesDirectory: targetDir, existingRelativePaths: existing)
            await MainActor.run {
                self.isImporting = false
                if !found.isEmpty {
                    self.games.insert(contentsOf: found, at: 0)
                    self.saveGames()
                    self.scanMessage = "Added \(found.count) new game\(found.count == 1 ? "" : "s") from Files."
                    EngineLogger.shared.log("[Scan] Added \(found.count) new game(s)")
                } else {
                    self.scanMessage = "No new games or .zip archives found in Games folder."
                }
            }
            for entry in found where entry.coverRelativePath == nil {
                if let artData = await CoverScraper.fetchBoxart(title: entry.title, engine: entry.engine) {
                    await MainActor.run {
                        self.setCustomCover(artData, for: entry)
                    }
                }
            }
        }
    }

    func importMultiDiscM3U(from urls: [URL]) {
        guard !isImporting, !urls.isEmpty else { return }
        isImporting = true
        importError = nil
        let targetDir = gamesDirectory
        let baseTitle = urls.first?.deletingPathExtension().lastPathComponent ?? "Multi-Disc Game"
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            do {
                let entry = try GameImporter.createM3UPlaylist(from: urls, title: baseTitle, gamesDirectory: targetDir)
                await self.finishGameImport(entry, sourceFilename: urls.first?.lastPathComponent ?? baseTitle)
            } catch {
                EngineLogger.shared.log("[Import] M3U failed: \(error.localizedDescription)")
                await MainActor.run {
                    self.importError = error.localizedDescription
                    self.isImporting = false
                }
            }
        }
    }

    func importGameArchive(from url: URL) {
        importGameArchives(from: [url])
    }

    func importGameArchives(from urls: [URL]) {
        guard !isImporting, !urls.isEmpty else { return }
        isImporting = true
        importError = nil
        let targetDir = gamesDirectory

        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            var errors: [String] = []
            for url in urls {
                do {
                    let entry = try Self.importSingleFile(from: url, gamesDirectory: targetDir)
                    await self.finishGameImport(entry, sourceFilename: url.lastPathComponent, clearImporting: false)
                } catch {
                    EngineLogger.shared.log("[Import] Failed \(url.lastPathComponent): \(error.localizedDescription)")
                    errors.append("\(url.lastPathComponent): \(error.localizedDescription)")
                }
            }
            await MainActor.run {
                self.isImporting = false
                if !errors.isEmpty {
                    self.importError = errors.joined(separator: "\n")
                }
            }
        }
    }

    nonisolated private static func importSingleFile(from url: URL, gamesDirectory: URL) throws -> GameEntry {
        let ext = url.pathExtension.lowercased()
        if ext == "swf" {
            return try GameImporter.importFlashSWF(from: url, gamesDirectory: gamesDirectory)
        }
        if GameImporter.retroExtensions.contains(ext) {
            return try GameImporter.importRetroROM(from: url, gamesDirectory: gamesDirectory)
        }
        return try GameImporter.importZip(from: url, gamesDirectory: gamesDirectory)
    }

    private func finishGameImport(_ entry: GameEntry, sourceFilename: String, clearImporting: Bool = true) async {
        EngineLogger.shared.log("[Import] Added \(entry.title) (\(entry.engine.rawValue))")
        await MainActor.run {
            self.games.insert(entry, at: 0)
            self.saveGames()
            if clearImporting {
                self.isImporting = false
            }
        }
        if entry.coverRelativePath == nil,
           let artData = await CoverScraper.fetchBoxart(title: entry.title, engine: entry.engine, romFilename: sourceFilename) {
            await MainActor.run {
                self.setCustomCover(artData, for: entry)
            }
        }
    }

    func renameGame(_ game: GameEntry, to newTitle: String) {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let idx = games.firstIndex(where: { $0.id == game.id }),
              games[idx].title != trimmed else { return }
        EngineLogger.shared.log("[Store] Renamed '\(games[idx].title)' to '\(trimmed)'")
        games[idx].title = trimmed
        saveGames()
    }

    func resetPlaytime(for game: GameEntry) {
        guard let idx = games.firstIndex(where: { $0.id == game.id }) else { return }
        EngineLogger.shared.log("[Store] Reset playtime for \(games[idx].title)")
        games[idx].totalPlaytimeSeconds = 0
        saveGames()
    }

    func updateEngine(_ engine: GameEngine, for game: GameEntry) {
        guard let idx = games.firstIndex(where: { $0.id == game.id }),
              games[idx].engine != engine else { return }
        EngineLogger.shared.log("[Store] Engine override for \(games[idx].title): \(engine.rawValue)")
        games[idx].engine = engine
        keyProfileCache.removeValue(forKey: game.id)
        saveGames()
    }

    func deleteGame(_ game: GameEntry) {
        EngineLogger.shared.log("[Store] Deleting game: \(game.title)")
        var cleanupURLs: [URL] = []
        let trimmedRel = game.relativeFolderPath.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        if !trimmedRel.isEmpty && trimmedRel != "." && trimmedRel != ".." {
            let root = gameRootURL(for: game)
            if let topComponent = trimmedRel.split(separator: "/").first.map(String.init),
               !topComponent.isEmpty, topComponent != ".", topComponent != ".." {
                cleanupURLs.append(gamesDirectory.appendingPathComponent(topComponent, isDirectory: true))
            } else {
                cleanupURLs.append(root)
            }
        }
        cleanupURLs.append(contentsOf: [
            saveRootURL(for: game),
            backupDirectory(for: game),
            ScreenshotStore.directory(for: game.id),
            documentsDirectory.appendingPathComponent("PocketRealm/SaveThumbnails/\(game.id.uuidString)", isDirectory: true),
            coversDirectory.appendingPathComponent("\(game.id.uuidString).jpg")
        ])
        for url in cleanupURLs where FileManager.default.fileExists(atPath: url.path) {
            do {
                try FileManager.default.removeItem(at: url)
            } catch {
                EngineLogger.shared.log("[Store] Cleanup failed for \(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
        UserDefaults.standard.removeObject(forKey: "zrpg.gameNotes.\(game.id.uuidString)")
        UserDefaults.standard.removeObject(forKey: "zrpg.libretroCheats.\(game.id.uuidString)")
        keyProfileCache.removeValue(forKey: game.id)
        games.removeAll { $0.id == game.id }
        saveGames()
    }

    func saveFiles(for game: GameEntry) -> [URL] {
        let dir = saveRootURL(for: game)
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey], options: .skipsHiddenFiles)) ?? []
        return files.filter { !$0.hasDirectoryPath }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    func exportSavesArchive(for game: GameEntry) -> URL? {
        let dir = saveRootURL(for: game)
        do {
            return try GameImporter.exportSavesZip(for: game, saveDir: dir)
        } catch {
            EngineLogger.shared.log("[Saves] Export failed for \(game.title): \(error.localizedDescription)")
            return nil
        }
    }

    func buildExportedSaveZips() async -> [UUID: URL] {
        let snapshots = games.map { game in
            (game: game, saveDir: saveRootURL(for: game), hasFiles: !saveFiles(for: game).isEmpty)
        }
        return await Task.detached(priority: .utility) {
            var map: [UUID: URL] = [:]
            for item in snapshots where item.hasFiles {
                if let url = try? GameImporter.exportSavesZip(for: item.game, saveDir: item.saveDir) {
                    map[item.game.id] = url
                }
            }
            return map
        }.value
    }

    func restoreSavesArchive(from zipURL: URL, for game: GameEntry) {
        let dir = saveRootURL(for: game)
        do {
            let count = try GameImporter.importSavesZip(from: zipURL, to: dir)
            scanMessage = "Restored \(count) save file\(count == 1 ? "" : "s") for \(game.title)."
            EngineLogger.shared.log("[Saves] Restored \(count) file(s) for \(game.title)")
            objectWillChange.send()
        } catch {
            EngineLogger.shared.log("[Saves] Restore failed for \(game.title): \(error.localizedDescription)")
            importError = "Failed to restore saves: \(error.localizedDescription)"
        }
    }

    func deleteSaveFile(_ url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
            EngineLogger.shared.log("[Saves] Deleted \(url.lastPathComponent)")
            objectWillChange.send()
        } catch {
            EngineLogger.shared.log("[Saves] Delete failed for \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    private func refreshMissingCovers() {
        var updated = false
        var missingEntries: [GameEntry] = []
        for idx in games.indices {
            let customFile = coversDirectory.appendingPathComponent("\(games[idx].id.uuidString).jpg")
            let hasCustom = FileManager.default.fileExists(atPath: customFile.path)
            if games[idx].coverRelativePath == nil && !hasCustom {
                let root = gameRootURL(for: games[idx])
                if let cover = GameImporter.detectCoverImage(at: root) {
                    games[idx].coverRelativePath = GameImporter.relativePath(from: gamesDirectory, to: cover)
                    updated = true
                } else {
                    missingEntries.append(games[idx])
                }
            }
        }
        if updated { saveGames() }

        if !missingEntries.isEmpty {
            Task.detached(priority: .utility) { [weak self] in
                guard let self else { return }
                for entry in missingEntries {
                    guard !Task.isCancelled else { return }
                    let root = await MainActor.run { self.gameRootURL(for: entry) }
                    let romName = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil))?
                        .first(where: { GameImporter.retroExtensions.contains($0.pathExtension.lowercased()) })?.lastPathComponent
                    if let artData = await CoverScraper.fetchBoxart(title: entry.title, engine: entry.engine, romFilename: romName) {
                        await MainActor.run {
                            self.setCustomCover(artData, for: entry)
                        }
                    }
                }
            }
        }
    }

    func clearKeyProfileCache() {
        keyProfileCache.removeAll()
    }

    private static let rtpFolderNames = ["RPGVXAce", "RPGVX", "RPGXP", ""]

    func rpgMakerAssetStatus(for game: GameEntry) -> (hasBundled: Bool, hasSharedRTP: Bool) {
        let fm = FileManager.default
        let gameRoot = gameRootURL(for: game)
        let hasBundled = fm.fileExists(atPath: gameRoot.appendingPathComponent("Graphics/Tilesets").path)
            || fm.fileExists(atPath: gameRoot.appendingPathComponent("graphics/tilesets").path)
            || (((try? fm.contentsOfDirectory(at: gameRoot, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? [])
                .contains { GameImporter.rgssArchiveExtensions.contains($0.pathExtension.lowercased()) })
        let hasSharedRTP = Self.rtpFolderNames.contains { name in
            let dir = name.isEmpty ? rtpDirectory : rtpDirectory.appendingPathComponent(name, isDirectory: true)
            return fm.fileExists(atPath: dir.appendingPathComponent("Graphics").path)
                || fm.fileExists(atPath: dir.appendingPathComponent("Audio").path)
        }
        return (hasBundled, hasSharedRTP)
    }

    private func decode<T: Decodable>(_ type: T.Type, forKey key: String, label: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            EngineLogger.shared.log("[Store] Failed to decode \(label): \(error.localizedDescription)")
            return nil
        }
    }

    private func loadState() {
        isLoadingState = true
        defer { isLoadingState = false }
        if let decoded = decode([GameEntry].self, forKey: gamesKey, label: "games") {
            games = decoded
        }
        if let decoded = decode(ControlConfig.self, forKey: configKey, label: "controlConfig") {
            controlConfig = decoded
        }
        if let decoded = decode(ThemeConfig.self, forKey: themeKey, label: "themeConfig") {
            themeConfig = decoded
        }
        if let decoded = decode([String].self, forKey: collectionsKey, label: "collections") {
            collections = decoded
        }
    }

    private func persist<T: Encodable>(_ value: T, forKey key: String) {
        guard !isLoadingState else { return }
        do {
            let data = try JSONEncoder().encode(value)
            UserDefaults.standard.set(data, forKey: key)
        } catch {
            EngineLogger.shared.log("[Store] Failed to encode \(key): \(error.localizedDescription)")
        }
    }

    private func saveCollections() {
        persist(collections, forKey: collectionsKey)
    }

    private func saveGames() {
        persist(games, forKey: gamesKey)
    }

    private func saveControlConfig() {
        persist(controlConfig, forKey: configKey)
    }

    private func saveThemeConfig() {
        persist(themeConfig, forKey: themeKey)
    }
}
