import Foundation
import ZIPFoundation

enum GameImportError: LocalizedError {
    case invalidArchive
    case indexNotFound

    var errorDescription: String? {
        switch self {
        case .invalidArchive:
            return "Could not extract the selected .zip archive."
        case .indexNotFound:
            return "No RPG Maker MV/MZ or HTML5 index.html found inside this archive."
        }
    }
}

struct GameImporter {
    static func importZip(from sourceURL: URL, gamesDirectory: URL) throws -> GameEntry {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let fm = FileManager.default
        try fm.createDirectory(at: gamesDirectory, withIntermediateDirectories: true)

        let id = UUID()
        let baseName = sourceURL.deletingPathExtension().lastPathComponent
        let destFolder = gamesDirectory.appendingPathComponent("\(safeSlug(baseName))-\(id.uuidString.prefix(6))")
        try fm.createDirectory(at: destFolder, withIntermediateDirectories: true)

        do {
            try fm.unzipItem(at: sourceURL, to: destFolder)
        } catch {
            try? fm.removeItem(at: destFolder)
            throw GameImportError.invalidArchive
        }

        guard let gameRoot = locateGameRoot(inside: destFolder) else {
            try? fm.removeItem(at: destFolder)
            throw GameImportError.indexNotFound
        }

        return makeEntry(id: id, fallbackTitle: baseName, gameRoot: gameRoot, gamesDirectory: gamesDirectory)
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
            let isDir = (try? child.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if !isDir {
                // Handle loose ROMs or Flash .swf dropped directly into PocketRealm -> Games
                let ext = child.pathExtension.lowercased()
                if ext == "swf" {
                    if let wrapped = try? importFlashSWF(from: child, gamesDirectory: gamesDirectory) {
                        try? fm.removeItem(at: child)
                        discovered.append(wrapped)
                    }
                } else if retroExtensions.contains(ext) {
                    if let wrapped = try? importRetroROM(from: child, gamesDirectory: gamesDirectory) {
                        try? fm.removeItem(at: child)
                        discovered.append(wrapped)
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
        if fm.fileExists(atPath: directIndex.path) {
            return folder
        }

        let wwwIndex = folder.appendingPathComponent("www/index.html")
        if fm.fileExists(atPath: wwwIndex.path) {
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
                if lower == "index.html" {
                    return fileURL.deletingLastPathComponent()
                }
                if lower == "game.ini" && isRPGMakerXPFolder(fileURL.deletingLastPathComponent()) {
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
        if fm.fileExists(atPath: url.appendingPathComponent("Game.ini").path),
           fm.fileExists(atPath: url.appendingPathComponent("Game.rgss3a").path) ||
           fm.fileExists(atPath: url.appendingPathComponent("Game.rgss2a").path) ||
           fm.fileExists(atPath: url.appendingPathComponent("Game.rgssad").path) {
            return true
        }
        return false
    }

    static func isRPGMaker2kFolder(_ url: URL) -> Bool {
        let fm = FileManager.default
        return fm.fileExists(atPath: url.appendingPathComponent("RPG_RT.ldb").path) ||
               fm.fileExists(atPath: url.appendingPathComponent("RPG_RT.lmt").path)
    }

    static func isRenPyFolder(_ url: URL) -> Bool {
        let fm = FileManager.default
        let hasRenpyDir = fm.fileExists(atPath: url.appendingPathComponent("renpy").path)
        let hasGameDir = fm.fileExists(atPath: url.appendingPathComponent("game").path)
        return hasRenpyDir && hasGameDir
    }

    static let psxExtensions: Set<String> = ["chd", "pbp", "m3u", "cue", "iso", "bin"]
    static let gamecubeExtensions: Set<String> = ["rvz", "gcm", "ciso", "gcz"]
    static let wiiExtensions: Set<String> = ["wbfs", "wad"]
    static let n64Extensions: Set<String> = ["n64", "z64", "v64"]
    static let pspExtensions: Set<String> = ["cso"]
    static let dreamcastExtensions: Set<String> = ["cdi", "gdi"]
    static let n3dsExtensions: Set<String> = ["3ds", "cci"]
    static let dosExtensions: Set<String> = ["dosz"]
    static let pceExtensions: Set<String> = ["pce"]
    static let vitaExtensions: Set<String> = ["vpk"]
    static let retroExtensions: Set<String> = ["gba", "gbc", "gb", "sfc", "smc", "nes", "nds", "md", "gen", "smd", "sms", "gg", "n64", "z64", "v64", "cso", "cdi", "gdi", "wbfs", "wad", "3ds", "cci", "dosz", "pce", "vpk", "rvz", "gcm", "ciso", "gcz", "chd", "pbp", "m3u", "cue", "iso", "bin"]

    static func detectISOEngine(at url: URL) -> GameEngine {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return .psx }
        defer { try? handle.close() }
        let header = (try? handle.read(upToCount: 65536)) ?? Data()
        if header.count >= 0x20 {
            // GameCube disc magic at 0x001C: 0xC2339F3D
            if header[0x1C] == 0xC2 && header[0x1D] == 0x33 && header[0x1E] == 0x9F && header[0x1F] == 0x3D {
                return .gamecube
            }
            // Wii disc magic at 0x0018: 0x5D1C9EA3
            if header[0x18] == 0x5D && header[0x19] == 0x1C && header[0x1A] == 0x9E && header[0x1B] == 0xA3 {
                return .wii
            }
        }
        if let text = String(data: header, encoding: .ascii) {
            if text.contains("PSP GAME") || text.contains("PSP_GAME") || text.contains("UMD_DATA") {
                return .psp
            }
            if text.contains("BOOT2") || text.contains("cdrom0:\\") {
                return .ps2
            }
            if text.contains("SEGA SEGAKATANA") || text.contains("SEGA DREAMCAST") {
                return .dreamcast
            }
        }
        return .psx
    }

    static func importRetroROM(from sourceURL: URL, gamesDirectory: URL) throws -> GameEntry {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let fm = FileManager.default
        try fm.createDirectory(at: gamesDirectory, withIntermediateDirectories: true)

        let id = UUID()
        let ext = sourceURL.pathExtension.lowercased()
        let isGameCube = gamecubeExtensions.contains(ext)
        let isWii = !isGameCube && wiiExtensions.contains(ext)
        let isN64 = !isGameCube && !isWii && n64Extensions.contains(ext)
        let isPSP = !isGameCube && !isWii && !isN64 && pspExtensions.contains(ext)
        let isDreamcast = !isGameCube && !isWii && !isN64 && !isPSP && dreamcastExtensions.contains(ext)
        let is3DS = !isGameCube && !isWii && !isN64 && !isPSP && !isDreamcast && n3dsExtensions.contains(ext)
        let isDOS = !isGameCube && !isWii && !isN64 && !isPSP && !isDreamcast && !is3DS && dosExtensions.contains(ext)
        let isPCE = !isGameCube && !isWii && !isN64 && !isPSP && !isDreamcast && !is3DS && !isDOS && pceExtensions.contains(ext)
        let isVita = !isGameCube && !isWii && !isN64 && !isPSP && !isDreamcast && !is3DS && !isDOS && !isPCE && vitaExtensions.contains(ext)
        let isPSX = !isGameCube && !isWii && !isN64 && !isPSP && !isDreamcast && !is3DS && !isDOS && !isPCE && !isVita && psxExtensions.contains(ext)
        let engine: GameEngine
        if ext == "iso" {
            engine = detectISOEngine(at: sourceURL)
        } else {
            engine = isGameCube ? .gamecube : (isWii ? .wii : (isN64 ? .n64 : (isPSP ? .psp : (isDreamcast ? .dreamcast : (is3DS ? .n3ds : (isDOS ? .dos : (isPCE ? .pce : (isVita ? .vita : (isPSX ? .psx : .retro)))))))))
        }
        let baseName = sourceURL.deletingPathExtension().lastPathComponent
        let destFolder = gamesDirectory.appendingPathComponent("\(safeSlug(baseName))-\(id.uuidString.prefix(6))", isDirectory: true)
        try fm.createDirectory(at: destFolder, withIntermediateDirectories: true)

        let romDest = destFolder.appendingPathComponent(sourceURL.lastPathComponent)
        try fm.copyItem(at: sourceURL, to: romDest)

        return GameEntry(
            id: id,
            title: baseName,
            engine: engine,
            relativeFolderPath: relativePath(from: gamesDirectory, to: destFolder),
            coverRelativePath: nil,
            coverGradientHex: isGameCube ? ["#4338CA", "#6D28D9", "#0F172A"] : (isPSX ? ["#1D4ED8", "#3B82F6", "#0B1120"] : ["#0284C7", "#1D4ED8", "#0F172A"]),
            addedAt: Date(),
            lastPlayedAt: nil,
            totalPlaytimeSeconds: 0,
            useCustomConfig: false,
            customConfig: nil
        )
    }

    static func createM3UPlaylist(from urls: [URL], title: String, gamesDirectory: URL) throws -> GameEntry {
        let sorted = urls.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        guard let first = sorted.first else { throw GameImportError.indexNotFound }
        let fm = FileManager.default
        try fm.createDirectory(at: gamesDirectory, withIntermediateDirectories: true)

        let id = UUID()
        let baseTitle = title.isEmpty ? first.deletingPathExtension().lastPathComponent : title
        let destFolder = gamesDirectory.appendingPathComponent("\(safeSlug(baseTitle))-\(id.uuidString.prefix(6))", isDirectory: true)
        try fm.createDirectory(at: destFolder, withIntermediateDirectories: true)

        var lines: [String] = []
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
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let fm = FileManager.default
        try fm.createDirectory(at: gamesDirectory, withIntermediateDirectories: true)

        let id = UUID()
        let baseName = sourceURL.deletingPathExtension().lastPathComponent
        let destFolder = gamesDirectory.appendingPathComponent("\(safeSlug(baseName))-\(id.uuidString.prefix(6))", isDirectory: true)
        try fm.createDirectory(at: destFolder, withIntermediateDirectories: true)

        let swfDest = destFolder.appendingPathComponent("game.swf")
        try fm.copyItem(at: sourceURL, to: swfDest)

        let html = """
        <!DOCTYPE html>
        <html lang="en">
        <head>
          <meta charset="utf-8" />
          <meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no" />
          <title>\(baseName)</title>
          <style>
            html,body{margin:0;padding:0;background:#000;width:100%;height:100%;overflow:hidden;display:flex;align-items:center;justify-content:center}
            ruffle-player{width:100vw;height:100vh;display:block}
          </style>
          <script src="/__ruffle/ruffle.js"></script>
        </head>
        <body>
          <script>
            window.RufflePlayer = window.RufflePlayer || {};
            window.RufflePlayer.config = { publicPath: "/__ruffle/" };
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
        if let files = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) {
            if files.contains(where: { gamecubeExtensions.contains($0.pathExtension.lowercased()) }) {
                return .gamecube
            }
            if files.contains(where: { wiiExtensions.contains($0.pathExtension.lowercased()) }) {
                return .wii
            }
            if files.contains(where: { n64Extensions.contains($0.pathExtension.lowercased()) }) {
                return .n64
            }
            if files.contains(where: { pspExtensions.contains($0.pathExtension.lowercased()) }) {
                return .psp
            }
            if files.contains(where: { dreamcastExtensions.contains($0.pathExtension.lowercased()) }) {
                return .dreamcast
            }
            if files.contains(where: { n3dsExtensions.contains($0.pathExtension.lowercased()) }) {
                return .n3ds
            }
            if files.contains(where: { dosExtensions.contains($0.pathExtension.lowercased()) }) {
                return .dos
            }
            if files.contains(where: { pceExtensions.contains($0.pathExtension.lowercased()) }) {
                return .pce
            }
            if files.contains(where: { vitaExtensions.contains($0.pathExtension.lowercased()) }) {
                return .vita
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

    static func detectTitle(at root: URL) -> String? {
        // RPG Maker MV/MZ System.json
        let systemJSON = root.appendingPathComponent("data/System.json")
        if let data = try? Data(contentsOf: systemJSON),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let title = json["gameTitle"] as? String,
           !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return title
        }

        // RPG Maker XP/VX/VX Ace Game.ini
        let gameIni = root.appendingPathComponent("Game.ini")
        if let iniText = try? String(contentsOf: gameIni, encoding: .utf8) {
            for line in iniText.components(separatedBy: .newlines) {
                if line.lowercased().hasPrefix("title=") {
                    let val = String(line.dropFirst(6)).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !val.isEmpty { return val }
                }
            }
        }

        return nil
    }

    static func detectCoverImage(at root: URL) -> URL? {
        let fm = FileManager.default
        let exts = ["png", "webp", "jpg", "jpeg"]

        // 1. Check System.json title1Name (RPG Maker MZ/MV standard title background)
        let systemJSON = root.appendingPathComponent("data/System.json")
        if let data = try? Data(contentsOf: systemJSON),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let titleName = json["title1Name"] as? String,
           !titleName.isEmpty {
            for ext in exts {
                let candidate = root.appendingPathComponent("img/titles1/\(titleName).\(ext)")
                if fm.fileExists(atPath: candidate.path) {
                    return candidate
                }
            }
        }

        // 2. Fallback: first image inside img/titles1/
        let titlesDir = root.appendingPathComponent("img/titles1")
        if let files = try? fm.contentsOfDirectory(at: titlesDir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
            if let img = files.first(where: { exts.contains($0.pathExtension.lowercased()) }) {
                return img
            }
        }

        // 3. Fallback: icon/icon.png
        let iconURL = root.appendingPathComponent("icon/icon.png")
        if fm.fileExists(atPath: iconURL.path) {
            return iconURL
        }

        return nil
    }

    static func exportSavesZip(for game: GameEntry, saveDir: URL) throws -> URL {
        let fm = FileManager.default
        let tempZip = fm.temporaryDirectory.appendingPathComponent("\(safeSlug(game.title))-saves.zip")
        try? fm.removeItem(at: tempZip)
        try fm.zipItem(at: saveDir, to: tempZip, shouldKeepParent: false)
        return tempZip
    }

    static func importSavesZip(from zipURL: URL, to saveDir: URL) throws -> Int {
        let accessed = zipURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { zipURL.stopAccessingSecurityScopedResource() }
        }

        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory.appendingPathComponent("zrpg-restore-\(UUID().uuidString.prefix(6))", isDirectory: true)
        try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        try fm.unzipItem(at: zipURL, to: tempDir)
        try fm.createDirectory(at: saveDir, withIntermediateDirectories: true)

        var restoredCount = 0
        if let enumerator = fm.enumerator(at: tempDir, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
            for case let fileURL as URL in enumerator {
                let isDir = (try? fileURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir { continue }
                let dest = saveDir.appendingPathComponent(fileURL.lastPathComponent)
                try? fm.removeItem(at: dest)
                try fm.copyItem(at: fileURL, to: dest)
                restoredCount += 1
            }
        }
        return restoredCount
    }

    static func relativePath(from base: URL, to target: URL) -> String {
        let basePath = base.standardizedFileURL.path
        let targetPath = target.standardizedFileURL.path
        if targetPath.hasPrefix(basePath) {
            return String(targetPath.dropFirst(basePath.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }
        return target.lastPathComponent
    }

    private static func safeSlug(_ value: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let slug = value.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }.reduce("") { $0 + String($1) }
        return slug.isEmpty ? "game" : slug
    }
}
