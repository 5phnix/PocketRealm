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

        let engine = detectEngine(at: gameRoot)
        let title = detectTitle(at: gameRoot) ?? baseName
        let relRoot = relativePath(from: gamesDirectory, to: gameRoot)

        return GameEntry(
            id: id,
            title: title,
            engine: engine,
            relativeFolderPath: relRoot,
            coverGradientHex: GameEntry.randomPaletteHex(),
            addedAt: Date(),
            lastPlayedAt: nil
        )
    }

    static func locateGameRoot(inside folder: URL) -> URL? {
        let fm = FileManager.default
        // Direct match
        let directIndex = folder.appendingPathComponent("index.html")
        if fm.fileExists(atPath: directIndex.path) {
            return folder
        }

        // Common RPG Maker MV structure: <Game>/www/index.html
        let wwwIndex = folder.appendingPathComponent("www/index.html")
        if fm.fileExists(atPath: wwwIndex.path) {
            return folder.appendingPathComponent("www")
        }

        // Search up to 3 directory levels deep
        if let enumerator = fm.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles]) {
            for case let fileURL as URL in enumerator {
                if enumerator.level > 3 {
                    enumerator.skipDescendants()
                    continue
                }
                if fileURL.lastPathComponent.lowercased() == "index.html" {
                    return fileURL.deletingLastPathComponent()
                }
            }
        }
        return nil
    }

    static func detectEngine(at root: URL) -> GameEngine {
        let fm = FileManager.default
        let mzCore = root.appendingPathComponent("js/rmmz_core.js")
        if fm.fileExists(atPath: mzCore.path) {
            return .rpgMakerMZ
        }
        let mvCore = root.appendingPathComponent("js/rpg_core.js")
        if fm.fileExists(atPath: mvCore.path) {
            return .rpgMakerMV
        }
        return .html5
    }

    static func detectTitle(at root: URL) -> String? {
        let systemJSON = root.appendingPathComponent("data/System.json")
        guard let data = try? Data(contentsOf: systemJSON),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let title = json["gameTitle"] as? String,
              !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return title
    }

    private static func relativePath(from base: URL, to target: URL) -> String {
        let basePath = base.standardizedFileURL.path
        let targetPath = target.standardizedFileURL.path
        if targetPath.hasPrefix(basePath) {
            return String(targetPath.dropFirst(basePath.count)).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }
        return target.lastPathComponent
    }

    private static func safeSlug(_ value: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        return value.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }.reduce("") { $0 + String($1) }
    }
}
