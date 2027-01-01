import Foundation

/// Single place to configure all PocketRealm community & supporter links.
/// Replace nil values with your real Ko-fi / Patreon / Buy Me a Coffee URLs when ready.
enum SupportLinks {
    static let discordURL = URL(string: "https://discord.gg/BgtqebFu7q")!
    static let githubRepoURL = URL(string: "https://github.com/5phnix/PocketRealm")!
    static let githubSponsorsURL = URL(string: "https://github.com/sponsors/5phnix")!
    static let altStoreSourceString = "https://raw.githubusercontent.com/5phnix/PocketRealm/main/apps.json"

    // Paste your personal URLs here once created (nil hides or marks them as coming soon):
    static let kofiURL: URL? = URL(string: "https://ko-fi.com/5phnix")
    static let patreonURL: URL? = nil
    static let buyMeACoffeeURL: URL? = nil

    static var altStoreSourceURL: URL? {
        URL(string: altStoreSourceString)
    }

    static var configuredTipCount: Int {
        [kofiURL, patreonURL, buyMeACoffeeURL].compactMap { $0 }.count
    }

    static var hasAnyTipLink: Bool {
        configuredTipCount > 0
    }

    static var hasMultipleTipLinks: Bool {
        configuredTipCount > 1
    }
}
