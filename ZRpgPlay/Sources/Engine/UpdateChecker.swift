import Foundation

struct AppUpdateInfo: Equatable, Sendable {
    let version: String
    let releaseURL: URL
}

@MainActor
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()

    @Published var availableUpdate: AppUpdateInfo?
    @Published var dismissed = false
    @Published var checkStatusMessage: String?
    private var isChecking = false

    private let lastCheckKey = "zrpg.updateChecker.lastCheck.v1"
    private let latestAPIURL = URL(string: "https://api.github.com/repos/5phnix/PocketRealm/releases/latest")!

    func checkIfNeeded(force: Bool = false) {
        guard !isChecking else { return }
        let now = Date().timeIntervalSince1970
        let last = UserDefaults.standard.double(forKey: lastCheckKey)
        if !force && (now - last) < 86_400 { // once every 24h
            return
        }
        isChecking = true
        if force {
            checkStatusMessage = "Checking GitHub Releases…"
        }

        let apiURL = latestAPIURL
        let key = lastCheckKey
        Task.detached(priority: .utility) { [weak self] in
            defer {
                Task { @MainActor [weak self] in
                    self?.isChecking = false
                }
            }
            do {
                var req = URLRequest(url: apiURL, timeoutInterval: 10)
                req.setValue("PocketRealm-iOS", forHTTPHeaderField: "User-Agent")
                req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
                let (data, response) = try await URLSession.shared.data(for: req)
                guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let rawTag = json["tag_name"] as? String,
                      let htmlURLStr = json["html_url"] as? String,
                      let htmlURL = URL(string: htmlURLStr) else {
                    if force {
                        await MainActor.run { [weak self] in self?.checkStatusMessage = "Could not reach GitHub Releases" }
                    }
                    return
                }
                UserDefaults.standard.set(now, forKey: key)
                let latestVer = rawTag.trimmingCharacters(in: CharacterSet(charactersIn: "vV "))
                guard !latestVer.isEmpty else { return }
                let currentVer = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
                if Self.isNewer(latestVer, than: currentVer) {
                    await MainActor.run { [weak self] in
                        self?.availableUpdate = AppUpdateInfo(version: latestVer, releaseURL: htmlURL)
                        self?.dismissed = false
                        self?.checkStatusMessage = "v\(latestVer) available — see Library banner!"
                        EngineLogger.shared.log("[Updater] New version available: v\(latestVer)")
                    }
                } else if force {
                    await MainActor.run { [weak self] in
                        self?.checkStatusMessage = "You're up to date (v\(currentVer)) ✓"
                    }
                }
            } catch {
                EngineLogger.shared.log("[Updater] Check failed: \(error.localizedDescription)")
                if force {
                    await MainActor.run { [weak self] in self?.checkStatusMessage = "Offline — check failed" }
                }
            }
        }
    }

    nonisolated static func isNewer(_ candidate: String, than current: String) -> Bool {
        let trimmedCandidate = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedCurrent = current.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanCandidate = trimmedCandidate.split(separator: "-").first.map(String.init) ?? trimmedCandidate
        let cParts = cleanCandidate.split(separator: ".").compactMap { Int($0) }
        guard !cParts.isEmpty else { return false }
        let cleanCurrent = trimmedCurrent.split(separator: "-").first.map(String.init) ?? trimmedCurrent
        let curParts = cleanCurrent.split(separator: ".").compactMap { Int($0) }
        let count = max(cParts.count, curParts.count)
        for i in 0..<count {
            let a = i < cParts.count ? cParts[i] : 0
            let b = i < curParts.count ? curParts[i] : 0
            if a != b { return a > b }
        }
        return false
    }
}
