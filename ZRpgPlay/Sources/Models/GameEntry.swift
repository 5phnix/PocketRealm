import Foundation
import SwiftUI

enum GameEngine: String, Codable, CaseIterable, Identifiable {
    case rpgMakerMZ = "MZ"
    case rpgMakerMV = "MV"
    case rpgMakerXP = "XP"
    case rpgMaker2k = "2K"
    case renpy = "RENPY"
    case psx = "PSX"
    case gamecube = "GC"
    case wii = "WII"
    case n64 = "N64"
    case psp = "PSP"
    case ps2 = "PS2"
    case dreamcast = "DC"
    case n3ds = "3DS"
    case saturn = "SATURN"
    case arcade = "ARCADE"
    case dos = "DOS"
    case pce = "PCE"
    case vita = "VITA"
    case remotePlay = "STREAM"
    case retro = "RETRO"
    case html5 = "HTML5"
    case flash = "SWF"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .rpgMakerMZ: return "RPG Maker MZ"
        case .rpgMakerMV: return "RPG Maker MV"
        case .rpgMakerXP: return "RPG Maker XP/VX/VXA"
        case .rpgMaker2k: return "RPG Maker 2000/2003"
        case .renpy: return "Ren'Py"
        case .psx: return "PlayStation 1 (PSX)"
        case .gamecube: return "GameCube (Dolphin)"
        case .wii: return "Nintendo Wii (Dolphin)"
        case .n64: return "Nintendo 64 (Mupen64)"
        case .psp: return "PlayStation Portable (PSP)"
        case .ps2: return "PlayStation 2 (Play!)"
        case .dreamcast: return "Dreamcast (Flycast)"
        case .n3ds: return "Nintendo 3DS (Citra)"
        case .saturn: return "Sega Saturn (Yabause)"
        case .arcade: return "Arcade (FBNeo)"
        case .dos: return "MS-DOS (DOSBox Pure)"
        case .pce: return "PC Engine / TG-16"
        case .vita: return "PlayStation Vita"
        case .remotePlay: return "PS4 / PC Remote Play"
        case .retro: return "Retro (libretro)"
        case .html5: return "HTML5 Web"
        case .flash: return "Flash (Ruffle)"
        }
    }

    var badgeColor: Color {
        switch self {
        case .rpgMakerMZ: return Color(red: 0.48, green: 0.45, blue: 0.98)
        case .rpgMakerMV: return Color(red: 0.19, green: 0.78, blue: 0.62)
        case .rpgMakerXP: return Color(red: 0.94, green: 0.46, blue: 0.28)
        case .rpgMaker2k: return Color(red: 0.96, green: 0.72, blue: 0.22)
        case .renpy: return Color(red: 0.92, green: 0.36, blue: 0.72)
        case .psx: return Color(red: 0.22, green: 0.48, blue: 0.98)
        case .gamecube: return Color(red: 0.36, green: 0.29, blue: 0.78)
        case .wii: return Color(red: 0.16, green: 0.72, blue: 0.90)
        case .n64: return Color(red: 0.18, green: 0.62, blue: 0.42)
        case .psp: return Color(red: 0.20, green: 0.22, blue: 0.28)
        case .ps2: return Color(red: 0.12, green: 0.28, blue: 0.68)
        case .dreamcast: return Color(red: 0.94, green: 0.42, blue: 0.18)
        case .n3ds: return Color(red: 0.86, green: 0.18, blue: 0.28)
        case .saturn: return Color(red: 0.24, green: 0.34, blue: 0.66)
        case .arcade: return Color(red: 0.90, green: 0.56, blue: 0.14)
        case .dos: return Color(red: 0.32, green: 0.58, blue: 0.44)
        case .pce: return Color(red: 0.88, green: 0.36, blue: 0.18)
        case .vita: return Color(red: 0.14, green: 0.44, blue: 0.92)
        case .remotePlay: return Color(red: 0.08, green: 0.54, blue: 0.96)
        case .retro: return Color(red: 0.28, green: 0.72, blue: 0.98)
        case .html5: return Color(red: 0.95, green: 0.62, blue: 0.25)
        case .flash: return Color(red: 0.92, green: 0.28, blue: 0.36)
        }
    }

    var isNativeEngine: Bool {
        self == .rpgMakerXP || self == .rpgMaker2k || self == .renpy || self == .psx || self == .gamecube || self == .wii || self == .n64 || self == .psp || self == .ps2 || self == .dreamcast || self == .n3ds || self == .saturn || self == .arcade || self == .dos || self == .pce || self == .vita || self == .retro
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
    var isFavorite: Bool = false
    var collections: [String] = []

    init(
        id: UUID,
        title: String,
        engine: GameEngine,
        relativeFolderPath: String,
        coverRelativePath: String? = nil,
        coverGradientHex: [String],
        addedAt: Date,
        lastPlayedAt: Date? = nil,
        totalPlaytimeSeconds: TimeInterval = 0,
        useCustomConfig: Bool = false,
        customConfig: ControlConfig? = nil,
        isFavorite: Bool = false,
        collections: [String] = []
    ) {
        self.id = id
        self.title = title
        self.engine = engine
        self.relativeFolderPath = relativeFolderPath
        self.coverRelativePath = coverRelativePath
        self.coverGradientHex = coverGradientHex
        self.addedAt = addedAt
        self.lastPlayedAt = lastPlayedAt
        self.totalPlaytimeSeconds = totalPlaytimeSeconds
        self.useCustomConfig = useCustomConfig
        self.customConfig = customConfig
        self.isFavorite = isFavorite
        self.collections = collections
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        engine = try c.decode(GameEngine.self, forKey: .engine)
        relativeFolderPath = try c.decode(String.self, forKey: .relativeFolderPath)
        coverRelativePath = try c.decodeIfPresent(String.self, forKey: .coverRelativePath)
        coverGradientHex = try c.decode([String].self, forKey: .coverGradientHex)
        addedAt = try c.decode(Date.self, forKey: .addedAt)
        lastPlayedAt = try c.decodeIfPresent(Date.self, forKey: .lastPlayedAt)
        totalPlaytimeSeconds = try c.decodeIfPresent(TimeInterval.self, forKey: .totalPlaytimeSeconds) ?? 0
        useCustomConfig = try c.decodeIfPresent(Bool.self, forKey: .useCustomConfig) ?? false
        customConfig = try c.decodeIfPresent(ControlConfig.self, forKey: .customConfig)
        isFavorite = try c.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
        collections = try c.decodeIfPresent([String].self, forKey: .collections) ?? []
    }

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
