import Foundation
import SwiftUI

enum AppColors {
    static func canvas(_ scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0.95, green: 0.95, blue: 0.97)
            : Color(red: 0.055, green: 0.055, blue: 0.075)
    }

    static func card(_ scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color.white
            : Color(red: 0.11, green: 0.11, blue: 0.14)
    }

    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color(red: 0.90, green: 0.90, blue: 0.94)
            : Color(red: 0.13, green: 0.13, blue: 0.16)
    }

    static func border(_ scheme: ColorScheme) -> Color {
        scheme == .light
            ? Color.black.opacity(0.08)
            : Color.white.opacity(0.09)
    }

    static func primaryText(_ scheme: ColorScheme) -> Color {
        scheme == .light ? Color(red: 0.09, green: 0.09, blue: 0.12) : Color.white
    }

    static func secondaryText(_ scheme: ColorScheme) -> Color {
        scheme == .light ? Color(red: 0.09, green: 0.09, blue: 0.12).opacity(0.6) : Color.white.opacity(0.6)
    }
}

enum AccentTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case nebula = "Nebula"       // Indigo -> Rose (Manic EMU style)
    case ocean = "Ocean"         // Cyan -> Indigo
    case emerald = "Emerald"     // Mint -> Teal
    case sunset = "Sunset"       // Coral -> Amber
    case violet = "Violet"       // Purple -> Magenta
    case crimson = "Crimson"     // Ruby -> Rose
    case gold = "Gold"           // Amber -> Bronze

    var id: String { rawValue }

    var startColor: Color {
        switch self {
        case .nebula: return Color(red: 0.43, green: 0.36, blue: 0.98)
        case .ocean: return Color(red: 0.14, green: 0.72, blue: 0.96)
        case .emerald: return Color(red: 0.16, green: 0.80, blue: 0.56)
        case .sunset: return Color(red: 0.96, green: 0.44, blue: 0.36)
        case .violet: return Color(red: 0.68, green: 0.32, blue: 0.96)
        case .crimson: return Color(red: 0.92, green: 0.18, blue: 0.34)
        case .gold: return Color(red: 0.98, green: 0.75, blue: 0.20)
        }
    }

    var endColor: Color {
        switch self {
        case .nebula: return Color(red: 0.92, green: 0.32, blue: 0.62)
        case .ocean: return Color(red: 0.34, green: 0.42, blue: 0.98)
        case .emerald: return Color(red: 0.08, green: 0.58, blue: 0.72)
        case .sunset: return Color(red: 0.98, green: 0.68, blue: 0.24)
        case .violet: return Color(red: 0.94, green: 0.30, blue: 0.58)
        case .crimson: return Color(red: 0.65, green: 0.10, blue: 0.28)
        case .gold: return Color(red: 0.88, green: 0.45, blue: 0.12)
        }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: [startColor, endColor], startPoint: .leading, endPoint: .trailing)
    }

    var previewGradient: LinearGradient {
        LinearGradient(colors: [startColor, endColor], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

enum GameSortMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case recent = "Recent"
    case title = "Title"
    case playtime = "Playtime"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .recent: return "clock.fill"
        case .title: return "textformat.abc"
        case .playtime: return "timer"
        }
    }
}

enum AppearanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system = "System"
    case dark = "Dark"
    case light = "Light"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .dark: return "moon.fill"
        case .light: return "sun.max.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }
}

struct ThemeConfig: Codable, Equatable, Sendable {
    var accent: AccentTheme = .nebula
    var appearance: AppearanceMode = .dark
    var gamesPerRow: Int = 3
    var cardCornerRadius: Double = 16
    var hideGameTitle: Bool = false
    var hideEngineBadge: Bool = false
    var showPlaytimeOnCards: Bool = true
    var sortBy: GameSortMode = .recent
    var nickname: String = "Adventurer"
    var joinedDate: Date = Date()

    var clampedGamesPerRow: Int {
        max(2, min(5, gamesPerRow))
    }

    var clampedCornerRadius: Double {
        let value = cardCornerRadius.isFinite ? cardCornerRadius : 16
        return max(4, min(28, value))
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        accent = try c.decodeIfPresent(AccentTheme.self, forKey: .accent) ?? .nebula
        appearance = try c.decodeIfPresent(AppearanceMode.self, forKey: .appearance) ?? .dark
        gamesPerRow = max(2, min(5, try c.decodeIfPresent(Int.self, forKey: .gamesPerRow) ?? 3))
        let rawRadius = try c.decodeIfPresent(Double.self, forKey: .cardCornerRadius) ?? 16
        cardCornerRadius = rawRadius.isFinite ? max(4, min(28, rawRadius)) : 16
        hideGameTitle = try c.decodeIfPresent(Bool.self, forKey: .hideGameTitle) ?? false
        hideEngineBadge = try c.decodeIfPresent(Bool.self, forKey: .hideEngineBadge) ?? false
        showPlaytimeOnCards = try c.decodeIfPresent(Bool.self, forKey: .showPlaytimeOnCards) ?? true
        sortBy = try c.decodeIfPresent(GameSortMode.self, forKey: .sortBy) ?? .recent
        let decodedNick = (try c.decodeIfPresent(String.self, forKey: .nickname) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        nickname = decodedNick.isEmpty ? "Adventurer" : decodedNick
        joinedDate = try c.decodeIfPresent(Date.self, forKey: .joinedDate) ?? Date()
    }

    mutating func resetAppearanceToDefaults() {
        let savedNick = nickname
        let savedJoin = joinedDate
        self = ThemeConfig()
        nickname = savedNick
        joinedDate = savedJoin
    }
}
