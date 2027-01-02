import Foundation
import CoreGraphics

enum ControlStyle: String, Codable, CaseIterable, Identifiable, Sendable {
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
    case n3dsPearl = "3DS Pearl"
    case saturnBlack = "Saturn 6-Btn"
    case arcadeStick = "Arcade FightStick"
    case vitaCrystal = "PS Vita OLED"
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
        case .n3dsPearl: return "3DS"
        case .saturnBlack: return "Saturn"
        case .arcadeStick: return "Arcade"
        case .vitaCrystal: return "Vita"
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
        case .arcade: return .arcadeStick
        case .dos: return .zenGlass
        case .pce: return .nesClassic
        case .remotePlay: return .vitaCrystal
        case .rpgMaker2k: return .handheldWings
        case .flash: return .glassFloat
        case .html5: return .glassFloat
        }
    }
}

enum HapticStrength: String, Codable, CaseIterable, Identifiable, Sendable {
    case light = "Light"
    case medium = "Medium"
    case heavy = "Heavy"

    var id: String { rawValue }
}

enum ScreenFilter: String, Codable, CaseIterable, Identifiable, Sendable {
    case none = "Off"
    case crisp = "Crisp"
    case smooth = "Smooth"
    case warmCRT = "CRT"
    case lcdGrid = "LCD"
    case hdSmooth = "HD xBR"
    case dmgGreen = "DMG"
    case sharpBilinear = "Sharp"

    var id: String { rawValue }
}

enum AspectMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case fit = "Fit"
    case fill = "Fill"
    case ratio4x3 = "4:3"
    case ratio16x9 = "16:9"
    case integer = "Integer"

    var id: String { rawValue }
}

enum DirectionalStyle: String, Codable, CaseIterable, Identifiable, Sendable {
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

enum OrientationMode: String, Codable, CaseIterable, Identifiable, Sendable {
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

struct ControlOffsets: Codable, Equatable, Sendable {
    var dpadX: Double = 0
    var dpadY: Double = 0
    var actionsX: Double = 0
    var actionsY: Double = 0

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let dx = try c.decodeIfPresent(Double.self, forKey: .dpadX) ?? 0
        let dy = try c.decodeIfPresent(Double.self, forKey: .dpadY) ?? 0
        let ax = try c.decodeIfPresent(Double.self, forKey: .actionsX) ?? 0
        let ay = try c.decodeIfPresent(Double.self, forKey: .actionsY) ?? 0
        dpadX = dx.isFinite ? dx : 0
        dpadY = dy.isFinite ? dy : 0
        actionsX = ax.isFinite ? ax : 0
        actionsY = ay.isFinite ? ay : 0
    }

    var dpadOffset: CGSize {
        get { CGSize(width: dpadX, height: dpadY) }
        set {
            dpadX = newValue.width.isFinite ? newValue.width : 0
            dpadY = newValue.height.isFinite ? newValue.height : 0
        }
    }

    var actionsOffset: CGSize {
        get { CGSize(width: actionsX, height: actionsY) }
        set {
            actionsX = newValue.width.isFinite ? newValue.width : 0
            actionsY = newValue.height.isFinite ? newValue.height : 0
        }
    }
}

struct ControlConfig: Codable, Equatable, Sendable {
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
    var autoSyncOnExit: Bool = false
    var autoLoadLastState: Bool = false
    var showActionLabels: Bool = true
    var preferredSpeed: Double = 1.0
    var startMuted: Bool = false
    var swapPhysicalABXY: Bool = false
    var compactPortraitGrip: Bool = false
    var macroButtonsEnabled: Bool = false
    var stickDeadzone: Double = 0.12
    var stickSensitivity: Double = 1.0
    var buttonScale: Double = 1.0
    var resolutionScale: Int = 1
    var audioVolume: Double = 1.0
    var aspectMode: AspectMode = .fit
    var screenFilter: ScreenFilter = .none
    var hapticStrength: HapticStrength = .medium
    var engineSkins: [String: ControlStyle] = [:]
    var physicalRemap: [String: GamepadSlot] = [:]
    var hiddenSlots: [String] = []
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
        opacity = Self.clampedFinite(try c.decodeIfPresent(Double.self, forKey: .opacity), default: 0.78, range: 0.2...1.0)
        scale = Self.clampedFinite(try c.decodeIfPresent(Double.self, forKey: .scale), default: 1.0, range: 0.7...1.4)
        hapticsEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
        showExtraKeys = try c.decodeIfPresent(Bool.self, forKey: .showExtraKeys) ?? true
        autoFadeControls = try c.decodeIfPresent(Bool.self, forKey: .autoFadeControls) ?? false
        hideOnController = try c.decodeIfPresent(Bool.self, forKey: .hideOnController) ?? true
        autoLayoutByEngine = try c.decodeIfPresent(Bool.self, forKey: .autoLayoutByEngine) ?? true
        autoDetectMappings = try c.decodeIfPresent(Bool.self, forKey: .autoDetectMappings) ?? true
        autoBackupSaves = try c.decodeIfPresent(Bool.self, forKey: .autoBackupSaves) ?? true
        autoSyncOnExit = try c.decodeIfPresent(Bool.self, forKey: .autoSyncOnExit) ?? false
        autoLoadLastState = try c.decodeIfPresent(Bool.self, forKey: .autoLoadLastState) ?? false
        showActionLabels = try c.decodeIfPresent(Bool.self, forKey: .showActionLabels) ?? true
        preferredSpeed = Self.clampedFinite(try c.decodeIfPresent(Double.self, forKey: .preferredSpeed), default: 1.0, range: 0.5...4.0)
        startMuted = try c.decodeIfPresent(Bool.self, forKey: .startMuted) ?? false
        swapPhysicalABXY = try c.decodeIfPresent(Bool.self, forKey: .swapPhysicalABXY) ?? false
        compactPortraitGrip = try c.decodeIfPresent(Bool.self, forKey: .compactPortraitGrip) ?? false
        macroButtonsEnabled = try c.decodeIfPresent(Bool.self, forKey: .macroButtonsEnabled) ?? false
        stickDeadzone = Self.clampedFinite(try c.decodeIfPresent(Double.self, forKey: .stickDeadzone), default: 0.12, range: 0.0...0.45)
        stickSensitivity = Self.clampedFinite(try c.decodeIfPresent(Double.self, forKey: .stickSensitivity), default: 1.0, range: 0.5...2.0)
        buttonScale = Self.clampedFinite(try c.decodeIfPresent(Double.self, forKey: .buttonScale), default: 1.0, range: 0.7...1.5)
        resolutionScale = max(1, min(4, try c.decodeIfPresent(Int.self, forKey: .resolutionScale) ?? 1))
        audioVolume = Self.clampedFinite(try c.decodeIfPresent(Double.self, forKey: .audioVolume), default: 1.0, range: 0.0...2.0)
        aspectMode = try c.decodeIfPresent(AspectMode.self, forKey: .aspectMode) ?? .fit
        screenFilter = try c.decodeIfPresent(ScreenFilter.self, forKey: .screenFilter) ?? .none
        hapticStrength = try c.decodeIfPresent(HapticStrength.self, forKey: .hapticStrength) ?? .medium
        engineSkins = try c.decodeIfPresent([String: ControlStyle].self, forKey: .engineSkins) ?? [:]
        physicalRemap = try c.decodeIfPresent([String: GamepadSlot].self, forKey: .physicalRemap) ?? [:]
        hiddenSlots = try c.decodeIfPresent([String].self, forKey: .hiddenSlots) ?? []
        buttonMappings = try c.decodeIfPresent([GamepadMapping].self, forKey: .buttonMappings) ?? GamepadMapping.defaultMappings
        portraitOffsets = try c.decodeIfPresent(ControlOffsets.self, forKey: .portraitOffsets) ?? ControlOffsets()
        landscapeOffsets = try c.decodeIfPresent(ControlOffsets.self, forKey: .landscapeOffsets) ?? ControlOffsets()
    }

    func binding(for slot: GamepadSlot) -> KeyBinding? {
        buttonMappings.first(where: { $0.slot == slot })?.binding
    }

    private static func clampedFinite(_ value: Double?, default defaultValue: Double, range: ClosedRange<Double>) -> Double {
        guard let value, value.isFinite else { return defaultValue }
        return min(range.upperBound, max(range.lowerBound, value))
    }

    mutating func resetOffsets() {
        portraitOffsets = ControlOffsets()
        landscapeOffsets = ControlOffsets()
    }
}
