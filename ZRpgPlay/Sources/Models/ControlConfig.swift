import Foundation
import CoreGraphics

enum ControlStyle: String, Codable, CaseIterable, Identifiable {
    case crystalEdge = "Crystal Edge"
    case dualPillPro = "Dual Pill Pro"
    case neonFrame = "Neon Frame"
    case handheldWings = "Handheld Wings"
    case zenGlass = "Zen Glass"
    case glassFloat = "Glass Float"
    case joiPlayPad = "JoiPlay Pad"
    case dockedDeck = "Docked Deck"
    case ps1Matte = "PS1 DualShock"
    case gbaIndigo = "GBA Indigo"
    case snesClassic = "SNES Lavender"
    case titaniumPro = "Titanium Pro"
    case gamecubeIndigo = "GameCube Indigo"
    case gbcAtomic = "GBC Atomic Purple"
    case ndsOnyx = "NDS Onyx"
    case pspBlack = "PSP Piano Black"
    case dmgClassic = "Game Boy DMG-01"
    case nesClassic = "NES Classic"
    case genesisArcade = "Sega Genesis 6-Btn"
    case n64Charcoal = "N64 Charcoal"
    case dreamcastPearl = "Dreamcast Pearl"
    case wiiClassic = "Wii Classic White"
    case ps2DualShock2 = "PS2 DualShock 2"
    case touchOnly = "Touch Only"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .crystalEdge: return "Crystal"
        case .dualPillPro: return "Dual Pill"
        case .neonFrame: return "Neon"
        case .handheldWings: return "Wings"
        case .zenGlass: return "Zen"
        case .glassFloat: return "Float"
        case .joiPlayPad: return "JoiPlay"
        case .dockedDeck: return "Deck"
        case .ps1Matte: return "PS1"
        case .gbaIndigo: return "GBA"
        case .snesClassic: return "SNES"
        case .titaniumPro: return "Titanium"
        case .gamecubeIndigo: return "GameCube"
        case .gbcAtomic: return "GBC"
        case .ndsOnyx: return "NDS"
        case .pspBlack: return "PSP"
        case .dmgClassic: return "DMG"
        case .nesClassic: return "NES"
        case .genesisArcade: return "Genesis"
        case .n64Charcoal: return "N64"
        case .dreamcastPearl: return "Dreamcast"
        case .wiiClassic: return "Wii"
        case .ps2DualShock2: return "PS2"
        case .touchOnly: return "Touch"
        }
    }

    var isFloatingCustomizable: Bool {
        switch self {
        case .dockedDeck, .touchOnly: return false
        default: return true
        }
    }

    static func recommended(for engine: GameEngine) -> ControlStyle {
        switch engine {
        case .renpy: return .zenGlass
        case .rpgMakerMZ, .rpgMakerMV, .rpgMakerXP, .retro: return .crystalEdge
        case .psx: return .ps1Matte
        case .gamecube: return .gamecubeIndigo
        case .wii: return .wiiClassic
        case .n64: return .n64Charcoal
        case .psp: return .pspBlack
        case .ps2: return .ps2DualShock2
        case .dreamcast: return .dreamcastPearl
        case .rpgMaker2k: return .handheldWings
        case .flash: return .glassFloat
        case .html5: return .glassFloat
        }
    }
}

enum HapticStrength: String, Codable, CaseIterable, Identifiable {
    case light = "Light"
    case medium = "Medium"
    case heavy = "Heavy"

    var id: String { rawValue }
}

enum ScreenFilter: String, Codable, CaseIterable, Identifiable {
    case none = "Off"
    case crisp = "Crisp"
    case smooth = "Smooth"
    case warmCRT = "CRT"
    case lcdGrid = "LCD"

    var id: String { rawValue }
}

enum DirectionalStyle: String, Codable, CaseIterable, Identifiable {
    case dpad = "D-Pad"
    case joystick = "Analog Stick"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .dpad: return "D-Pad"
        case .joystick: return "Stick"
        }
    }
}

enum OrientationMode: String, Codable, CaseIterable, Identifiable {
    case auto = "Auto Rotate"
    case portrait = "Portrait"
    case landscape = "Landscape"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .auto: return "Auto"
        case .portrait: return "Portrait"
        case .landscape: return "Landscape"
        }
    }
}

struct ControlOffsets: Codable, Equatable {
    var dpadX: Double = 0
    var dpadY: Double = 0
    var actionsX: Double = 0
    var actionsY: Double = 0

    var dpadOffset: CGSize {
        get { CGSize(width: dpadX, height: dpadY) }
        set { dpadX = newValue.width; dpadY = newValue.height }
    }

    var actionsOffset: CGSize {
        get { CGSize(width: actionsX, height: actionsY) }
        set { actionsX = newValue.width; actionsY = newValue.height }
    }
}

struct ControlConfig: Codable, Equatable {
    var style: ControlStyle = .glassFloat
    var directionalStyle: DirectionalStyle = .dpad
    var orientationMode: OrientationMode = .auto
    var opacity: Double = 0.78
    var scale: Double = 1.0
    var hapticsEnabled: Bool = true
    var showExtraKeys: Bool = true
    var autoFadeControls: Bool = false
    var hideOnController: Bool = true
    var autoLayoutByEngine: Bool = true
    var autoDetectMappings: Bool = true
    var autoBackupSaves: Bool = true
    var showActionLabels: Bool = true
    var preferredSpeed: Double = 1.0
    var startMuted: Bool = false
    var swapPhysicalABXY: Bool = false
    var compactPortraitGrip: Bool = false
    var screenFilter: ScreenFilter = .none
    var hapticStrength: HapticStrength = .medium
    var engineSkins: [String: ControlStyle] = [:]
    var buttonMappings: [GamepadMapping] = GamepadMapping.defaultMappings

    // Saved independently so rotating keeps each layout clean
    var portraitOffsets: ControlOffsets = ControlOffsets()
    var landscapeOffsets: ControlOffsets = ControlOffsets()

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        style = try c.decodeIfPresent(ControlStyle.self, forKey: .style) ?? .glassFloat
        directionalStyle = try c.decodeIfPresent(DirectionalStyle.self, forKey: .directionalStyle) ?? .dpad
        orientationMode = try c.decodeIfPresent(OrientationMode.self, forKey: .orientationMode) ?? .auto
        opacity = try c.decodeIfPresent(Double.self, forKey: .opacity) ?? 0.78
        scale = try c.decodeIfPresent(Double.self, forKey: .scale) ?? 1.0
        hapticsEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
        showExtraKeys = try c.decodeIfPresent(Bool.self, forKey: .showExtraKeys) ?? true
        autoFadeControls = try c.decodeIfPresent(Bool.self, forKey: .autoFadeControls) ?? false
        hideOnController = try c.decodeIfPresent(Bool.self, forKey: .hideOnController) ?? true
        autoLayoutByEngine = try c.decodeIfPresent(Bool.self, forKey: .autoLayoutByEngine) ?? true
        autoDetectMappings = try c.decodeIfPresent(Bool.self, forKey: .autoDetectMappings) ?? true
        autoBackupSaves = try c.decodeIfPresent(Bool.self, forKey: .autoBackupSaves) ?? true
        showActionLabels = try c.decodeIfPresent(Bool.self, forKey: .showActionLabels) ?? true
        preferredSpeed = try c.decodeIfPresent(Double.self, forKey: .preferredSpeed) ?? 1.0
        startMuted = try c.decodeIfPresent(Bool.self, forKey: .startMuted) ?? false
        swapPhysicalABXY = try c.decodeIfPresent(Bool.self, forKey: .swapPhysicalABXY) ?? false
        compactPortraitGrip = try c.decodeIfPresent(Bool.self, forKey: .compactPortraitGrip) ?? false
        screenFilter = try c.decodeIfPresent(ScreenFilter.self, forKey: .screenFilter) ?? .none
        hapticStrength = try c.decodeIfPresent(HapticStrength.self, forKey: .hapticStrength) ?? .medium
        engineSkins = try c.decodeIfPresent([String: ControlStyle].self, forKey: .engineSkins) ?? [:]
        buttonMappings = try c.decodeIfPresent([GamepadMapping].self, forKey: .buttonMappings) ?? GamepadMapping.defaultMappings
        portraitOffsets = try c.decodeIfPresent(ControlOffsets.self, forKey: .portraitOffsets) ?? ControlOffsets()
        landscapeOffsets = try c.decodeIfPresent(ControlOffsets.self, forKey: .landscapeOffsets) ?? ControlOffsets()
    }

    func binding(for slot: GamepadSlot) -> KeyBinding? {
        buttonMappings.first(where: { $0.slot == slot })?.binding
    }

    mutating func resetOffsets() {
        portraitOffsets = ControlOffsets()
        landscapeOffsets = ControlOffsets()
    }
}
