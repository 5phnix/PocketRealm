import Foundation

/// Runtime hook for native (non-WebView) game engines linked as iOS static frameworks:
/// - RPG Maker XP / VX / VX Ace via `mkxp-z` (SDL2 + MRI Ruby 3.3 + OpenGL ES 3 + OpenAL Soft)
/// - Ren'Py visual novels via Ren'Py 8 (CPython 3 + pygame_sdl2 + SDL2)
enum NativeEngineBridge {
    static var isMKXPZLinked: Bool {
        #if ZRPG_HAS_MKXPZ
        return true
        #else
        return false
        #endif
    }

    static var isRenPyLinked: Bool {
        #if ZRPG_HAS_RENPY
        return true
        #else
        return false
        #endif
    }

    static func statusMessage(for engine: GameEngine) -> String {
        switch engine {
        case .rpgMakerXP:
            if isMKXPZLinked {
                return "mkxp-z native engine (arm64-apple-ios) is linked and ready! Tap Launch to run this RPG Maker XP / VX / VX Ace game natively."
            }
            return "RPG Maker XP/VX/VX Ace game detected! Native mkxp-z is linked on iPhone device builds (arm64-apple-ios)."
        case .renpy:
            if isRenPyLinked {
                return "Ren'Py 8 native engine is linked and ready!"
            }
            return "Ren'Py visual novel detected! Native Ren'Py 8 iOS engine is next on the roadmap (build-renpy-ios.yml)."
        default:
            return "Engine ready."
        }
    }

    static func launchMKXPZ(gameURL: URL, saveURL: URL, completion: @escaping (Int32) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let result = gameURL.path.withCString { gamePtr in
                saveURL.path.withCString { savePtr in
                    zrpg_mkxpz_run_game(gamePtr, savePtr)
                }
            }
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }

    static func stopMKXPZ() {
        zrpg_mkxpz_stop()
    }

    static func sendKey(down: Bool, code: String) {
        code.withCString { ptr in
            zrpg_mkxpz_send_key(down ? 1 : 0, ptr)
        }
    }
}
