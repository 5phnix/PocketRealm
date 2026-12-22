import Foundation

struct AppUpdateInfo: Equatable {
    let version: String
    let releaseURL: URL
}

@MainActor
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()

    @Published var availableUpdate: AppUpdateInfo?
    @Published var dismissed = false

    private let lastCheckKey = "zrpg.updateChecker.lastCheck.v1"
    private let latestAPIURL = URL(string: "https://api.github.com/repos/5phnix/PocketRealm/releases/latest")!

    func checkIfNeeded(force: Bool = false) {
        let now = Date().timeIntervalSince1970
        let last = UserDefaults.standard.double(forKey: lastCheckKey)
        if !force && (now - last) < 86_400 { // once every 24h
            return
        }
        UserDefaults.standard.set(now, forKey: lastCheckKey)

        Task.detached(priority: .utility) {
            do {
                var req = URLRequest(url: self.latestAPIURL)
                req.setValue("PocketRealm-iOS", forHTTPHeaderField: "User-Agent")
                let (data, response) = try await URLSession.shared.data(for: req)
                guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let rawTag = json["tag_name"] as? String,
                      let htmlURLStr = json["html_url"] as? String,
                      let htmlURL = URL(string: htmlURLStr) else {
                    return
                }
                let latestVer = rawTag.trimmingCharacters(in: CharacterSet(charactersIn: "vV "))
                let currentVer = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
                if Self.isNewer(latestVer, than: currentVer) {
                    await MainActor.run {
                        self.availableUpdate = AppUpdateInfo(version: latestVer, releaseURL: htmlURL)
                        self.dismissed = false
                    }
                }
            } catch {
                // Silent failure when offline
            }
        }
    }

    nonisolated static func isNewer(_ candidate: String, than current: String) -> Bool {
        let cParts = candidate.split(separator: ".").compactMap { Int($0) }
        let curParts = current.split(separator: ".").compactMap { Int($0) }
        let count = max(cParts.count, curParts.count)
        for i in 0..<count {
            let a = i < cParts.count ? cParts[i] : 0
            let b = i < curParts.count ? curParts[i] : 0
            if a != b { return a > b }
        }
        return false
    }
}
