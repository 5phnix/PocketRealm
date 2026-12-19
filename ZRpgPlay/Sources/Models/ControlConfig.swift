import Foundation
import CoreGraphics

enum ControlStyle: String, Codable, CaseIterable, Identifiable {
    case glassFloat = "Glass Float"
    case dockedDeck = "Docked Deck"
    case touchOnly = "Touch Only"

    var id: String { rawValue }

    var shortTitle: String {
        switch self {
        case .glassFloat: return "Float"
        case .dockedDeck: return "Deck"
        case .touchOnly: return "Touch"
        }
    }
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

    // Saved independently so rotating keeps each layout clean
    var portraitOffsets: ControlOffsets = ControlOffsets()
    var landscapeOffsets: ControlOffsets = ControlOffsets()

    mutating func resetOffsets() {
        portraitOffsets = ControlOffsets()
        landscapeOffsets = ControlOffsets()
    }
}
