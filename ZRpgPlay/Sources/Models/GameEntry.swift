import Foundation
import SwiftUI

enum GameEngine: String, Codable, CaseIterable, Identifiable {
    case rpgMakerMZ = "MZ"
    case rpgMakerMV = "MV"
    case rpgMakerXP = "XP"
    case renpy = "RENPY"
    case html5 = "HTML5"
    case flash = "SWF"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .rpgMakerMZ: return "RPG Maker MZ"
        case .rpgMakerMV: return "RPG Maker MV"
        case .rpgMakerXP: return "RPG Maker XP/VX/VXA"
        case .renpy: return "Ren'Py"
        case .html5: return "HTML5 Web"
        case .flash: return "Flash (Ruffle)"
        }
    }

    var badgeColor: Color {
        switch self {
        case .rpgMakerMZ: return Color(red: 0.48, green: 0.45, blue: 0.98)
        case .rpgMakerMV: return Color(red: 0.19, green: 0.78, blue: 0.62)
        case .rpgMakerXP: return Color(red: 0.94, green: 0.46, blue: 0.28)
        case .renpy: return Color(red: 0.92, green: 0.36, blue: 0.72)
        case .html5: return Color(red: 0.95, green: 0.62, blue: 0.25)
        case .flash: return Color(red: 0.92, green: 0.28, blue: 0.36)
        }
    }

    var isNativeEngine: Bool {
        self == .rpgMakerXP || self == .renpy
    }
}

struct GameEntry: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var engine: GameEngine
    var relativeFolderPath: String
    var coverRelativePath: String?
    var coverGradientHex: [String]
    var addedAt: Date
    var lastPlayedAt: Date?
    var totalPlaytimeSeconds: TimeInterval = 0
    var useCustomConfig: Bool = false
    var customConfig: ControlConfig?

    var gradientColors: [Color] {
        coverGradientHex.compactMap { Color(hex: $0) }
    }

    var formattedPlaytime: String {
        let mins = Int(totalPlaytimeSeconds / 60)
        if mins < 1 { return "New" }
        if mins < 60 { return "\(mins)m" }
        let hours = totalPlaytimeSeconds / 3600.0
        return String(format: "%.1fh", hours)
    }

    var lastPlayedLabel: String {
        guard let last = lastPlayedAt else { return "Never played" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: last, relativeTo: Date())
    }

    static func randomPaletteHex() -> [String] {
        let palettes: [[String]] = [
            ["#4338CA", "#7E22CE", "#0F172A"],
            ["#0F766E", "#14B8A6", "#0B192C"],
            ["#BE123C", "#9333EA", "#18181B"],
            ["#B45309", "#EA580C", "#1C1917"],
            ["#1D4ED8", "#0284C7", "#0C1222"]
        ]
        return palettes.randomElement() ?? palettes[0]
    }
}

extension Color {
    init?(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        guard Scanner(string: cleaned).scanHexInt64(&int), cleaned.count == 6 else { return nil }
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
