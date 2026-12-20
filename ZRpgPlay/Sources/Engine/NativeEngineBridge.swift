import Foundation

/// Runtime hook for native (non-WebView) game engines linked as iOS static frameworks:
/// - RPG Maker XP / VX / VX Ace via `mkxp-z` (SDL2 + MRI Ruby 3.x)
/// - Ren'Py visual novels via Ren'Py 8 (CPython 3 + pygame_sdl2 + SDL2)
enum NativeEngineBridge {
    static var isMKXPZLinked: Bool {
        #if canImport(MKXPZFramework)
        return true
        #else
        return false
        #endif
    }

    static var isRenPyLinked: Bool {
        #if canImport(RenPyFramework)
        return true
        #else
        return false
        #endif
    }

    static func statusMessage(for engine: GameEngine) -> String {
        switch engine {
        case .rpgMakerXP:
            return "RPG Maker XP/VX/VX Ace game detected! To launch it natively, link the cross-compiled mkxp-z static framework built by the GitHub Actions workflow 'build-mkxpz-ios.yml'."
        case .renpy:
            return "Ren'Py visual novel detected! To launch it natively, link the Ren'Py 8 iOS SDK static framework built by the GitHub Actions workflow 'build-renpy-ios.yml'."
        default:
            return "Engine ready."
        }
    }
}
