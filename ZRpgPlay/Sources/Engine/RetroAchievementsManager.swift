import Foundation

struct RAUserProfile: Codable {
    let User: String?
    let TotalPoints: Int?
    let TotalTruePoints: Int?
    let Motto: String?
}

final class RetroAchievementsManager: ObservableObject {
    static let shared = RetroAchievementsManager()

    @Published var username: String {
        didSet { UserDefaults.standard.set(username, forKey: "zrpg.ra.username") }
    }
    @Published var apiKey: String {
        didSet { UserDefaults.standard.set(apiKey, forKey: "zrpg.ra.apiKey") }
    }
    @Published var statusText: String = "Not connected"
    @Published var totalPoints: Int = 0
    @Published var totalTruePoints: Int = 0
    @Published var motto: String = ""

    private init() {
        username = UserDefaults.standard.string(forKey: "zrpg.ra.username") ?? ""
        apiKey = UserDefaults.standard.string(forKey: "zrpg.ra.apiKey") ?? ""
        if !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            statusText = "Connected as \(username.trimmingCharacters(in: .whitespacesAndNewlines))"
        }
    }

    var isConfigured: Bool {
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func signOut() {
        EngineLogger.shared.log("[RA] Signed out")
        username = ""
        apiKey = ""
        totalPoints = 0
        totalTruePoints = 0
        motto = ""
        statusText = "Not connected"
    }

    func verifyCredentials() async {
        let user = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !user.isEmpty, !key.isEmpty else {
            await MainActor.run { statusText = "Enter username and Web API Key" }
            return
        }
        await MainActor.run { statusText = "Verifying…" }
        guard let encodedUser = user.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let encodedKey = key.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://retroachievements.org/API/API_GetUserProfile.php?u=\(encodedUser)&y=\(encodedKey)") else {
            await MainActor.run { statusText = "Invalid username or API key characters" }
            return
        }

        do {
            var req = URLRequest(url: url, timeoutInterval: 10)
            req.setValue("PocketRealm-iOS", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                await MainActor.run { statusText = "Verification failed (HTTP \(code))" }
                return
            }
            let profile = try JSONDecoder().decode(RAUserProfile.self, from: data)
            await MainActor.run {
                self.totalPoints = profile.TotalPoints ?? 0
                self.totalTruePoints = profile.TotalTruePoints ?? 0
                self.motto = profile.Motto ?? ""
                self.statusText = "Connected: \(profile.User ?? user) (\(self.totalPoints) pts)"
                EngineLogger.shared.log("[RA] Verified user \(profile.User ?? user) (\(self.totalPoints) pts)")
            }
        } catch {
            await MainActor.run { statusText = "Error: \(error.localizedDescription)" }
        }
    }
}
