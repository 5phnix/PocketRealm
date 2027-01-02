import Foundation
import ZIPFoundation

enum GameImportError: LocalizedError, Sendable {
    case invalidArchive
    case indexNotFound
    case installedAsRTP

    var errorDescription: String? {
        switch self {
        case .invalidArchive:
            return "Could not extract the selected .zip archive."
        case .indexNotFound:
            return "No supported game found inside this archive (RPG Maker XP/VX/VXA/2K/MV/MZ, Ren'Py, HTML5, Flash .swf, or Retro ROMs)."
        case .installedAsRTP:
            return "Detected RPG Maker VX Ace RTP pack and installed it to RTP/RPGVXAce!"
        }
    }
}

struct GameImporter {
    private static func withSecurityScopedAccess<T>(to url: URL, _ body: () throws -> T) rethrows -> T {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        return try body()
    }

    static func importZip(from sourceURL: URL, gamesDirectory: URL) throws -> GameEntry {
        try withSecurityScopedAccess(to: sourceURL) {
            let fm = FileManager.default
            let baseName = sourceURL.deletingPathExtension().lastPathComponent
            let (id, destFolder) = try makeDestinationFolder(baseName: baseName, in: gamesDirectory)

            do {
                try fm.unzipItem(at: sourceURL, to: destFolder)
            } catch {
                EngineLogger.shared.log("[Importer] Failed to extract \(sourceURL.lastPathComponent): \(error.localizedDescription)")
                cleanupFolder(destFolder)
                throw GameImportError.invalidArchive
            }

            guard let gameRoot = locateGameRoot(inside: destFolder) else {
                if tryInstallRTPPack(from: destFolder, gamesDirectory: gamesDirectory) {
                    EngineLogger.shared.log("[Importer] Installed RTP pack from \(sourceURL.lastPathComponent)")
                    cleanupFolder(destFolder)
                    throw GameImportError.installedAsRTP
                }
                EngineLogger.shared.log("[Importer] No supported game found in \(sourceURL.lastPathComponent)")
                cleanupFolder(destFolder)
                throw GameImportError.indexNotFound
            }

            return makeEntry(id: id, fallbackTitle: baseName, gameRoot: gameRoot, gamesDirectory: gamesDirectory)
        }
    }

    private static func cleanupFolder(_ url: URL) {
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            EngineLogger.shared.log("[Importer] Failed cleaning up \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    static func unwrapRTPDirectory(from folder: URL) -> URL {
        let fm = FileManager.default
        var root = folder
        for _ in 0..<2 {
            let items = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles))?
                .filter { !$0.lastPathComponent.hasPrefix(".") && $0.lastPathComponent != "__MACOSX" } ?? []
            if items.count == 1, let only = items.first,
               (try? only.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true,
               only.lastPathComponent.caseInsensitiveCompare("Graphics") != .orderedSame,
               only.lastPathComponent.caseInsensitiveCompare("Audio") != .orderedSame {
                root = only
            } else {
                break
            }
        }
        return root
    }

    private static func tryInstallRTPPack(from folder: URL, gamesDirectory: URL) -> Bool {
        let fm = FileManager.default
        let root = unwrapRTPDirectory(from: folder)
        let hasGraphics = fm.fileExists(atPath: root.appendingPathComponent("Graphics").path)
        let hasAudio = fm.fileExists(atPath: root.appendingPathComponent("Audio").path)
        let hasData = fm.fileExists(atPath: root.appendingPathComponent("Data").path)
        guard hasGraphics && hasAudio && !hasData else { return false }

        let rtpDest = gamesDirectory.deletingLastPathComponent()
            .appendingPathComponent("RTP", isDirectory: true)
            .appendingPathComponent("RPGVXAce", isDirectory: true)
        do {
            try fm.createDirectory(at: rtpDest.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fm.fileExists(atPath: rtpDest.path) {
                _ = try fm.replaceItemAt(rtpDest, withItemAt: root)
            } else {
                try fm.moveItem(at: root, to: rtpDest)
            }
            return true
        } catch {
            EngineLogger.shared.log("[Importer] RTP install failed: \(error.localizedDescription)")
            return false
        }
    }

    static func scanFolderForGames(gamesDirectory: URL, existingRelativePaths: Set<String>) -> [GameEntry] {
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(
            at: gamesDirectory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var discovered: [GameEntry] = []
        for child in children {
            let name = child.lastPathComponent
            if name == "__MACOSX" || name.hasPrefix("._") { continue }
            let isDir = (try? child.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if !isDir {
                // Handle loose ROMs or Flash .swf dropped directly into PocketRealm -> Games
                let ext = child.pathExtension.lowercased()
                if ext == "swf" {
                    do {
                        let wrapped = try importFlashSWF(from: child, gamesDirectory: gamesDirectory)
                        try fm.removeItem(at: child)
                        discovered.append(wrapped)
                    } catch {
                        EngineLogger.shared.log("[Importer] Failed importing SWF \(name): \(error.localizedDescription)")
                    }
                } else if ext == "zip" {
                    do {
                        let imported = try importZip(from: child, gamesDirectory: gamesDirectory)
                        try fm.removeItem(at: child)
                        discovered.append(imported)
                    } catch GameImportError.installedAsRTP {
                        cleanupFolder(child)
                    } catch {
                        // Ignore non-game or incomplete zip archives during folder scan
                    }
                } else if retroExtensions.contains(ext) {
                    do {
                        let wrapped = try importRetroROM(from: child, gamesDirectory: gamesDirectory)
                        try fm.removeItem(at: child)
                        discovered.append(wrapped)
                    } catch {
                        EngineLogger.shared.log("[Importer] Failed importing ROM \(name): \(error.localizedDescription)")
                    }
                }
                continue
            }
            guard let gameRoot = locateGameRoot(inside: child) else { continue }
            let rel = relativePath(from: gamesDirectory, to: gameRoot)
            if existingRelativePaths.contains(rel) { continue }
            let entry = makeEntry(
                id: UUID(),
                fallbackTitle: child.lastPathComponent,
                gameRoot: gameRoot,
                gamesDirectory: gamesDirectory
            )
            discovered.append(entry)
        }
        return discovered
    }

    static func makeEntry(id: UUID, fallbackTitle: String, gameRoot: URL, gamesDirectory: URL) -> GameEntry {
        let engine = detectEngine(at: gameRoot)
        let title = detectTitle(at: gameRoot) ?? fallbackTitle
        let relRoot = relativePath(from: gamesDirectory, to: gameRoot)
        let coverURL = detectCoverImage(at: gameRoot)
        let coverRel = coverURL.map { relativePath(from: gamesDirectory, to: $0) }

        return GameEntry(
            id: id,
            title: title,
            engine: engine,
            relativeFolderPath: relRoot,
            coverRelativePath: coverRel,
            coverGradientHex: GameEntry.randomPaletteHex(),
            addedAt: Date(),
            lastPlayedAt: nil,
            totalPlaytimeSeconds: 0,
            useCustomConfig: false,
            customConfig: nil
        )
    }

    static func locateGameRoot(inside folder: URL) -> URL? {
        let fm = FileManager.default
        let directIndex = folder.appendingPathComponent("index.html")
        let directHtm = folder.appendingPathComponent("index.htm")
        if fm.fileExists(atPath: directIndex.path) || fm.fileExists(atPath: directHtm.path) {
            return folder
        }

        let wwwIndex = folder.appendingPathComponent("www/index.html")
        let wwwHtm = folder.appendingPathComponent("www/index.htm")
        if fm.fileExists(atPath: wwwIndex.path) || fm.fileExists(atPath: wwwHtm.path) {
            return folder.appendingPathComponent("www")
        }

        // Native RPG Maker XP/VX/VX Ace check
        if isRPGMakerXPFolder(folder) { return folder }

        // Native RPG Maker 2000/2003 (EasyRPG) check
        if isRPGMaker2kFolder(folder) { return folder }

        // Native Ren'Py check
        if isRenPyFolder(folder) { return folder }

        // Direct ROM / ISO folder check (GameCube .rvz, N64, PSP, PS1, GBA/SNES/NES/NDS, Dreamcast)
        if let directFiles = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]),
           directFiles.contains(where: { retroExtensions.contains($0.pathExtension.lowercased()) }) {
            return folder
        }

        if let enumerator = fm.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
            for case let fileURL as URL in enumerator {
                if enumerator.level > 3 {
                    enumerator.skipDescendants()
                    continue
                }
                let lower = fileURL.lastPathComponent.lowercased()
                if lower == "__macosx" {
                    enumerator.skipDescendants()
                    continue
                }
                if fileURL.path.contains("__MACOSX") || lower.hasPrefix("._") {
                    continue
                }
                if lower == "index.html" || lower == "index.htm" {
                    return fileURL.deletingLastPathComponent()
                }
                if lower == "game.ini" && isRPGMakerXPFolder(fileURL.deletingLastPathComponent()) {
                    return fileURL.deletingLastPathComponent()
                }
                if lower == "rpg_rt.ldb" {
                    return fileURL.deletingLastPathComponent()
                }
                if lower == "renpy" {
                    let parent = fileURL.deletingLastPathComponent()
                    if isRenPyFolder(parent) { return parent }
                }
                if retroExtensions.contains(fileURL.pathExtension.lowercased()) {
                    return fileURL.deletingLastPathComponent()
                }
            }
        }
        return nil
    }

    static func isRPGMakerXPFolder(_ url: URL) -> Bool {
        let fm = FileManager.default
        let dataDir = url.appendingPathComponent("Data")
        let lowerData = url.appendingPathComponent("data")
        let targetData = fm.fileExists(atPath: dataDir.path) ? dataDir : lowerData
        if fm.fileExists(atPath: targetData.appendingPathComponent("System.rxdata").path) ||
           fm.fileExists(atPath: targetData.appendingPathComponent("System.rvdata").path) ||
           fm.fileExists(atPath: targetData.appendingPathComponent("System.rvdata2").path) {
            return true
        }
        if let entries = try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: .skipsHiddenFiles),
           entries.contains(where: { $0.lastPathComponent.lowercased() == "game.ini" }),
           entries.contains(where: { rgssArchiveExtensions.contains($0.pathExtension.lowercased()) }) {
            return true
        }
        return false
    }

    static func isRPGMaker2kFolder(_ url: URL) -> Bool {
        let fm = FileManager.default
        return fm.fileExists(atPath: url.appendingPathComponent("RPG_RT.ldb").path) ||
               fm.fileExists(atPath: url.appendingPathComponent("rpg_rt.ldb").path) ||
               fm.fileExists(atPath: url.appendingPathComponent("RPG_RT.lmt").path) ||
               fm.fileExists(atPath: url.appendingPathComponent("rpg_rt.lmt").path)
    }

    static func isRenPyFolder(_ url: URL) -> Bool {
        let fm = FileManager.default
        let hasRenpyDir = fm.fileExists(atPath: url.appendingPathComponent("renpy").path)
        let hasGameDir = fm.fileExists(atPath: url.appendingPathComponent("game").path)
        return hasRenpyDir && hasGameDir
    }

    static let rgssArchiveExtensions: Set<String> = ["rgss3a", "rgss2a", "rgssad"]
    static let psxExtensions: Set<String> = ["chd", "pbp", "m3u", "cue", "iso", "bin"]
    static let dosExtensions: Set<String> = ["dosz"]
    static let pceExtensions: Set<String> = ["pce"]
    static let retroExtensions: Set<String> = ["gba", "gbc", "gb", "sfc", "smc", "nes", "nds", "md", "gen", "smd", "sms", "gg", "dosz", "pce", "chd", "pbp", "m3u", "cue", "iso", "bin"]

    static func detectISOEngine(at url: URL) -> GameEngine {
        return .psx
    }

    static func importRetroROM(from sourceURL: URL, gamesDirectory: URL) throws -> GameEntry {
        try withSecurityScopedAccess(to: sourceURL) {
            let fm = FileManager.default
            let ext = sourceURL.pathExtension.lowercased()
            let isDOS = dosExtensions.contains(ext)
            let isPCE = !isDOS && pceExtensions.contains(ext)
            let isPSX = !isDOS && !isPCE && psxExtensions.contains(ext)
            let engine: GameEngine
            if ext == "iso" {
                engine = detectISOEngine(at: sourceURL)
            } else {
                engine = isDOS ? .dos : (isPCE ? .pce : (isPSX ? .psx : .retro))
            }
            let baseName = sourceURL.deletingPathExtension().lastPathComponent
            let (id, destFolder) = try makeDestinationFolder(baseName: baseName, in: gamesDirectory)

            let romDest = destFolder.appendingPathComponent(sourceURL.lastPathComponent)
            do {
                try fm.copyItem(at: sourceURL, to: romDest)
            } catch {
                cleanupFolder(destFolder)
                throw error
            }
            EngineLogger.shared.log("[Importer] Imported ROM \(sourceURL.lastPathComponent) as \(engine.rawValue)")

            return GameEntry(
                id: id,
                title: baseName,
                engine: engine,
                relativeFolderPath: relativePath(from: gamesDirectory, to: destFolder),
                coverRelativePath: nil,
                coverGradientHex: isPSX ? ["#1D4ED8", "#3B82F6", "#0B1120"] : ["#0284C7", "#1D4ED8", "#0F172A"],
                addedAt: Date(),
                lastPlayedAt: nil,
                totalPlaytimeSeconds: 0,
                useCustomConfig: false,
                customConfig: nil
            )
        }
    }

    static func createM3UPlaylist(from urls: [URL], title: String, gamesDirectory: URL) throws -> GameEntry {
        let sorted = urls.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        guard let first = sorted.first else { throw GameImportError.indexNotFound }
        let fm = FileManager.default
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseTitle = trimmedTitle.isEmpty ? first.deletingPathExtension().lastPathComponent : trimmedTitle
        let (id, destFolder) = try makeDestinationFolder(baseName: baseTitle, in: gamesDirectory)

        var lines: [String] = []
        do {
            for url in sorted {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                let dest = destFolder.appendingPathComponent(url.lastPathComponent)
                if fm.fileExists(atPath: dest.path) { try? fm.removeItem(at: dest) }
                try fm.copyItem(at: url, to: dest)
                lines.append(url.lastPathComponent)
            }

            let m3uURL = destFolder.appendingPathComponent("\(safeSlug(baseTitle)).m3u")
            try lines.joined(separator: "\n").write(to: m3uURL, atomically: true, encoding: .utf8)
            EngineLogger.shared.log("[Importer] Created M3U playlist \(m3uURL.lastPathComponent) (\(lines.count) discs)")
        } catch {
            cleanupFolder(destFolder)
            throw error
        }
        let engine = detectEngine(at: destFolder)

        return GameEntry(
            id: id,
            title: baseTitle,
            engine: engine == .retro ? .psx : engine,
            relativeFolderPath: relativePath(from: gamesDirectory, to: destFolder),
            coverRelativePath: nil,
            coverGradientHex: ["#1D4ED8", "#3B82F6", "#0B1120"],
            addedAt: Date(),
            lastPlayedAt: nil,
            totalPlaytimeSeconds: 0,
            useCustomConfig: false,
            customConfig: nil
        )
    }

    static func importFlashSWF(from sourceURL: URL, gamesDirectory: URL) throws -> GameEntry {
        try withSecurityScopedAccess(to: sourceURL) {
            let fm = FileManager.default
            let baseName = sourceURL.deletingPathExtension().lastPathComponent
            let (id, destFolder) = try makeDestinationFolder(baseName: baseName, in: gamesDirectory)

            do {
                let swfDest = destFolder.appendingPathComponent("game.swf")
                try fm.copyItem(at: sourceURL, to: swfDest)
                EngineLogger.shared.log("[Importer] Imported Flash SWF: \(baseName)")

                let escapedTitle = baseName
                    .replacingOccurrences(of: "&", with: "&amp;")
                    .replacingOccurrences(of: "<", with: "&lt;")
                    .replacingOccurrences(of: ">", with: "&gt;")
                    .replacingOccurrences(of: "\"", with: "&quot;")
                let html = """
        <!DOCTYPE html>
        <html lang="en">
        <head>
          <meta charset="utf-8" />
          <meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no" />
          <title>\(escapedTitle)</title>
          <style>
            html,body{margin:0;padding:0;background:#000;width:100%;height:100%;overflow:hidden;display:flex;align-items:center;justify-content:center}
            ruffle-player{width:100vw;height:100vh;display:block}
          </style>
          <script src="/__ruffle/ruffle.js"></script>
        </head>
        <body>
          <script>
            window.RufflePlayer = window.RufflePlayer || {};
            window.RufflePlayer.config = { publicPath: "/__ruffle/", letterbox: "on", quality: "high" };
            window.addEventListener("load", () => {
              const ruffle = window.RufflePlayer.newest();
              const player = ruffle.createPlayer();
              player.style.width = "100vw";
              player.style.height = "100vh";
              document.body.appendChild(player);
              player.load({ url: "/game.swf", autoplay: "on", backgroundColor: "#000000" });
            });
          </script>
        </body>
        </html>
        """
                try html.write(to: destFolder.appendingPathComponent("index.html"), atomically: true, encoding: .utf8)
            } catch {
                cleanupFolder(destFolder)
                throw error
            }

            return GameEntry(
                id: id,
                title: baseName,
                engine: .flash,
                relativeFolderPath: relativePath(from: gamesDirectory, to: destFolder),
                coverRelativePath: nil,
                coverGradientHex: ["#BE123C", "#7C2D12", "#18181B"],
                addedAt: Date(),
                lastPlayedAt: nil,
                totalPlaytimeSeconds: 0,
                useCustomConfig: false,
                customConfig: nil
            )
        }
    }

    static func detectEngine(at root: URL) -> GameEngine {
        let fm = FileManager.default
        if fm.fileExists(atPath: root.appendingPathComponent("js/rmmz_core.js").path) {
            return .rpgMakerMZ
        }
        if fm.fileExists(atPath: root.appendingPathComponent("js/rpg_core.js").path) {
            return .rpgMakerMV
        }
        if isRPGMakerXPFolder(root) {
            return .rpgMakerXP
        }
        if isRPGMaker2kFolder(root) {
            return .rpgMaker2k
        }
        if isRenPyFolder(root) {
            return .renpy
        }
        if let files = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: .skipsHiddenFiles) {
            if files.contains(where: { dosExtensions.contains($0.pathExtension.lowercased()) }) {
                return .dos
            }
            if files.contains(where: { pceExtensions.contains($0.pathExtension.lowercased()) }) {
                return .pce
            }
            if let isoFile = files.first(where: { $0.pathExtension.lowercased() == "iso" }) {
                return detectISOEngine(at: isoFile)
            }
            if files.contains(where: { psxExtensions.contains($0.pathExtension.lowercased()) }) {
                return .psx
            }
            if files.contains(where: { retroExtensions.contains($0.pathExtension.lowercased()) }) {
                return .retro
            }
        }
        if fm.fileExists(atPath: root.appendingPathComponent("game.swf").path) {
            return .flash
        }
        return .html5
    }

    static func readSystemJSON(at root: URL) -> [String: Any]? {
        let fm = FileManager.default
        let sysLower = root.appendingPathComponent("data/System.json")
        let sysUpper = root.appendingPathComponent("Data/System.json")
        let systemJSON = fm.fileExists(atPath: sysLower.path) ? sysLower : sysUpper
        guard let data = try? Data(contentsOf: systemJSON),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return json
    }

    static func detectTitle(at root: URL) -> String? {
        // RPG Maker MV/MZ System.json
        if let json = readSystemJSON(at: root),
           let title = json["gameTitle"] as? String,
           !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return title.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // RPG Maker XP/VX/VX Ace Game.ini
        let iniUpper = root.appendingPathComponent("Game.ini")
        let iniLower = root.appendingPathComponent("game.ini")
        let gameIni = FileManager.default.fileExists(atPath: iniUpper.path) ? iniUpper : iniLower
        if let iniText = (try? String(contentsOf: gameIni, encoding: .utf8))
            ?? (try? String(contentsOf: gameIni, encoding: .windowsCP1252))
            ?? (try? String(contentsOf: gameIni, encoding: .isoLatin1)) {
            for line in iniText.components(separatedBy: .newlines) {
                let trimmedLine = line.trimmingCharacters(in: .whitespaces)
                if trimmedLine.lowercased().hasPrefix("title=") {
                    let val = String(line.dropFirst(6)).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !val.isEmpty { return val }
                }
            }
        }

        return nil
    }

    private static let coverExtensions = ["png", "webp", "jpg", "jpeg"]
    private static let coverTitleDirectories = ["img/titles1", "Graphics/Titles1", "Graphics/Titles"]

    static func detectCoverImage(at root: URL) -> URL? {
        let fm = FileManager.default

        // 1. Check System.json title1Name (RPG Maker MZ/MV standard title background)
        if let json = readSystemJSON(at: root),
           let titleName = json["title1Name"] as? String,
           !titleName.isEmpty {
            for ext in coverExtensions {
                let candidate = root.appendingPathComponent("img/titles1/\(titleName).\(ext)")
                if fm.fileExists(atPath: candidate.path) {
                    return candidate
                }
            }
        }

        // 2. Fallback: first image inside img/titles1/ or Graphics/Titles1/ or Graphics/Titles/
        for dirRel in coverTitleDirectories {
            let titlesDir = root.appendingPathComponent(dirRel)
            if let files = try? fm.contentsOfDirectory(at: titlesDir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                if let img = files.first(where: { coverExtensions.contains($0.pathExtension.lowercased()) }) {
                    return img
                }
            }
        }

        // 3. Fallback: icon/icon.png
        for rel in ["icon/icon.png", "icon/Icon.png"] {
            let iconURL = root.appendingPathComponent(rel)
            if fm.fileExists(atPath: iconURL.path) {
                return iconURL
            }
        }

        return nil
    }

    static func exportSavesZip(for game: GameEntry, saveDir: URL) throws -> URL {
        let fm = FileManager.default
        guard fm.fileExists(atPath: saveDir.path) else {
            throw GameImportError.indexNotFound
        }
        let tempZip = fm.temporaryDirectory.appendingPathComponent("\(safeSlug(game.title))-\(game.id.uuidString.prefix(6))-saves.zip")
        try? fm.removeItem(at: tempZip)
        try fm.zipItem(at: saveDir, to: tempZip, shouldKeepParent: false)
        EngineLogger.shared.log("[Importer] Exported saves zip for \(game.title)")
        return tempZip
    }

    static func importSavesZip(from zipURL: URL, to saveDir: URL) throws -> Int {
        try withSecurityScopedAccess(to: zipURL) {
            let fm = FileManager.default
            let tempDir = fm.temporaryDirectory.appendingPathComponent("zrpg-restore-\(UUID().uuidString.prefix(6))", isDirectory: true)
            try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
            defer {
                if fm.fileExists(atPath: tempDir.path) {
                    cleanupFolder(tempDir)
                }
            }

            try fm.unzipItem(at: zipURL, to: tempDir)
            try fm.createDirectory(at: saveDir, withIntermediateDirectories: true)

            var restoredCount = 0
            if let enumerator = fm.enumerator(at: tempDir, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
                for case let fileURL as URL in enumerator {
                    if fileURL.pathComponents.contains("__MACOSX") || fileURL.lastPathComponent.hasPrefix("._") { continue }
                    let isDir = (try? fileURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                    if isDir { continue }
                    let dest = saveDir.appendingPathComponent(fileURL.lastPathComponent)
                    try safeReplaceCopy(from: fileURL, to: dest)
                    restoredCount += 1
                }
            }
            EngineLogger.shared.log("[Importer] Restored \(restoredCount) save file(s) from \(zipURL.lastPathComponent)")
            return restoredCount
        }
    }

    static func safeReplaceCopy(from sourceURL: URL, to destinationURL: URL) throws {
        let fm = FileManager.default
        let parent = destinationURL.deletingLastPathComponent()
        try fm.createDirectory(at: parent, withIntermediateDirectories: true)
        let staging = parent.appendingPathComponent(".\(destinationURL.lastPathComponent).tmp-\(UUID().uuidString)")
        do {
            try fm.copyItem(at: sourceURL, to: staging)
            if fm.fileExists(atPath: destinationURL.path) {
                _ = try fm.replaceItemAt(destinationURL, withItemAt: staging)
            } else {
                try fm.moveItem(at: staging, to: destinationURL)
            }
        } catch {
            do {
                try fm.removeItem(at: staging)
            } catch let cleanupErr {
                EngineLogger.shared.log("[Importer] Staging cleanup failed: \(cleanupErr.localizedDescription)")
            }
            throw error
        }
    }

    static func directoryByteSize(at url: URL) -> Int64 {
        let fm = FileManager.default
        var total: Int64 = 0
        if let e = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey], options: [.skipsHiddenFiles]) {
            for case let fileURL as URL in e {
                if let sz = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                    total += Int64(sz)
                }
            }
        }
        return total
    }

    static func relativePath(from base: URL, to target: URL) -> String {
        let basePath = base.standardizedFileURL.path
        let targetPath = target.standardizedFileURL.path
        if targetPath == basePath || targetPath.hasPrefix(basePath + "/") {
            return String(targetPath.dropFirst(basePath.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }
        return target.lastPathComponent
    }

    private static func makeDestinationFolder(baseName: String, in gamesDirectory: URL) throws -> (id: UUID, folder: URL) {
        let fm = FileManager.default
        try fm.createDirectory(at: gamesDirectory, withIntermediateDirectories: true)
        let id = UUID()
        let folder = gamesDirectory.appendingPathComponent("\(safeSlug(baseName))-\(id.uuidString.prefix(6))", isDirectory: true)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        return (id, folder)
    }

    private static func safeSlug(_ value: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let chars = value.unicodeScalars.prefix(64).map { allowed.contains($0) ? Character($0) : "-" }
        let trimmed = String(chars)
        return trimmed.isEmpty ? "game" : trimmed
    }
}
