import Foundation

struct RAUserProfile: Codable, Sendable {
    let User: String?
    let TotalPoints: Int?
    let TotalTruePoints: Int?
    let Motto: String?
}

final class RetroAchievementsManager: ObservableObject, @unchecked Sendable {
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
    @Published var isVerifying: Bool = false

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
        NativeEngineBridge.syncRetroAchievementsSession()
    }

    func verifyCredentials() async {
        let alreadyVerifying = await MainActor.run { isVerifying }
        guard !alreadyVerifying else { return }
        let user = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !user.isEmpty, !key.isEmpty else {
            await MainActor.run { statusText = "Enter username and Web API Key" }
            return
        }
        await MainActor.run {
            isVerifying = true
            statusText = "Verifying…"
        }
        var comps = URLComponents(string: "https://retroachievements.org/API/API_GetUserProfile.php")
        comps?.queryItems = [
            URLQueryItem(name: "u", value: user),
            URLQueryItem(name: "y", value: key)
        ]
        guard let url = comps?.url else {
            await MainActor.run {
                isVerifying = false
                statusText = "Invalid username or API key characters"
            }
            return
        }

        do {
            var req = URLRequest(url: url, timeoutInterval: 10)
            req.setValue("PocketRealm-iOS", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: req)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200 else {
                await finishVerification(status: "Verification failed (HTTP \(code))")
                return
            }
            let profile = try JSONDecoder().decode(RAUserProfile.self, from: data)
            guard let resolvedUser = profile.User, !resolvedUser.isEmpty else {
                await finishVerification(status: "Invalid username or Web API Key")
                return
            }
            await MainActor.run {
                self.isVerifying = false
                self.totalPoints = profile.TotalPoints ?? 0
                self.totalTruePoints = profile.TotalTruePoints ?? 0
                self.motto = profile.Motto ?? ""
                self.statusText = "Connected: \(resolvedUser) (\(self.totalPoints) pts)"
                EngineLogger.shared.log("[RA] Verified user \(resolvedUser) (\(self.totalPoints) pts)")
                NativeEngineBridge.syncRetroAchievementsSession()
            }
        } catch {
            EngineLogger.shared.log("[RA] Verification error: \(error.localizedDescription)")
            await finishVerification(status: "Error: \(error.localizedDescription)")
        }
    }

    @MainActor
    private func finishVerification(status: String) {
        isVerifying = false
        statusText = status
    }
}
