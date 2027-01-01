import Foundation

final class CloudSyncManager: ObservableObject {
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
            try? fm.createDirectory(at: localSaves, withIntermediateDirectories: true)

            let cloudRoot: URL
            let usedICloud: Bool
            if let ubiquity = fm.url(forUbiquityContainerIdentifier: nil)?.appendingPathComponent("Documents/PocketRealmSaves", isDirectory: true) {
                cloudRoot = ubiquity
                usedICloud = true
            } else {
                cloudRoot = docs.appendingPathComponent("PocketRealm/CloudMirror", isDirectory: true)
                usedICloud = false
            }

            try? fm.createDirectory(at: cloudRoot, withIntermediateDirectories: true)
            var syncedCount = 0

            if let localItems = try? fm.contentsOfDirectory(at: localSaves, includingPropertiesForKeys: [.contentModificationDateKey], options: .skipsHiddenFiles) {
                for item in localItems where !item.lastPathComponent.contains(".tmp-") {
                    let dest = cloudRoot.appendingPathComponent(item.lastPathComponent)
                    let localDate = (try? item.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    let destDate = (try? dest.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    if !fm.fileExists(atPath: dest.path) || localDate > destDate {
                        if Self.safeReplaceCopy(from: item, to: dest, using: fm) {
                            syncedCount += 1
                        }
                    }
                }
            }

            if let cloudItems = try? fm.contentsOfDirectory(at: cloudRoot, includingPropertiesForKeys: [.contentModificationDateKey], options: .skipsHiddenFiles) {
                for item in cloudItems where !item.lastPathComponent.contains(".tmp-") {
                    let dest = localSaves.appendingPathComponent(item.lastPathComponent)
                    let cloudDate = (try? item.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    let destDate = (try? dest.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                    if !fm.fileExists(atPath: dest.path) || cloudDate > destDate {
                        if Self.safeReplaceCopy(from: item, to: dest, using: fm) {
                            syncedCount += 1
                        }
                    }
                }
            }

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

    private static func safeReplaceCopy(from src: URL, to dest: URL, using fm: FileManager) -> Bool {
        let staging = dest.deletingLastPathComponent().appendingPathComponent(".\(dest.lastPathComponent).tmp-\(UUID().uuidString)")
        do {
            try fm.copyItem(at: src, to: staging)
            if fm.fileExists(atPath: dest.path) {
                _ = try fm.replaceItemAt(dest, withItemAt: staging)
            } else {
                try fm.moveItem(at: staging, to: dest)
            }
            return true
        } catch {
            try? fm.removeItem(at: staging)
            EngineLogger.shared.log("[CloudSync] Copy failed for \(dest.lastPathComponent): \(error.localizedDescription)")
            return false
        }
    }
}
