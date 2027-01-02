import Foundation

struct KeyBinding: Codable, Equatable, Hashable, Identifiable, Sendable {
    var id: String { label }
    let label: String
    let keyCode: Int
    let key: String
    let code: String

    var shortLabel: String {
        switch label {
        case "ENTER": return "OK"
        case "ESCAPE": return "ESC"
        case "SPACE": return "SP"
        case "SHIFT_LEFT": return "RUN"
        case "CTRL_LEFT": return "SKIP"
        case "PAGE_UP": return "PGU"
        case "PAGE_DOWN": return "PGD"
        case "BACKSPACE": return "BKSP"
        default: return label.count > 4 ? String(label.prefix(3)) : label
        }
    }

    func displayLabel(showActionNames: Bool) -> String {
        showActionNames ? shortLabel : (label.count > 5 ? String(label.prefix(3)) : label)
    }

    static let enter = KeyBinding(label: "ENTER", keyCode: 13, key: "Enter", code: "Enter")
    static let escape = KeyBinding(label: "ESCAPE", keyCode: 27, key: "Escape", code: "Escape")
    static let space = KeyBinding(label: "SPACE", keyCode: 32, key: " ", code: "Space")
    static let z = KeyBinding(label: "Z", keyCode: 90, key: "z", code: "KeyZ")
    static let x = KeyBinding(label: "X", keyCode: 88, key: "x", code: "KeyX")
    static let c = KeyBinding(label: "C", keyCode: 67, key: "c", code: "KeyC")
    static let d = KeyBinding(label: "D", keyCode: 68, key: "d", code: "KeyD")
    static let r = KeyBinding(label: "R", keyCode: 82, key: "r", code: "KeyR")
    static let q = KeyBinding(label: "Q", keyCode: 81, key: "q", code: "KeyQ")
    static let w = KeyBinding(label: "W", keyCode: 87, key: "w", code: "KeyW")
    static let e = KeyBinding(label: "E", keyCode: 69, key: "e", code: "KeyE")
    static let a = KeyBinding(label: "A", keyCode: 65, key: "a", code: "KeyA")
    static let s = KeyBinding(label: "S", keyCode: 83, key: "s", code: "KeyS")
    static let f = KeyBinding(label: "F", keyCode: 70, key: "f", code: "KeyF")
    static let y = KeyBinding(label: "Y", keyCode: 89, key: "y", code: "KeyY")
    static let num1 = KeyBinding(label: "1", keyCode: 49, key: "1", code: "Digit1")
    static let num2 = KeyBinding(label: "2", keyCode: 50, key: "2", code: "Digit2")
    static let num3 = KeyBinding(label: "3", keyCode: 51, key: "3", code: "Digit3")
    static let num4 = KeyBinding(label: "4", keyCode: 52, key: "4", code: "Digit4")
    static let shiftLeft = KeyBinding(label: "SHIFT_LEFT", keyCode: 16, key: "Shift", code: "ShiftLeft")
    static let ctrlLeft = KeyBinding(label: "CTRL_LEFT", keyCode: 17, key: "Control", code: "ControlLeft")
    static let tab = KeyBinding(label: "TAB", keyCode: 9, key: "Tab", code: "Tab")
    static let backspace = KeyBinding(label: "BACKSPACE", keyCode: 8, key: "Backspace", code: "Backspace")
    static let pageUp = KeyBinding(label: "PAGE_UP", keyCode: 33, key: "PageUp", code: "PageUp")
    static let pageDown = KeyBinding(label: "PAGE_DOWN", keyCode: 34, key: "PageDown", code: "PageDown")
    static let f1 = KeyBinding(label: "F1", keyCode: 112, key: "F1", code: "F1")
    static let f5 = KeyBinding(label: "F5", keyCode: 116, key: "F5", code: "F5")
    static let f8 = KeyBinding(label: "F8", keyCode: 119, key: "F8", code: "F8")
    static let f9 = KeyBinding(label: "F9", keyCode: 120, key: "F9", code: "F9")
    static let f10 = KeyBinding(label: "F10", keyCode: 121, key: "F10", code: "F10")
    static let f12 = KeyBinding(label: "F12", keyCode: 123, key: "F12", code: "F12")

    static let allKeys: [KeyBinding] = [
        .enter, .escape, .space, .z, .x, .c, .d, .r, .q, .w, .e, .a, .s, .f, .y,
        .num1, .num2, .num3, .num4,
        .shiftLeft, .ctrlLeft, .tab, .backspace, .pageUp, .pageDown, .f1, .f5, .f8, .f9, .f10, .f12
    ]

    static func binding(forKeyCode code: Int) -> KeyBinding? {
        allKeys.first { $0.keyCode == code }
    }

    var isModifierKey: Bool {
        keyCode == 16 || keyCode == 17
    }

    static func binding(forCode code: String) -> KeyBinding? {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        return allKeys.first { $0.code.caseInsensitiveCompare(trimmed) == .orderedSame }
    }
}

enum GamepadSlot: String, Codable, CaseIterable, Identifiable, Sendable {
    case l1 = "BUTTON_L1"
    case r1 = "BUTTON_R1"
    case l2 = "BUTTON_L2"
    case r2 = "BUTTON_R2"
    case x = "BUTTON_X"
    case y = "BUTTON_Y"
    case a = "BUTTON_A"
    case b = "BUTTON_B"
    case start = "BUTTON_START"
    case select = "BUTTON_SELECT"

    var id: String { rawValue }
    var displayName: String { rawValue.replacingOccurrences(of: "BUTTON_", with: "") }
    var isFaceButton: Bool { self == .a || self == .b || self == .x || self == .y }
    var isShoulderButton: Bool { self == .l1 || self == .r1 || self == .l2 || self == .r2 }
}

struct GamepadMapping: Codable, Equatable, Identifiable, Sendable {
    var id: String { slot.rawValue }
    let slot: GamepadSlot
    var binding: KeyBinding

    static func decodeUniqueMappings(from data: Data) -> [GamepadMapping]? {
        let decoded: [GamepadMapping]
        do {
            decoded = try JSONDecoder().decode([GamepadMapping].self, from: data)
        } catch {
            EngineLogger.shared.log("[Mapping] Failed decoding gamepad mappings: \(error.localizedDescription)")
            return nil
        }
        guard !decoded.isEmpty else { return nil }
        var seen = Set<GamepadSlot>()
        return decoded.filter { seen.insert($0.slot).inserted }
    }

    static let defaultMappings: [GamepadMapping] = rpgMakerPreset

    static let rpgMakerPreset: [GamepadMapping] = [
        GamepadMapping(slot: .l1, binding: .pageUp),
        GamepadMapping(slot: .r1, binding: .pageDown),
        GamepadMapping(slot: .x, binding: .shiftLeft),
        GamepadMapping(slot: .y, binding: .ctrlLeft),
        GamepadMapping(slot: .a, binding: .enter),
        GamepadMapping(slot: .b, binding: .escape),
        GamepadMapping(slot: .start, binding: .space),
        GamepadMapping(slot: .select, binding: .f5)
    ]

    static let actionPreset: [GamepadMapping] = [
        GamepadMapping(slot: .l1, binding: .q),
        GamepadMapping(slot: .r1, binding: .e),
        GamepadMapping(slot: .x, binding: .w),
        GamepadMapping(slot: .y, binding: .a),
        GamepadMapping(slot: .a, binding: .space),
        GamepadMapping(slot: .b, binding: .shiftLeft),
        GamepadMapping(slot: .start, binding: .enter),
        GamepadMapping(slot: .select, binding: .escape)
    ]

    static let visualNovelPreset: [GamepadMapping] = [
        GamepadMapping(slot: .l1, binding: .pageUp),
        GamepadMapping(slot: .r1, binding: .pageDown),
        GamepadMapping(slot: .x, binding: .ctrlLeft),
        GamepadMapping(slot: .y, binding: .f5),
        GamepadMapping(slot: .a, binding: .enter),
        GamepadMapping(slot: .b, binding: .escape),
        GamepadMapping(slot: .start, binding: .space),
        GamepadMapping(slot: .select, binding: .tab)
    ]
}

enum MappingPreset: String, CaseIterable, Identifiable, Sendable {
    case rpgMaker = "RPG Maker"
    case action = "Action"
    case visualNovel = "Visual Novel"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .rpgMaker: return "shield.fill"
        case .action: return "bolt.fill"
        case .visualNovel: return "book.fill"
        }
    }

    var mappings: [GamepadMapping] {
        switch self {
        case .rpgMaker: return GamepadMapping.rpgMakerPreset
        case .action: return GamepadMapping.actionPreset
        case .visualNovel: return GamepadMapping.visualNovelPreset
        }
    }
}
