import Foundation
import QuartzCore
import CoreHaptics
import GameController

struct CoreOptionItem: Codable, Identifiable, Equatable, Sendable {
    let key: String
    let desc: String
    var value: String
    let values: [String]
    var id: String { key }
}

private final class LibretroRumbleHandler: @unchecked Sendable {
    static let shared = LibretroRumbleHandler()
    private var engine: CHHapticEngine?
    private var lastFire: CFAbsoluteTime = 0

    func trigger(strength: UInt16) {
        let norm = Float(strength) / 65535.0
        guard norm > 0.05 else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let now = CFAbsoluteTimeGetCurrent()
            guard now - self.lastFire > 0.06 else { return }
            self.lastFire = now
            self.playHaptic(intensity: min(1.0, max(0.15, norm)))
        }
    }

    private func playHaptic(intensity: Float) {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        if engine == nil {
            let created = try? CHHapticEngine()
            created?.resetHandler = { [weak self] in
                DispatchQueue.main.async { self?.engine = nil }
            }
            created?.stoppedHandler = { [weak self] _ in
                DispatchQueue.main.async { self?.engine = nil }
            }
            engine = created
            do {
                try engine?.start()
            } catch {
                EngineLogger.shared.log("[Haptics] CHHapticEngine start error: \(error.localizedDescription)")
                engine = nil
            }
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
        do {
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
        } catch {
            EngineLogger.shared.log("[Haptics] Playback failed: \(error.localizedDescription)")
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

    static var isAnyNativeEngineLinked: Bool {
        isMKXPZLinked || isRenPyLinked || isEasyRPGLinked || isLibretroLinked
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
                return "PlayStation 1 (PSX) game detected! Put optional scph5501.bin in Files → On My iPhone → PocketRealm → BIOS (built-in HLE fallback works too)."
            }
            return "PlayStation 1 (PSX) game detected (.chd/.pbp/.m3u/.cue/.bin/.iso)! Run build-pcsx-ios.yml to compile PCSX-ReARMed (no-JIT ARM64)."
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
        case .arcade, .dos, .pce:
            return isLibretroLinked ? "\(engine.displayName) core linked and ready!" : "\(engine.displayName) game detected! Libretro bridge is wired."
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
                if let sub = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles) {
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
        if let rootEntries = try? fm.contentsOfDirectory(at: gameURL, includingPropertiesForKeys: nil, options: .skipsHiddenFiles) {
            if let archive = rootEntries.first(where: { archiveExts.contains($0.pathExtension.lowercased()) }) {
                let ext = archive.pathExtension.lowercased()
                if !fm.fileExists(atPath: dataURL.appendingPathComponent("System.rxdata").path) &&
                   !fm.fileExists(atPath: dataURL.appendingPathComponent("System.rvdata").path) &&
                   !fm.fileExists(atPath: dataURL.appendingPathComponent("System.rvdata2").path) {
                    if ext == "rgssad" { rgssVersion = 1 }
                    else if ext == "rgss2a" { rgssVersion = 2 }
                    else if ext == "rgss3a" { rgssVersion = 3 }
                }
                let base = archive.deletingPathExtension().lastPathComponent
                if !base.isEmpty {
                    detectedExecName = base
                }
            }
        }

        if fm.fileExists(atPath: configURL.path),
           var existing = readMKXPJSON(at: configURL) {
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
            if changed {
                _ = writeMKXPJSON(existing, to: configURL, context: "updating mkxp.json")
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

        if writeMKXPJSON(json, to: configURL, context: "creating mkxp.json") {
            EngineLogger.shared.log("[mkxp-z] Created mkxp.json (RGSS\(rgssVersion))")
        }
    }

    static func installFallbackFontIfNeeded(in gameURL: URL) {
        let fm = FileManager.default
        let fontsDir = gameURL.appendingPathComponent("Fonts", isDirectory: true)
        do {
            try fm.createDirectory(at: fontsDir, withIntermediateDirectories: true)
        } catch {
            EngineLogger.shared.log("[mkxp-z] Failed to create Fonts directory: \(error.localizedDescription)")
        }
        let destFont = fontsDir.appendingPathComponent("FallbackFont.ttf")
        guard !fm.fileExists(atPath: destFont.path) else { return }
        if let srcFont = Bundle.main.url(forResource: "FallbackFont", withExtension: "ttf", subdirectory: "Fonts")
            ?? Bundle.main.url(forResource: "FallbackFont", withExtension: "ttf") {
            do {
                try fm.copyItem(at: srcFont, to: destFont)
                EngineLogger.shared.log("[mkxp-z] Installed FallbackFont.ttf")
            } catch {
                EngineLogger.shared.log("[mkxp-z] Failed to install FallbackFont.ttf: \(error.localizedDescription)")
            }
        }
    }

    static func launchMKXPZ(gameURL: URL, saveURL: URL, completion: @escaping (Int32) -> Void) {
        do {
            try FileManager.default.createDirectory(at: saveURL, withIntermediateDirectories: true)
        } catch {
            EngineLogger.shared.log("[mkxp-z] Failed to create save directory: \(error.localizedDescription)")
        }
        installFallbackFontIfNeeded(in: gameURL)
        ensureMKXPConfig(in: gameURL)
        // SDL2 on iOS creates its UIWindow/CADisplayLink and pumps UIKit events on the main thread.
        EngineLogger.shared.log("[mkxp-z] Launching \(gameURL.lastPathComponent)")
        DispatchQueue.main.async {
            let result = gameURL.path.withCString { gamePtr in
                saveURL.path.withCString { savePtr in
                    zrpg_mkxpz_run_game(gamePtr, savePtr)
                }
            }
            EngineLogger.shared.log("[mkxp-z] Exited with code \(result)")
            completion(result)
        }
    }

    static func stopMKXPZ() {
        EngineLogger.shared.log("[mkxp-z] Stop requested")
        zrpg_mkxpz_stop()
    }

    static func sendKey(down: Bool, code: String) {
        guard !code.isEmpty else { return }
        code.withCString { ptr in
            zrpg_mkxpz_send_key(down ? 1 : 0, ptr)
        }
    }

    static func evalMKXPZRuby(_ script: String, completion: @escaping (String, Bool) -> Void) {
        guard !script.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            completion("", false)
            return
        }
        script.withCString { ptr in
            zrpg_mkxpz_eval_ruby(ptr) { res, isErr in
                completion(res ?? "", isErr)
            }
        }
    }

    static func launchRenPy(gameURL: URL, saveURL: URL, completion: @escaping (Int32) -> Void) {
        EngineLogger.shared.log("[RenPy] Launching \(gameURL.lastPathComponent)")
        DispatchQueue.global(qos: .userInitiated).async {
            let result = gameURL.path.withCString { gamePtr in
                saveURL.path.withCString { savePtr in
                    zrpg_renpy_run_game(gamePtr, savePtr)
                }
            }
            EngineLogger.shared.log("[RenPy] Exited with code \(result)")
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }

    static func stopRenPy() {
        EngineLogger.shared.log("[RenPy] Stop requested")
        zrpg_renpy_stop()
    }

    static func sendRenPyKey(down: Bool, code: String) {
        guard !code.isEmpty else { return }
        code.withCString { ptr in
            zrpg_renpy_send_key(down ? 1 : 0, ptr)
        }
    }

    static func configureEasyRPGRTP() {
        let fm = FileManager.default
        guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let rtpRoot = docs.appendingPathComponent("RTP", isDirectory: true)

        let specs: [(env: String, candidates: [String])] = [
            ("RPG2K_RTP_PATH", ["RPG2000", "2000", "RPG Maker 2000"]),
            ("RPG2K3_RTP_PATH", ["RPG2003", "2003", "RPG Maker 2003"])
        ]
        for spec in specs {
            let match = spec.candidates
                .map { rtpRoot.appendingPathComponent($0, isDirectory: true) }
                .first { fm.fileExists(atPath: $0.path) }
            if let match {
                setenv(spec.env, match.path, 1)
                EngineLogger.shared.log("[EasyRPG] \(spec.env)=\(match.lastPathComponent)")
            } else {
                unsetenv(spec.env)
            }
        }
    }

    static func launchEasyRPG(gameURL: URL, saveURL: URL, completion: @escaping (Int32) -> Void) {
        configureEasyRPGRTP()
        // SDL2 on iOS requires main-thread UIWindow/event pump.
        EngineLogger.shared.log("[EasyRPG] Launching \(gameURL.lastPathComponent)")
        DispatchQueue.main.async {
            let result = gameURL.path.withCString { gamePtr in
                saveURL.path.withCString { savePtr in
                    zrpg_easyrpg_run_game(gamePtr, savePtr)
                }
            }
            EngineLogger.shared.log("[EasyRPG] Exited with code \(result)")
            completion(result)
        }
    }

    static func stopEasyRPG() {
        EngineLogger.shared.log("[EasyRPG] Stop requested")
        zrpg_easyrpg_stop()
    }

    static func sendEasyRPGKey(down: Bool, code: String) {
        guard !code.isEmpty else { return }
        code.withCString { ptr in
            zrpg_easyrpg_send_key(down ? 1 : 0, ptr)
        }
    }

    static func sendTouch(engine: GameEngine, phase: Int32, x: Float, y: Float) {
        guard x.isFinite, y.isFinite else { return }
        let cx = max(0.0, min(1.0, x))
        let cy = max(0.0, min(1.0, y))
        switch engine {
        case .rpgMakerXP:
            zrpg_mkxpz_send_touch(phase, cx, cy)
        case .renpy:
            zrpg_renpy_send_touch(phase, cx, cy)
        default:
            break
        }
    }

    static func launchLibretro(romURL: URL, saveURL: URL, coreHint: String, completion: @escaping (Int32) -> Void) {
        EngineLogger.shared.log("[Libretro] Launching \(romURL.lastPathComponent) (core=\(coreHint))")
        DispatchQueue.global(qos: .userInitiated).async {
            let result = romURL.path.withCString { romPtr in
                saveURL.path.withCString { savePtr in
                    coreHint.withCString { corePtr in
                        zrpg_libretro_run_rom(romPtr, savePtr, corePtr)
                    }
                }
            }
            EngineLogger.shared.log("[Libretro] Exited with code \(result)")
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }

    static func stopLibretro() {
        EngineLogger.shared.log("[Libretro] Stop requested")
        zrpg_libretro_stop()
    }

    static func sendLibretroButton(down: Bool, code: String, port: Int32 = 0) {
        guard !code.isEmpty else { return }
        code.withCString { ptr in
            zrpg_libretro_send_button_port(port, down ? 1 : 0, ptr)
        }
    }

    static func setLibretroAnalog(index: Int32, x: Int32, y: Int32, port: Int32 = 0) {
        let cx = max(-32767, min(32767, x))
        let cy = max(-32767, min(32767, y))
        zrpg_libretro_set_analog_port(port, index, cx, cy)
    }

    static func setLibretroPaused(_ paused: Bool) {
        zrpg_libretro_set_paused(paused ? 1 : 0)
    }

    static func stepLibretroFrame() {
        zrpg_libretro_step_frame()
    }

    static func setLibretroVolume(_ gain: Double) {
        let clamped = gain.isFinite ? max(0.0, min(2.0, gain)) : 1.0
        zrpg_libretro_set_volume(Float(clamped))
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
        let clamped = multiplier.isFinite ? max(0.5, min(8.0, multiplier)) : 1.0
        zrpg_libretro_set_speed(clamped)
    }

    @discardableResult
    static func saveLibretroState(slot: Int) -> Bool {
        let safeSlot = max(0, slot)
        let ok = zrpg_libretro_save_state(Int32(safeSlot)) == 0
        EngineLogger.shared.log("[Libretro] Save state slot \(safeSlot): \(ok ? "OK" : "FAIL")")
        return ok
    }

    @discardableResult
    static func loadLibretroState(slot: Int) -> Bool {
        let safeSlot = max(0, slot)
        let ok = zrpg_libretro_load_state(Int32(safeSlot)) == 0
        EngineLogger.shared.log("[Libretro] Load state slot \(safeSlot): \(ok ? "OK" : "FAIL")")
        return ok
    }

    static func resetLibretro() {
        EngineLogger.shared.log("[Libretro] Core reset requested")
        zrpg_libretro_reset()
    }

    static func setLibretroRewinding(_ active: Bool) {
        zrpg_libretro_set_rewinding(active ? 1 : 0)
    }

    static func setLibretroCheat(index: UInt32, enabled: Bool, code: String) {
        guard !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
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
        guard !jsonStr.isEmpty, let data = jsonStr.data(using: .utf8),
              let items = try? JSONDecoder().decode([CoreOptionItem].self, from: data) else {
            EngineLogger.shared.log("[Libretro] Failed to decode core options JSON")
            return []
        }
        return items
    }

    static func setLibretroOption(key: String, value: String) {
        guard !key.isEmpty else { return }
        key.withCString { kPtr in
            value.withCString { vPtr in
                zrpg_libretro_set_option(kPtr, vPtr)
            }
        }
    }

    static func setLibretroResolutionScale(_ scale: Int) {
        let clamped = max(1, min(4, scale))
        zrpg_libretro_set_resolution_scale(Int32(clamped))
    }

    static func setLibretroPointer(down: Bool, x: Int32, y: Int32) {
        let cx = max(-32767, min(32767, x))
        let cy = max(-32767, min(32767, y))
        zrpg_libretro_set_pointer(down ? 1 : 0, cx, cy)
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
            EngineLogger.shared.log("[RA] Synced credentials for \(ra.username)")
            ra.username.withCString { uPtr in
                ra.apiKey.withCString { kPtr in
                    zrpg_libretro_set_ra_credentials(uPtr, kPtr)
                }
            }
        } else {
            zrpg_libretro_set_ra_credentials(nil, nil)
            EngineLogger.shared.log("[RA] Cleared session credentials")
        }
    }

    private static func readMKXPJSON(at configURL: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: configURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return json
    }

    @discardableResult
    private static func writeMKXPJSON(_ json: [String: Any], to configURL: URL, context: String) -> Bool {
        guard let out = try? JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) else {
            return false
        }
        do {
            try out.write(to: configURL, options: .atomic)
            return true
        } catch {
            EngineLogger.shared.log("[mkxp-z] Failed \(context): \(error.localizedDescription)")
            return false
        }
    }

    /// Reads an existing `mkxp.json` config (or defaults) for quick in-app editing.
    static func readMKXPSettings(in gameURL: URL) -> (smoothScaling: Bool, frameSkip: Bool, fixedFramerate: Int) {
        let configURL = gameURL.appendingPathComponent("mkxp.json")
        guard let json = readMKXPJSON(at: configURL) else {
            return (true, false, 60)
        }
        let smooth: Bool
        if let intVal = json["smoothScaling"] as? Int {
            smooth = intVal != 0
        } else if let boolVal = json["smoothScaling"] as? Bool {
            smooth = boolVal
        } else {
            smooth = true
        }
        let skip = (json["frameSkip"] as? Bool) ?? false
        let rawFPS = (json["fixedFramerate"] as? Int) ?? 60
        let fps = max(15, min(120, rawFPS))
        return (smooth, skip, fps)
    }

    static func updateMKXPSettings(in gameURL: URL, smoothScaling: Bool, frameSkip: Bool, fixedFramerate: Int) {
        ensureMKXPConfig(in: gameURL)
        let configURL = gameURL.appendingPathComponent("mkxp.json")
        var json = readMKXPJSON(at: configURL) ?? [:]
        json["smoothScaling"] = smoothScaling ? 1 : 0
        json["frameSkip"] = frameSkip
        json["fixedFramerate"] = max(15, min(120, fixedFramerate))
        if writeMKXPJSON(json, to: configURL, context: "writing mkxp.json") {
            EngineLogger.shared.log("[mkxp-z] Updated mkxp.json (smooth=\(smoothScaling), skip=\(frameSkip), fps=\(json["fixedFramerate"] ?? fixedFramerate))")
        }
    }
}
