import Foundation
import SwiftUI

enum GameEngine: String, Codable, CaseIterable, Identifiable, Sendable {
    case rpgMakerMZ = "MZ"
    case rpgMakerMV = "MV"
    case rpgMakerXP = "XP"
    case rpgMaker2k = "2K"
    case renpy = "RENPY"
    case psx = "PSX"
    case arcade = "ARCADE"
    case dos = "DOS"
    case pce = "PCE"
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
        case .arcade: return "Arcade (FBNeo)"
        case .dos: return "MS-DOS (DOSBox Pure)"
        case .pce: return "PC Engine / TG-16"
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
        case .arcade: return Color(red: 0.90, green: 0.56, blue: 0.14)
        case .dos: return Color(red: 0.32, green: 0.58, blue: 0.44)
        case .pce: return Color(red: 0.88, green: 0.36, blue: 0.18)
        case .remotePlay: return Color(red: 0.08, green: 0.54, blue: 0.96)
        case .retro: return Color(red: 0.28, green: 0.72, blue: 0.98)
        case .html5: return Color(red: 0.95, green: 0.62, blue: 0.25)
        case .flash: return Color(red: 0.92, green: 0.28, blue: 0.36)
        }
    }

    var isNativeEngine: Bool {
        self == .rpgMakerXP || self == .rpgMaker2k || self == .renpy || self == .psx || self == .arcade || self == .dos || self == .pce || self == .retro
    }

    var isDiscBased: Bool {
        self == .psx || self == .pce
    }

    var isWebEngine: Bool {
        self == .rpgMakerMZ || self == .rpgMakerMV || self == .html5 || self == .flash
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self)) ?? GameEngine.retro.rawValue
        self = GameEngine(rawValue: raw) ?? .retro
    }
}

struct GameEntry: Identifiable, Codable, Equatable, Sendable {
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
        self.totalPlaytimeSeconds = totalPlaytimeSeconds.isFinite ? max(0, totalPlaytimeSeconds) : 0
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
        let decodedPalette = (try? c.decodeIfPresent([String].self, forKey: .coverGradientHex)) ?? []
        coverGradientHex = decodedPalette.isEmpty ? Self.randomPaletteHex() : decodedPalette
        addedAt = try c.decode(Date.self, forKey: .addedAt)
        lastPlayedAt = try c.decodeIfPresent(Date.self, forKey: .lastPlayedAt)
        let rawPlaytime = try c.decodeIfPresent(TimeInterval.self, forKey: .totalPlaytimeSeconds) ?? 0
        totalPlaytimeSeconds = rawPlaytime.isFinite ? max(0, rawPlaytime) : 0
        useCustomConfig = try c.decodeIfPresent(Bool.self, forKey: .useCustomConfig) ?? false
        customConfig = try c.decodeIfPresent(ControlConfig.self, forKey: .customConfig)
        isFavorite = try c.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
        collections = try c.decodeIfPresent([String].self, forKey: .collections) ?? []
    }

    var hasCustomCover: Bool {
        guard let coverRelativePath else { return false }
        return !coverRelativePath.isEmpty
    }

    var gradientColors: [Color] {
        let parsed = coverGradientHex.compactMap { Color(hex: $0) }
        return parsed.isEmpty ? [.indigo, .purple] : parsed
    }

    var formattedPlaytime: String {
        let mins = max(0, Int(totalPlaytimeSeconds / 60))
        if mins < 1 { return "New" }
        if mins < 60 { return "\(mins)m" }
        let hours = totalPlaytimeSeconds / 3600.0
        return String(format: "%.1fh", hours)
    }

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter
    }()

    var lastPlayedLabel: String {
        guard let last = lastPlayedAt else { return "Never played" }
        return Self.relativeFormatter.localizedString(for: last, relativeTo: Date())
    }

    private static let defaultPalettes: [[String]] = [
        ["#4338CA", "#7E22CE", "#0F172A"],
        ["#0F766E", "#14B8A6", "#0B192C"],
        ["#BE123C", "#9333EA", "#18181B"],
        ["#B45309", "#EA580C", "#1C1917"],
        ["#1D4ED8", "#0284C7", "#0C1222"]
    ]

    static func randomPaletteHex() -> [String] {
        defaultPalettes.randomElement() ?? defaultPalettes[0]
    }
}

extension Color {
    init?(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        guard cleaned.count == 6, Scanner(string: cleaned).scanHexInt64(&int) else { return nil }
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
