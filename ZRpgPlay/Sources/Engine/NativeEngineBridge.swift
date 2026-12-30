import Foundation
import QuartzCore
import CoreHaptics
import GameController

struct CoreOptionItem: Codable, Identifiable, Equatable {
    let key: String
    let desc: String
    var value: String
    let values: [String]
    var id: String { key }
}

private final class LibretroRumbleHandler {
    static let shared = LibretroRumbleHandler()
    private var engine: CHHapticEngine?
    private var lastFire: CFAbsoluteTime = 0

    func trigger(strength: UInt16) {
        let norm = Float(strength) / 65535.0
        guard norm > 0.05 else { return }
        let now = CFAbsoluteTimeGetCurrent()
        guard now - lastFire > 0.06 else { return }
        lastFire = now

        DispatchQueue.main.async { [weak self] in
            self?.playHaptic(intensity: min(1.0, max(0.15, norm)))
        }
    }

    private func playHaptic(intensity: Float) {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        if engine == nil {
            engine = try? CHHapticEngine()
            try? engine?.start()
        }
        guard let engine else { return }
        let event = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.45)
            ],
            relativeTime: 0
        )
        if let pattern = try? CHHapticPattern(events: [event], parameters: []),
           let player = try? engine.makePlayer(with: pattern) {
            try? player.start(atTime: 0)
        }
    }
}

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
        case .wii:
            if isLibretroLinked {
                return JITHelper.isJITEnabled
                    ? "Nintendo Wii (Dolphin) ready with JIT + Touch IR Pointer!"
                    : "Nintendo Wii (Dolphin) ready! Tap Enable JIT (StikJIT) for full-speed 3D performance."
            }
            return "Wii ROM detected (.wbfs/.rvz/.iso)! Powered by Dolphin."
        case .ps2:
            if isLibretroLinked {
                return JITHelper.isJITEnabled
                    ? "PlayStation 2 (Play!) ready with JIT active!"
                    : "PlayStation 2 (Play!) ready! Tap Enable JIT (StikJIT) for best 3D performance."
            }
            return "PS2 disc detected (.iso/.chd)! Run build-ps2-ios.yml to compile Play!."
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
        case .dreamcast:
            if isLibretroLinked {
                let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                let hasDCBios = docs.map {
                    FileManager.default.fileExists(atPath: $0.appendingPathComponent("BIOS/dc/dc_boot.bin").path)
                } ?? false
                let biosNote = hasDCBios ? "" : " (Optional: add dc_boot.bin in BIOS/dc for full boot animation.)"
                return (JITHelper.isJITEnabled
                    ? "Dreamcast (Flycast) ready with JIT active!"
                    : "Dreamcast (Flycast) ready! Tap Enable JIT (StikJIT) for full-speed 3D performance.") + biosNote
            }
            return "Dreamcast ROM detected (.cdi/.gdi/.chd)! Run build-flycast-ios.yml to compile Flycast."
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

    /// Resolves installed RPG Maker RTP directories under `Documents/RTP/` for the given RGSS version
    /// (1 = XP, 2 = VX, 3 = VX Ace).
    static func rtpSearchPaths(for rgssVersion: Int) -> [String] {
        let fm = FileManager.default
        guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return [] }
        let rtpRoot = docs.appendingPathComponent("RTP", isDirectory: true)

        let candidates: [String]
        switch rgssVersion {
        case 1:
            candidates = ["RPGXP", "XP", "RPG Maker XP"]
        case 2:
            candidates = ["RPGVX", "VX", "RPG Maker VX"]
        default:
            candidates = ["RPGVXAce", "VXAce", "RPGVXACE", "RPG Maker VX Ace"]
        }

        var paths: [String] = []
        for name in candidates {
            let dir = rtpRoot.appendingPathComponent(name, isDirectory: true)
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: dir.path, isDirectory: &isDir), isDir.boolValue {
                let resolved = dir.resolvingSymlinksInPath().path
                if !paths.contains(resolved) {
                    paths.append(resolved)
                }
                // Also include any direct subfolder that contains Graphics/ or Audio/
                if let sub = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey]) {
                    for child in sub where !child.lastPathComponent.hasPrefix(".") {
                        let childGraphics = child.appendingPathComponent("Graphics", isDirectory: true)
                        let childAudio = child.appendingPathComponent("Audio", isDirectory: true)
                        if fm.fileExists(atPath: childGraphics.path) || fm.fileExists(atPath: childAudio.path) {
                            let childResolved = child.resolvingSymlinksInPath().path
                            if !paths.contains(childResolved) {
                                paths.append(childResolved)
                            }
                        }
                    }
                }
            }
        }

        // Also allow dropping Graphics/ or Audio/ directly into Documents/RTP/
        let directGraphics = rtpRoot.appendingPathComponent("Graphics", isDirectory: true)
        let directAudio = rtpRoot.appendingPathComponent("Audio", isDirectory: true)
        if fm.fileExists(atPath: directGraphics.path) || fm.fileExists(atPath: directAudio.path) {
            let resolvedRoot = rtpRoot.resolvingSymlinksInPath().path
            if !paths.contains(resolvedRoot) {
                paths.append(resolvedRoot)
            }
        }

        return paths
    }

    /// Writes or updates `mkxp.json` inside RPG Maker XP/VX/VX Ace game folders,
    /// keeping iPhone defaults and refreshing external `"RTP"` search paths.
    static func ensureMKXPConfig(in gameURL: URL) {
        let configURL = gameURL.appendingPathComponent("mkxp.json")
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

        let detectedRTP = rtpSearchPaths(for: rgssVersion)

        // Detect custom-named encrypted archive (e.g. "MyGame.rgss3a" instead of "Game.rgss3a")
        let archiveExts = ["rgss3a", "rgss2a", "rgssad"]
        var detectedExecName: String? = nil
        if let rootEntries = try? fm.contentsOfDirectory(at: gameURL, includingPropertiesForKeys: nil) {
            if let archive = rootEntries.first(where: { archiveExts.contains($0.pathExtension.lowercased()) }) {
                let base = archive.deletingPathExtension().lastPathComponent
                if !base.isEmpty {
                    detectedExecName = base
                }
            }
        }

        if fm.fileExists(atPath: configURL.path),
           let data = try? Data(contentsOf: configURL),
           var existing = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            var changed = false
            if (existing["allowSymlinks"] as? Bool) != true {
                existing["allowSymlinks"] = true
                changed = true
            }
            if (existing["gameFolder"] as? String) != gameURL.path {
                existing["gameFolder"] = gameURL.path
                changed = true
            }
            if let exec = detectedExecName, (existing["execName"] as? String) != exec {
                existing["execName"] = exec
                changed = true
            }
            // Refresh managed Documents/RTP paths (container UUID can change across reinstalls)
            // while preserving any relative or custom RTP entries shipped with the game.
            let oldRTP = (existing["RTP"] as? [String]) ?? []
            let customRTP = oldRTP.filter { !$0.contains("/Documents/RTP") }
            var mergedRTP = customRTP
            for path in detectedRTP where !mergedRTP.contains(path) {
                mergedRTP.append(path)
            }
            if mergedRTP != oldRTP {
                if mergedRTP.isEmpty {
                    existing.removeValue(forKey: "RTP")
                } else {
                    existing["RTP"] = mergedRTP
                }
                changed = true
            }
            if changed, let out = try? JSONSerialization.data(withJSONObject: existing, options: [.prettyPrinted, .sortedKeys]) {
                try? out.write(to: configURL, options: .atomic)
            }
            return
        }

        var json: [String: Any] = [
            "rgssVersion": rgssVersion,
            "gameFolder": gameURL.path,
            "allowSymlinks": true,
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
        if let exec = detectedExecName {
            json["execName"] = exec
        }
        if !detectedRTP.isEmpty {
            json["RTP"] = detectedRTP
        }

        if let data = try? JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: configURL, options: .atomic)
        }
    }

    static func launchMKXPZ(gameURL: URL, saveURL: URL, completion: @escaping (Int32) -> Void) {
        ensureMKXPConfig(in: gameURL)
        // SDL2 on iOS creates its UIWindow/CADisplayLink and pumps UIKit events on the main thread.
        DispatchQueue.main.async {
            let result = gameURL.path.withCString { gamePtr in
                saveURL.path.withCString { savePtr in
                    zrpg_mkxpz_run_game(gamePtr, savePtr)
                }
            }
            completion(result)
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

    static func evalMKXPZRuby(_ script: String, completion: @escaping (String, Bool) -> Void) {
        script.withCString { ptr in
            zrpg_mkxpz_eval_ruby(ptr) { res, isErr in
                completion(res ?? "", isErr)
            }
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

    static func configureEasyRPGRTP() {
        let fm = FileManager.default
        guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let rtpRoot = docs.appendingPathComponent("RTP", isDirectory: true)

        let rtp2k = ["RPG2000", "2000", "RPG Maker 2000"]
            .map { rtpRoot.appendingPathComponent($0, isDirectory: true) }
            .first { fm.fileExists(atPath: $0.path) }
        if let rtp2k {
            setenv("RPG2K_RTP_PATH", rtp2k.path, 1)
        }

        let rtp2k3 = ["RPG2003", "2003", "RPG Maker 2003"]
            .map { rtpRoot.appendingPathComponent($0, isDirectory: true) }
            .first { fm.fileExists(atPath: $0.path) }
        if let rtp2k3 {
            setenv("RPG2K3_RTP_PATH", rtp2k3.path, 1)
        }
    }

    static func launchEasyRPG(gameURL: URL, saveURL: URL, completion: @escaping (Int32) -> Void) {
        configureEasyRPGRTP()
        // SDL2 on iOS requires main-thread UIWindow/event pump.
        DispatchQueue.main.async {
            let result = gameURL.path.withCString { gamePtr in
                saveURL.path.withCString { savePtr in
                    zrpg_easyrpg_run_game(gamePtr, savePtr)
                }
            }
            completion(result)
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

    static func sendLibretroButton(down: Bool, code: String, port: Int32 = 0) {
        code.withCString { ptr in
            zrpg_libretro_send_button_port(port, down ? 1 : 0, ptr)
        }
    }

    static func setLibretroAnalog(index: Int32, x: Int32, y: Int32, port: Int32 = 0) {
        zrpg_libretro_set_analog_port(port, index, x, y)
    }

    static func setLibretroPaused(_ paused: Bool) {
        zrpg_libretro_set_paused(paused ? 1 : 0)
    }

    static func stepLibretroFrame() {
        zrpg_libretro_step_frame()
    }

    static func setLibretroVolume(_ gain: Double) {
        zrpg_libretro_set_volume(Float(gain))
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
        case .lcdGrid: mode = 3
        case .hdSmooth: mode = 4
        case .dmgGreen: mode = 5
        case .sharpBilinear: mode = 6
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

    static func setLibretroRewinding(_ active: Bool) {
        zrpg_libretro_set_rewinding(active ? 1 : 0)
    }

    static func setLibretroCheat(index: UInt32, enabled: Bool, code: String) {
        code.withCString { ptr in
            zrpg_libretro_set_cheat(index, enabled ? 1 : 0, ptr)
        }
    }

    static func resetLibretroCheats() {
        zrpg_libretro_reset_cheats()
    }

    static func getLibretroOptions() -> [CoreOptionItem] {
        guard let cStr = zrpg_libretro_get_options_json() else { return [] }
        let jsonStr = String(cString: cStr)
        guard let data = jsonStr.data(using: .utf8),
              let items = try? JSONDecoder().decode([CoreOptionItem].self, from: data) else {
            return []
        }
        return items
    }

    static func setLibretroOption(key: String, value: String) {
        key.withCString { kPtr in
            value.withCString { vPtr in
                zrpg_libretro_set_option(kPtr, vPtr)
            }
        }
    }

    static func setLibretroResolutionScale(_ scale: Int) {
        zrpg_libretro_set_resolution_scale(Int32(scale))
    }

    static func setLibretroPointer(down: Bool, x: Int32, y: Int32) {
        zrpg_libretro_set_pointer(down ? 1 : 0, x, y)
    }

    static func installLibretroRumbleHandler(_ enabled: Bool) {
        if enabled {
            zrpg_libretro_set_rumble_callback { _, _, strength in
                LibretroRumbleHandler.shared.trigger(strength: strength)
            }
        } else {
            zrpg_libretro_set_rumble_callback(nil)
        }
    }

    static func syncRetroAchievementsSession() {
        let ra = RetroAchievementsManager.shared
        if ra.isConfigured {
            ra.username.withCString { uPtr in
                ra.apiKey.withCString { kPtr in
                    zrpg_libretro_set_ra_credentials(uPtr, kPtr)
                }
            }
        } else {
            zrpg_libretro_set_ra_credentials(nil, nil)
        }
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
