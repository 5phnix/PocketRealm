import Foundation

final class CloudSyncManager: ObservableObject, @unchecked Sendable {
    static let shared = CloudSyncManager()

    @Published var isICloudAvailable: Bool = false
    @Published var lastSyncStatus: String = "Not synced yet"
    @Published var isSyncing: Bool = false

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        return df
    }()

    private init() {
        checkAvailability()
    }

    func checkAvailability() {
        let available = FileManager.default.ubiquityIdentityToken != nil
        if Thread.isMainThread {
            isICloudAvailable = available
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.isICloudAvailable = available
            }
        }
    }

    /// Mirrors `Documents/PocketRealm/Saves` with iCloud Drive (or local `PocketRealm/CloudMirror` if sideloaded without iCloud entitlement).
    func syncNow() {
        guard !isSyncing else { return }
        isSyncing = true
        lastSyncStatus = "Syncing saves…"

        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self else { return }
            let fm = FileManager.default
            guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else {
                DispatchQueue.main.async { [weak self] in
                    self?.isSyncing = false
                    self?.lastSyncStatus = "Sync failed: missing documents directory"
                }
                return
            }
            let localSaves = docs.appendingPathComponent("PocketRealm/Saves", isDirectory: true)
            do {
                try fm.createDirectory(at: localSaves, withIntermediateDirectories: true)
            } catch {
                EngineLogger.shared.log("[CloudSync] Failed to create local Saves directory: \(error.localizedDescription)")
            }

            let cloudRoot: URL
            let usedICloud: Bool
            if let ubiquity = fm.url(forUbiquityContainerIdentifier: nil)?.appendingPathComponent("Documents/PocketRealmSaves", isDirectory: true) {
                cloudRoot = ubiquity
                usedICloud = true
            } else {
                cloudRoot = docs.appendingPathComponent("PocketRealm/CloudMirror", isDirectory: true)
                usedICloud = false
            }

            do {
                try fm.createDirectory(at: cloudRoot, withIntermediateDirectories: true)
            } catch {
                EngineLogger.shared.log("[CloudSync] Failed to create cloud sync directory: \(error.localizedDescription)")
            }
            var syncedCount = 0
            syncedCount += Self.mirrorNewerItems(from: localSaves, to: cloudRoot, using: fm)
            syncedCount += Self.mirrorNewerItems(from: cloudRoot, to: localSaves, using: fm)

            let stamp = Self.timeFormatter.string(from: Date())
            let msg = usedICloud
                ? "iCloud Drive synced at \(stamp) (\(syncedCount) updated)"
                : "Local Mirror synced at \(stamp) (\(syncedCount) updated • iCloud needs paid dev entitlement)"

            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.isSyncing = false
                self.lastSyncStatus = msg
                EngineLogger.shared.log("[CloudSync] \(msg)")
            }
        }
    }

    private static func mirrorNewerItems(from sourceDir: URL, to destDir: URL, using fm: FileManager) -> Int {
        guard let items = try? fm.contentsOfDirectory(
            at: sourceDir,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: .skipsHiddenFiles
        ) else {
            return 0
        }
        var count = 0
        for item in items where !item.lastPathComponent.contains(".tmp-") {
            let dest = destDir.appendingPathComponent(item.lastPathComponent)
            let srcDate = (try? item.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let destDate = (try? dest.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            if !fm.fileExists(atPath: dest.path) || srcDate > destDate {
                if safeReplaceCopy(from: item, to: dest, using: fm) {
                    count += 1
                }
            }
        }
        return count
    }

    private static func safeReplaceCopy(from src: URL, to dest: URL, using fm: FileManager) -> Bool {
        do {
            try GameImporter.safeReplaceCopy(from: src, to: dest)
            return true
        } catch {
            EngineLogger.shared.log("[CloudSync] Copy failed for \(dest.lastPathComponent): \(error.localizedDescription)")
            return false
        }
    }
}
