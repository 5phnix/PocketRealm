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

    func uploadBackupZip() async {
        let baseStr = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let baseURL = URL(string: baseStr) else {
            await MainActor.run { statusText = "Invalid WebDAV URL" }
            return
        }
        await MainActor.run {
            isSyncing = true
            statusText = "Uploading saves to WebDAV…"
        }
        let fm = FileManager.default
        let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first!
        let savesDir = docs.appendingPathComponent("PocketRealm/Saves", isDirectory: true)
        let zipURL = fm.temporaryDirectory.appendingPathComponent("PocketRealm-WebDAV-Saves.zip")
        try? fm.removeItem(at: zipURL)
        do {
            if fm.fileExists(atPath: savesDir.path) {
                try fm.zipItem(at: savesDir, to: zipURL)
            }
            let data = (try? Data(contentsOf: zipURL)) ?? Data()
            let dest = baseURL.appendingPathComponent("PocketRealm-Saves.zip")
            var req = URLRequest(url: dest)
            req.httpMethod = "PUT"
            req.httpBody = data
            if !username.isEmpty {
                let creds = "\(username):\(password)".data(using: .utf8)?.base64EncodedString() ?? ""
                req.setValue("Basic \(creds)", forHTTPHeaderField: "Authorization")
            }
            let (_, resp) = try await URLSession.shared.data(for: req)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            await MainActor.run {
                isSyncing = false
                statusText = (200..<300).contains(code)
                    ? "Uploaded PocketRealm-Saves.zip (HTTP \(code))"
                    : "WebDAV error HTTP \(code)"
            }
        } catch {
            await MainActor.run {
                isSyncing = false
                statusText = "Upload failed: \(error.localizedDescription)"
            }
        }
    }
}
