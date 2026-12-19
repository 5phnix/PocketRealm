import Foundation
import SwiftUI

@MainActor
final class AppStore: ObservableObject {
    @Published var games: [GameEntry] = []
    @Published var controlConfig: ControlConfig = ControlConfig() {
        didSet { saveControlConfig() }
    }
    @Published var activeGame: GameEntry?
    @Published var isImporting: Bool = false
    @Published var importError: String?

    private let gamesKey = "zrpg.games.v1"
    private let configKey = "zrpg.controlConfig.v1"

    var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    var gamesDirectory: URL {
        documentsDirectory.appendingPathComponent("Games", isDirectory: true)
    }

    var savesDirectory: URL {
        documentsDirectory.appendingPathComponent("Saves", isDirectory: true)
    }

    init() {
        ensureDirectories()
        loadState()
    }

    private func ensureDirectories() {
        let fm = FileManager.default
        try? fm.createDirectory(at: gamesDirectory, withIntermediateDirectories: true)
        try? fm.createDirectory(at: savesDirectory, withIntermediateDirectories: true)
    }

    func gameRootURL(for game: GameEntry) -> URL {
        gamesDirectory.appendingPathComponent(game.relativeFolderPath, isDirectory: true)
    }

    func saveRootURL(for game: GameEntry) -> URL {
        savesDirectory.appendingPathComponent(game.id.uuidString, isDirectory: true)
    }

    var featuredGame: GameEntry? {
        games.sorted {
            ($0.lastPlayedAt ?? $0.addedAt) > ($1.lastPlayedAt ?? $1.addedAt)
        }.first
    }

    var recentlyPlayed: [GameEntry] {
        games.sorted {
            ($0.lastPlayedAt ?? $0.addedAt) > ($1.lastPlayedAt ?? $1.addedAt)
        }
    }

    func launch(_ game: GameEntry) {
        if let idx = games.firstIndex(where: { $0.id == game.id }) {
            games[idx].lastPlayedAt = Date()
            saveGames()
            activeGame = games[idx]
        } else {
            activeGame = game
        }
        AppDelegate.applyOrientation(controlConfig.orientationMode)
    }

    func closeActiveGame() {
        activeGame = nil
        AppDelegate.applyOrientation(.auto)
    }

    func importGameArchive(from url: URL) {
        isImporting = true
        importError = nil
        let targetDir = gamesDirectory

        Task.detached(priority: .userInitiated) {
            do {
                let entry = try GameImporter.importZip(from: url, gamesDirectory: targetDir)
                await MainActor.run {
                    self.games.insert(entry, at: 0)
                    self.saveGames()
                    self.isImporting = false
                }
            } catch {
                await MainActor.run {
                    self.importError = error.localizedDescription
                    self.isImporting = false
                }
            }
        }
    }

    func deleteGame(_ game: GameEntry) {
        let root = gameRootURL(for: game)
        // If imported inside a wrapper folder under Games/, remove top-level wrapper folder
        let topComponent = game.relativeFolderPath.split(separator: "/").first.map(String.init)
        if let topComponent {
            let topURL = gamesDirectory.appendingPathComponent(topComponent, isDirectory: true)
            try? FileManager.default.removeItem(at: topURL)
        } else {
            try? FileManager.default.removeItem(at: root)
        }
        try? FileManager.default.removeItem(at: saveRootURL(for: game))
        games.removeAll { $0.id == game.id }
        saveGames()
    }

    func saveFiles(for game: GameEntry) -> [URL] {
        let dir = saveRootURL(for: game)
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey])) ?? []
        return files.filter { !$0.hasDirectoryPath }.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    func deleteSaveFile(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
        objectWillChange.send()
    }

    private func loadState() {
        if let data = UserDefaults.standard.data(forKey: gamesKey),
           let decoded = try? JSONDecoder().decode([GameEntry].self, from: data) {
            games = decoded
        }
        if let data = UserDefaults.standard.data(forKey: configKey),
           let decoded = try? JSONDecoder().decode(ControlConfig.self, from: data) {
            controlConfig = decoded
        }
    }

    private func saveGames() {
        if let data = try? JSONEncoder().encode(games) {
            UserDefaults.standard.set(data, forKey: gamesKey)
        }
    }

    private func saveControlConfig() {
        if let data = try? JSONEncoder().encode(controlConfig) {
            UserDefaults.standard.set(data, forKey: configKey)
        }
    }
}
