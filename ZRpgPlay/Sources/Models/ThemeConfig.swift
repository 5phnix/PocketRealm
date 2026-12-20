import Foundation
import SwiftUI

enum AccentTheme: String, Codable, CaseIterable, Identifiable {
    case nebula = "Nebula"       // Indigo -> Rose (Manic EMU style)
    case ocean = "Ocean"         // Cyan -> Indigo
    case emerald = "Emerald"     // Mint -> Teal
    case sunset = "Sunset"       // Coral -> Amber
    case violet = "Violet"       // Purple -> Magenta

    var id: String { rawValue }

    var startColor: Color {
        switch self {
        case .nebula: return Color(red: 0.43, green: 0.36, blue: 0.98)
        case .ocean: return Color(red: 0.14, green: 0.72, blue: 0.96)
        case .emerald: return Color(red: 0.16, green: 0.80, blue: 0.56)
        case .sunset: return Color(red: 0.96, green: 0.44, blue: 0.36)
        case .violet: return Color(red: 0.68, green: 0.32, blue: 0.96)
        }
    }

    var endColor: Color {
        switch self {
        case .nebula: return Color(red: 0.92, green: 0.32, blue: 0.62)
        case .ocean: return Color(red: 0.34, green: 0.42, blue: 0.98)
        case .emerald: return Color(red: 0.08, green: 0.58, blue: 0.72)
        case .sunset: return Color(red: 0.98, green: 0.68, blue: 0.24)
        case .violet: return Color(red: 0.94, green: 0.30, blue: 0.58)
        }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: [startColor, endColor], startPoint: .leading, endPoint: .trailing)
    }

    var previewGradient: LinearGradient {
        LinearGradient(colors: [startColor, endColor], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

enum GameSortMode: String, Codable, CaseIterable, Identifiable {
    case recent = "Recent"
    case title = "Title"
    case playtime = "Playtime"

    var id: String { rawValue }
}

enum AppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system = "System"
    case dark = "Dark"
    case light = "Light"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }
}

struct ThemeConfig: Codable, Equatable {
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

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        accent = try c.decodeIfPresent(AccentTheme.self, forKey: .accent) ?? .nebula
        appearance = try c.decodeIfPresent(AppearanceMode.self, forKey: .appearance) ?? .dark
        gamesPerRow = try c.decodeIfPresent(Int.self, forKey: .gamesPerRow) ?? 3
        cardCornerRadius = try c.decodeIfPresent(Double.self, forKey: .cardCornerRadius) ?? 16
        hideGameTitle = try c.decodeIfPresent(Bool.self, forKey: .hideGameTitle) ?? false
        hideEngineBadge = try c.decodeIfPresent(Bool.self, forKey: .hideEngineBadge) ?? false
        showPlaytimeOnCards = try c.decodeIfPresent(Bool.self, forKey: .showPlaytimeOnCards) ?? true
        sortBy = try c.decodeIfPresent(GameSortMode.self, forKey: .sortBy) ?? .recent
        nickname = try c.decodeIfPresent(String.self, forKey: .nickname) ?? "Adventurer"
        joinedDate = try c.decodeIfPresent(Date.self, forKey: .joinedDate) ?? Date()
    }
}
