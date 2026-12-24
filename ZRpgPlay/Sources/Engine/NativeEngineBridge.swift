import Foundation
import QuartzCore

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

    static var isEasyRPGLinked: Bool {
        #if ZRPG_HAS_EASYRPG
        return true
        #else
        return false
        #endif
    }

    static var isLibretroLinked: Bool {
        #if ZRPG_HAS_LIBRETRO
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
        case .rpgMaker2k:
            if isEasyRPGLinked {
                return "EasyRPG Player (arm64-apple-ios) is linked and ready! Tap Launch to run this RPG Maker 2000/2003 game."
            }
            return "RPG Maker 2000/2003 game detected! EasyRPG Player bridge is wired; run build-easyrpg-ios.yml to compile & link the ARM64 static lib."
        case .psx:
            if isLibretroLinked {
                return "PlayStation 1 (PSX) game detected! Put optional scph5501.bin in Files → On My iPhone → PocketRealm → BIOS (built-in HLE fallback works too). PCSX-ReARMed multi-core linking is next."
            }
            return "PlayStation 1 (PSX) game detected (.chd/.pbp/.m3u/.cue/.bin/.iso)! Run build-pcsx-ios.yml to compile PCSX-ReARMed (no-JIT ARM64)."
        case .gamecube:
            if isLibretroLinked {
                return JITHelper.isJITEnabled
                    ? "GameCube (Dolphin) ready with JIT active!"
                    : "GameCube (Dolphin) ready! Tap Enable JIT (StikJIT) for full-speed 3D performance."
            }
            return "GameCube ROM detected (.rvz/.gcm/.ciso/.gcz)! Run build-dolphin-ios.yml to compile Dolphin."
        case .n64:
            if isLibretroLinked {
                return JITHelper.isJITEnabled
                    ? "Nintendo 64 (Mupen64Plus-Next) ready with JIT active!"
                    : "Nintendo 64 ready! Tap Enable JIT (StikJIT) for smoothest 3D performance."
            }
            return "Nintendo 64 ROM detected (.n64/.z64/.v64)! Run build-n64-ios.yml to compile Mupen64Plus-Next."
        case .psp:
            if isLibretroLinked {
                return JITHelper.isJITEnabled
                    ? "PSP (PPSSPP) ready with JIT active!"
                    : "PSP (PPSSPP) ready! Tap Enable JIT (StikJIT) for full-speed 3D performance."
            }
            return "PSP ROM detected (.cso/.iso)! Run build-psp-ios.yml to compile PPSSPP."
        case .retro:
            if isLibretroLinked {
                return "libretro frontend is linked and ready!"
            }
            return "Retro console ROM detected (GBA/SNES/NES/PS1/NDS)! libretro bridge is wired; run build-libretro-ios.yml to compile & link cores (mGBA first)."
        case .renpy:
            if isRenPyLinked {
                return "Ren'Py 8 native engine is linked and ready!"
            }
            return "Ren'Py visual novel detected! Native Ren'Py 8 iOS engine is next on the roadmap (build-renpy-ios.yml)."
        default:
            return "Engine ready."
        }
    }

    /// Writes a crisp, iPhone-tuned `mkxp.json` inside RPG Maker XP/VX/VX Ace game folders if missing.
    static func ensureMKXPConfig(in gameURL: URL) {
        let configURL = gameURL.appendingPathComponent("mkxp.json")
        guard !FileManager.default.fileExists(atPath: configURL.path) else { return }

        let fm = FileManager.default
        let dataURL = gameURL.appendingPathComponent("Data", isDirectory: true)
        var rgssVersion = 3 // default VX Ace
        if fm.fileExists(atPath: dataURL.appendingPathComponent("System.rxdata").path) {
            rgssVersion = 1 // XP
        } else if fm.fileExists(atPath: dataURL.appendingPathComponent("System.rvdata").path) {
            rgssVersion = 2 // VX
        } else if fm.fileExists(atPath: dataURL.appendingPathComponent("System.rvdata2").path) {
            rgssVersion = 3 // VX Ace
        }

        let json: [String: Any] = [
            "rgssVersion": rgssVersion,
            "fixedAspectRatio": true,
            "smoothScaling": 1,
            "frameSkip": false,
            "vsync": true,
            "enableReset": true,
            "fullscreen": false,
            "syncToRefreshrate": true,
            "fixedFramerate": 60,
            "defScreenW": rgssVersion == 1 ? 640 : 544,
            "defScreenH": rgssVersion == 1 ? 480 : 416
        ]

        if let data = try? JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: configURL, options: .atomic)
        }
    }

    static func launchMKXPZ(gameURL: URL, saveURL: URL, completion: @escaping (Int32) -> Void) {
        ensureMKXPConfig(in: gameURL)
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

    static func launchRenPy(gameURL: URL, saveURL: URL, completion: @escaping (Int32) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let result = gameURL.path.withCString { gamePtr in
                saveURL.path.withCString { savePtr in
                    zrpg_renpy_run_game(gamePtr, savePtr)
                }
            }
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }

    static func stopRenPy() {
        zrpg_renpy_stop()
    }

    static func sendRenPyKey(down: Bool, code: String) {
        code.withCString { ptr in
            zrpg_renpy_send_key(down ? 1 : 0, ptr)
        }
    }

    static func launchEasyRPG(gameURL: URL, saveURL: URL, completion: @escaping (Int32) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let result = gameURL.path.withCString { gamePtr in
                saveURL.path.withCString { savePtr in
                    zrpg_easyrpg_run_game(gamePtr, savePtr)
                }
            }
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }

    static func stopEasyRPG() {
        zrpg_easyrpg_stop()
    }

    static func sendEasyRPGKey(down: Bool, code: String) {
        code.withCString { ptr in
            zrpg_easyrpg_send_key(down ? 1 : 0, ptr)
        }
    }

    static func sendTouch(engine: GameEngine, phase: Int32, x: Float, y: Float) {
        switch engine {
        case .rpgMakerXP:
            zrpg_mkxpz_send_touch(phase, x, y)
        case .renpy:
            zrpg_renpy_send_touch(phase, x, y)
        default:
            break
        }
    }

    static func launchLibretro(romURL: URL, saveURL: URL, coreHint: String, completion: @escaping (Int32) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let result = romURL.path.withCString { romPtr in
                saveURL.path.withCString { savePtr in
                    coreHint.withCString { corePtr in
                        zrpg_libretro_run_rom(romPtr, savePtr, corePtr)
                    }
                }
            }
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }

    static func stopLibretro() {
        zrpg_libretro_stop()
    }

    static func sendLibretroButton(down: Bool, code: String) {
        code.withCString { ptr in
            zrpg_libretro_send_button(down ? 1 : 0, ptr)
        }
    }

    static func setLibretroAnalog(index: Int32, x: Int32, y: Int32) {
        zrpg_libretro_set_analog(index, x, y)
    }

    static func setLibretroVideoLayer(_ layer: CALayer?) {
        if let layer {
            zrpg_libretro_set_video_layer(Unmanaged.passUnretained(layer).toOpaque())
        } else {
            zrpg_libretro_set_video_layer(nil)
        }
    }

    static func setLibretroShaderMode(_ filter: ScreenFilter) {
        let mode: UInt32
        switch filter {
        case .none, .crisp: mode = 0
        case .smooth: mode = 1
        case .warmCRT: mode = 2
        }
        zrpg_libretro_set_shader_mode(mode)
    }

    static func setLibretroSpeed(_ multiplier: Double) {
        zrpg_libretro_set_speed(multiplier)
    }

    @discardableResult
    static func saveLibretroState(slot: Int) -> Bool {
        zrpg_libretro_save_state(Int32(slot)) == 0
    }

    @discardableResult
    static func loadLibretroState(slot: Int) -> Bool {
        zrpg_libretro_load_state(Int32(slot)) == 0
    }

    static func resetLibretro() {
        zrpg_libretro_reset()
    }

    /// Reads an existing `mkxp.json` config (or defaults) for quick in-app editing.
    static func readMKXPSettings(in gameURL: URL) -> (smoothScaling: Bool, frameSkip: Bool, fixedFramerate: Int) {
        let configURL = gameURL.appendingPathComponent("mkxp.json")
        guard let data = try? Data(contentsOf: configURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return (true, false, 60)
        }
        let smooth = (json["smoothScaling"] as? Int ?? 1) != 0
        let skip = (json["frameSkip"] as? Bool) ?? false
        let fps = (json["fixedFramerate"] as? Int) ?? 60
        return (smooth, skip, fps)
    }

    static func updateMKXPSettings(in gameURL: URL, smoothScaling: Bool, frameSkip: Bool, fixedFramerate: Int) {
        ensureMKXPConfig(in: gameURL)
        let configURL = gameURL.appendingPathComponent("mkxp.json")
        var json: [String: Any] = [:]
        if let data = try? Data(contentsOf: configURL),
           let existing = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            json = existing
        }
        json["smoothScaling"] = smoothScaling ? 1 : 0
        json["frameSkip"] = frameSkip
        json["fixedFramerate"] = fixedFramerate
        if let out = try? JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys]) {
            try? out.write(to: configURL, options: .atomic)
        }
    }
}
