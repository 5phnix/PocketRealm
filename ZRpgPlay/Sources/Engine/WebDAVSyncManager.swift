import Foundation

final class WebDAVSyncManager: ObservableObject {
    static let shared = WebDAVSyncManager()

    @Published var serverURL: String {
        didSet { UserDefaults.standard.set(serverURL, forKey: "zrpg.webdav.url") }
    }
    @Published var username: String {
        didSet { UserDefaults.standard.set(username, forKey: "zrpg.webdav.user") }
    }
    @Published var password: String {
        didSet { UserDefaults.standard.set(password, forKey: "zrpg.webdav.pass") }
    }
    @Published var statusText: String = "Not configured"
    @Published var isSyncing: Bool = false

    private init() {
        serverURL = UserDefaults.standard.string(forKey: "zrpg.webdav.url") ?? ""
        username = UserDefaults.standard.string(forKey: "zrpg.webdav.user") ?? ""
        password = UserDefaults.standard.string(forKey: "zrpg.webdav.pass") ?? ""
        if !serverURL.isEmpty {
            statusText = "Ready (\(serverURL))"
        }
    }

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        return df
    }()

    func testConnection() async {
        let alreadySyncing = await MainActor.run { isSyncing }
        guard !alreadySyncing else { return }
        let baseStr = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let baseURL = URL(string: baseStr),
              let scheme = baseURL.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            await MainActor.run { statusText = "Invalid WebDAV URL (use http:// or https://)" }
            return
        }
        await MainActor.run {
            isSyncing = true
            statusText = "Testing WebDAV connection…"
        }
        var req = URLRequest(url: baseURL, timeoutInterval: 10)
        req.httpMethod = "OPTIONS"
        applyAuthHeader(to: &req)
        do {
            let (_, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            await MainActor.run {
                isSyncing = false
                statusText = (200..<400).contains(code)
                    ? "Connected ✓ (HTTP \(code))"
                    : "Server responded HTTP \(code)"
            }
        } catch {
            await MainActor.run {
                isSyncing = false
                statusText = "Connection failed: \(error.localizedDescription)"
            }
        }
    }

    func uploadBackupZip() async {
        let alreadySyncing = await MainActor.run { isSyncing }
        guard !alreadySyncing else { return }
        let baseStr = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let baseURL = URL(string: baseStr),
              let scheme = baseURL.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            await MainActor.run { statusText = "Invalid WebDAV URL (use http:// or https://)" }
            return
        }
        await MainActor.run {
            isSyncing = true
            statusText = "Uploading saves to WebDAV…"
        }
        let fm = FileManager.default
        guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else {
            await MainActor.run { isSyncing = false; statusText = "Missing documents directory" }
            return
        }
        let savesDir = docs.appendingPathComponent("PocketRealm/Saves", isDirectory: true)
        let saveItems = (try? fm.contentsOfDirectory(at: savesDir, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)) ?? []
        guard fm.fileExists(atPath: savesDir.path), !saveItems.isEmpty else {
            await MainActor.run {
                isSyncing = false
                statusText = "No local saves to upload"
            }
            return
        }
        let zipURL = fm.temporaryDirectory.appendingPathComponent("PocketRealm-WebDAV-Saves.zip")
        try? fm.removeItem(at: zipURL)
        defer { try? fm.removeItem(at: zipURL) }
        do {
            try fm.zipItem(at: savesDir, to: zipURL)
            let data = try Data(contentsOf: zipURL)
            let dest = baseURL.appendingPathComponent("PocketRealm-Saves.zip")
            var req = URLRequest(url: dest, timeoutInterval: 30)
            req.httpMethod = "PUT"
            req.httpBody = data
            applyAuthHeader(to: &req)
            let (_, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let stamp = Self.timeFormatter.string(from: Date())
            await MainActor.run {
                isSyncing = false
                statusText = (200..<300).contains(code)
                    ? { EngineLogger.shared.log("[WebDAV] Uploaded saves at \(stamp)"); return "Uploaded at \(stamp) (HTTP \(code))" }()
                    : "WebDAV error HTTP \(code)"
            }
        } catch {
            await MainActor.run {
                isSyncing = false
                statusText = "Upload failed: \(error.localizedDescription)"
            }
        }
    }

    func downloadAndRestoreZip() async {
        let alreadySyncing = await MainActor.run { isSyncing }
        guard !alreadySyncing else { return }
        let baseStr = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let baseURL = URL(string: baseStr),
              let scheme = baseURL.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            await MainActor.run { statusText = "Invalid WebDAV URL (use http:// or https://)" }
            return
        }
        await MainActor.run {
            isSyncing = true
            statusText = "Downloading saves from WebDAV…"
        }
        let fm = FileManager.default
        guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else {
            await MainActor.run { isSyncing = false; statusText = "Missing documents directory" }
            return
        }
        let savesDir = docs.appendingPathComponent("PocketRealm/Saves", isDirectory: true)
        let zipURL = fm.temporaryDirectory.appendingPathComponent("PocketRealm-WebDAV-Download.zip")
        try? fm.removeItem(at: zipURL)
        defer { try? fm.removeItem(at: zipURL) }
        do {
            var req = URLRequest(url: baseURL.appendingPathComponent("PocketRealm-Saves.zip"), timeoutInterval: 30)
            req.httpMethod = "GET"
            applyAuthHeader(to: &req)
            let (data, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(code), !data.isEmpty else {
                await MainActor.run {
                    isSyncing = false
                    statusText = "Download failed (HTTP \(code))"
                }
                return
            }
            try data.write(to: zipURL)
            try fm.createDirectory(at: savesDir, withIntermediateDirectories: true)
            let tmpExtract = fm.temporaryDirectory.appendingPathComponent("PocketRealm-WebDAV-Out", isDirectory: true)
            try? fm.removeItem(at: tmpExtract)
            defer { try? fm.removeItem(at: tmpExtract) }
            try fm.unzipItem(at: zipURL, to: tmpExtract)
            let srcRoot = fm.fileExists(atPath: tmpExtract.appendingPathComponent("Saves").path)
                ? tmpExtract.appendingPathComponent("Saves")
                : tmpExtract
            if let items = try? fm.contentsOfDirectory(at: srcRoot, includingPropertiesForKeys: nil, options: .skipsHiddenFiles) {
                for item in items {
                    let dest = savesDir.appendingPathComponent(item.lastPathComponent)
                    let staging = savesDir.appendingPathComponent(".\(item.lastPathComponent).tmp-\(UUID().uuidString)")
                    do {
                        try fm.copyItem(at: item, to: staging)
                        if fm.fileExists(atPath: dest.path) {
                            _ = try fm.replaceItemAt(dest, withItemAt: staging)
                        } else {
                            try fm.moveItem(at: staging, to: dest)
                        }
                    } catch {
                        try? fm.removeItem(at: staging)
                        throw error
                    }
                }
            }
            await MainActor.run {
                isSyncing = false
                statusText = "Restored saves from WebDAV!"
                EngineLogger.shared.log("[WebDAV] Restored saves archive")
            }
        } catch {
            await MainActor.run {
                isSyncing = false
                statusText = "Restore failed: \(error.localizedDescription)"
            }
        }
    }

    private func applyAuthHeader(to req: inout URLRequest) {
        req.setValue("PocketRealm-iOS", forHTTPHeaderField: "User-Agent")
        guard !username.isEmpty else { return }
        let creds = "\(username):\(password)".data(using: .utf8)?.base64EncodedString() ?? ""
        req.setValue("Basic \(creds)", forHTTPHeaderField: "Authorization")
    }
}
