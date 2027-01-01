import Foundation
import Compression

struct DetectedKeyProfile: Equatable {
    let profileName: String
    let reason: String
    let mappings: [GamepadMapping]
}

enum KeyMappingDetector {
    static func detect(for engine: GameEngine, at gameRoot: URL) -> DetectedKeyProfile {
        switch engine {
        case .rpgMakerMZ, .rpgMakerMV:
            return detectRPGMakerWeb(engine: engine, at: gameRoot)
        case .rpgMakerXP:
            return detectRPGMakerNative(at: gameRoot)
        case .rpgMaker2k:
            return DetectedKeyProfile(
                profileName: "RPG Maker 2000/2003",
                reason: "EasyRPG defaults (Enter/Esc/Shift/Z/X)",
                mappings: GamepadMapping.rpgMakerPreset
            )
        case .psx, .arcade, .dos, .pce, .remotePlay:
            return DetectedKeyProfile(
                profileName: engine.displayName,
                reason: "A/B/X/Y/L1/R1/L2/R2/Start/Select",
                mappings: [
                    GamepadMapping(slot: .l1, binding: KeyBinding(label: "L1", keyCode: 81, key: "q", code: "KeyQ")),
                    GamepadMapping(slot: .r1, binding: KeyBinding(label: "R1", keyCode: 87, key: "w", code: "KeyW")),
                    GamepadMapping(slot: .l2, binding: KeyBinding(label: "L2", keyCode: 69, key: "e", code: "KeyE")),
                    GamepadMapping(slot: .r2, binding: KeyBinding(label: "R2", keyCode: 82, key: "r", code: "KeyR")),
                    GamepadMapping(slot: .x, binding: KeyBinding(label: "X", keyCode: 65, key: "a", code: "KeyA")),
                    GamepadMapping(slot: .y, binding: KeyBinding(label: "Y", keyCode: 83, key: "s", code: "KeyS")),
                    GamepadMapping(slot: .a, binding: KeyBinding(label: "A", keyCode: 90, key: "z", code: "KeyZ")),
                    GamepadMapping(slot: .b, binding: KeyBinding(label: "B", keyCode: 88, key: "x", code: "KeyX")),
                    GamepadMapping(slot: .start, binding: KeyBinding(label: "START", keyCode: 13, key: "Enter", code: "Enter")),
                    GamepadMapping(slot: .select, binding: KeyBinding(label: "SELECT", keyCode: 16, key: "Shift", code: "ShiftLeft"))
                ]
            )
        case .retro:
            return DetectedKeyProfile(
                profileName: "Retro Handheld",
                reason: "A/B/X/Y/L/R console layout",
                mappings: [
                    GamepadMapping(slot: .l1, binding: KeyBinding(label: "L", keyCode: 81, key: "q", code: "KeyQ")),
                    GamepadMapping(slot: .r1, binding: KeyBinding(label: "R", keyCode: 87, key: "w", code: "KeyW")),
                    GamepadMapping(slot: .x, binding: KeyBinding(label: "X", keyCode: 65, key: "a", code: "KeyA")),
                    GamepadMapping(slot: .y, binding: KeyBinding(label: "Y", keyCode: 83, key: "s", code: "KeyS")),
                    GamepadMapping(slot: .a, binding: KeyBinding(label: "A", keyCode: 90, key: "z", code: "KeyZ")),
                    GamepadMapping(slot: .b, binding: KeyBinding(label: "B", keyCode: 88, key: "x", code: "KeyX")),
                    GamepadMapping(slot: .start, binding: KeyBinding(label: "START", keyCode: 13, key: "Enter", code: "Enter")),
                    GamepadMapping(slot: .select, binding: KeyBinding(label: "SELECT", keyCode: 16, key: "Shift", code: "ShiftLeft"))
                ]
            )
        case .renpy:
            return DetectedKeyProfile(
                profileName: "Ren'Py Visual Novel",
                reason: "Standard advance/skip/rollback keys",
                mappings: GamepadMapping.visualNovelPreset
            )
        case .html5:
            return detectHTML5(at: gameRoot)
        case .flash:
            return DetectedKeyProfile(
                profileName: "Flash (SWF)",
                reason: "Action/arcade defaults (Space, Z, X, C, Enter, Esc)",
                mappings: [
                    GamepadMapping(slot: .l1, binding: .q),
                    GamepadMapping(slot: .r1, binding: .e),
                    GamepadMapping(slot: .x, binding: .c),
                    GamepadMapping(slot: .y, binding: .shiftLeft),
                    GamepadMapping(slot: .a, binding: .space),
                    GamepadMapping(slot: .b, binding: .z),
                    GamepadMapping(slot: .start, binding: .enter),
                    GamepadMapping(slot: .select, binding: .escape)
                ]
            )
        }
    }

    // MARK: - RPG Maker MV / MZ

    private static let pluginKeyMapperRegex = try? NSRegularExpression(
        pattern: #"Input\.keyMapper\[\s*(\d{1,3})\s*\]\s*=\s*['"]([a-zA-Z0-9_]+)['"]"#,
        options: []
    )

    private static let enabledPluginRegex = try? NSRegularExpression(
        pattern: #"\{[^}]*"name"\s*:\s*"([^"]+)"[^}]*"status"\s*:\s*true"#,
        options: []
    )

    private static func detectRPGMakerWeb(engine: GameEngine, at root: URL) -> DetectedKeyProfile {
        let fm = FileManager.default
        let pluginsJSURL = root.appendingPathComponent("js/plugins.js")
        let pluginsDir = root.appendingPathComponent("js/plugins", isDirectory: true)

        var enabledPluginNames: [String] = []
        if let pluginsText = (try? String(contentsOf: pluginsJSURL, encoding: .utf8)) ?? (try? String(contentsOf: pluginsJSURL, encoding: .isoLatin1)) {
            enabledPluginNames = parseEnabledPluginNames(from: pluginsText)
        }

        // Start from standard RPG Maker bindings (A=Enter, B=Escape, X=Shift, Y=Ctrl, L1=PageUp, R1=PageDown)
        var slots: [GamepadSlot: KeyBinding] = [
            .l1: .pageUp,
            .r1: .pageDown,
            .x: .shiftLeft,
            .y: .ctrlLeft,
            .a: .enter,
            .b: .escape,
            .start: .space,
            .select: .f5
        ]

        var customOverridesFound = 0
        var detectedKind: String?
        var detectedReason: String?

        // Check plugin names for common archetypes
        let joinedLower = enabledPluginNames.joined(separator: " ").lowercased()
        if joinedLower.contains("chrono") || joinedLower.contains("abs") || joinedLower.contains("actioncombat") || joinedLower.contains("arpg") {
            slots[.a] = .z
            slots[.b] = .x
            slots[.x] = .c
            slots[.y] = .shiftLeft
            slots[.l1] = .q
            slots[.r1] = .e
            slots[.start] = .enter
            slots[.select] = .escape
            detectedKind = "RPG Maker Action"
            detectedReason = "Detected action/ABS plugin"
        } else if joinedLower.contains("live2d") || joinedLower.contains("tyrano") || joinedLower.contains("novelmessage") || joinedLower.contains("galge") {
            return DetectedKeyProfile(
                profileName: "Visual Novel (MV/MZ)",
                reason: "Detected VN/dialogue plugin",
                mappings: GamepadMapping.visualNovelPreset
            )
        }

        // Scan up to 40 enabled plugin files for explicit Input.keyMapper[code] = 'action' overrides
        var filesToScan: [URL] = []
        for name in enabledPluginNames.prefix(40) {
            let candidate = pluginsDir.appendingPathComponent("\(name).js")
            if fm.fileExists(atPath: candidate.path) {
                filesToScan.append(candidate)
            }
        }
        if filesToScan.isEmpty,
           let allFiles = try? fm.contentsOfDirectory(at: pluginsDir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
            filesToScan = Array(allFiles.filter { $0.pathExtension.lowercased() == "js" }.prefix(25))
        }

        if let pluginRegex = Self.pluginKeyMapperRegex {
            for file in filesToScan {
                guard let content = (try? String(contentsOf: file, encoding: .utf8)) ?? (try? String(contentsOf: file, encoding: .isoLatin1)),
                      content.count < 500_000 else { continue }
                let ns = content as NSString
                let matches = pluginRegex.matches(in: content, options: [], range: NSRange(location: 0, length: ns.length))
                for match in matches {
                    guard match.numberOfRanges == 3,
                          let codeVal = Int(ns.substring(with: match.range(at: 1))),
                          let binding = KeyBinding.binding(forKeyCode: codeVal) else { continue }
                    let action = ns.substring(with: match.range(at: 2)).lowercased()
                    switch action {
                    case "ok", "confirm":
                        slots[.a] = binding
                        customOverridesFound += 1
                    case "escape", "cancel", "menu":
                        slots[.b] = binding
                        customOverridesFound += 1
                    case "shift", "dash", "run":
                        slots[.x] = binding
                        customOverridesFound += 1
                    case "control", "ctrl", "skip":
                        slots[.y] = binding
                        customOverridesFound += 1
                    case "pageup", "prev":
                        slots[.l1] = binding
                        customOverridesFound += 1
                    case "pagedown", "next":
                        slots[.r1] = binding
                        customOverridesFound += 1
                    case "debug":
                        slots[.select] = binding
                        customOverridesFound += 1
                    default:
                        break
                    }
                }
            }
        }

        if customOverridesFound > 0 {
            detectedKind = "\(engine.displayName) (Custom)"
            detectedReason = "Matched \(customOverridesFound) plugin keyMapper override\(customOverridesFound == 1 ? "" : "s")"
        }

        let ordered: [GamepadMapping] = GamepadSlot.allCases.compactMap { slot in
            guard let binding = slots[slot] else { return nil }
            return GamepadMapping(slot: slot, binding: binding)
        }

        return DetectedKeyProfile(
            profileName: detectedKind ?? engine.displayName,
            reason: detectedReason ?? "Standard OK / Cancel / Dash / Skip keys",
            mappings: ordered
        )
    }

    private static func parseEnabledPluginNames(from pluginsJS: String) -> [String] {
        guard !pluginsJS.isEmpty, let regex = Self.enabledPluginRegex else { return [] }
        let ns = pluginsJS as NSString
        return regex.matches(in: pluginsJS, options: [], range: NSRange(location: 0, length: ns.length)).compactMap { m in
            guard m.numberOfRanges >= 2 else { return nil }
            return ns.substring(with: m.range(at: 1))
        }
    }

    // MARK: - RPG Maker XP / VX / VX Ace

    private static func detectRPGMakerNative(at root: URL) -> DetectedKeyProfile {
        let fm = FileManager.default
        let isXP = fm.fileExists(atPath: root.appendingPathComponent("Data/System.rxdata").path) ||
                   fm.fileExists(atPath: root.appendingPathComponent("data/System.rxdata").path) ||
                   ((try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil, options: .skipsHiddenFiles))?.contains(where: { $0.pathExtension.lowercased() == "rgssad" }) ?? false)

        let scriptText = extractNativeScriptText(at: root).lowercased()
        let hasActionTools =
            scriptText.contains("usetool") ||
            scriptText.contains("dungeon_tools") ||
            scriptText.contains("shoot") ||
            scriptText.contains("bullet") ||
            scriptText.contains("ammo") ||
            scriptText.contains("reload") ||
            scriptText.contains("flashlight") ||
            scriptText.contains("input.trigger?(:x)") ||
            scriptText.contains("input.trigger?(:y)") ||
            scriptText.contains("input.trigger?(:z)") ||
            scriptText.contains("input.press?(:a)") ||
            scriptText.contains("abs")

        if hasActionTools {
            return DetectedKeyProfile(
                profileName: isXP ? "RPG Maker XP (Action)" : "RPG Maker VXA (Action / Tools)",
                reason: "Detected action/tool/shoot keys in Scripts",
                mappings: [
                    GamepadMapping(slot: .l1, binding: .q),
                    GamepadMapping(slot: .r1, binding: .w),
                    GamepadMapping(slot: .x, binding: .a),
                    GamepadMapping(slot: .y, binding: .s),
                    GamepadMapping(slot: .a, binding: .enter),
                    GamepadMapping(slot: .b, binding: .escape),
                    GamepadMapping(slot: .start, binding: .shiftLeft),
                    GamepadMapping(slot: .select, binding: .d)
                ]
            )
        }

        let mappings: [GamepadMapping] = isXP
            ? [
                GamepadMapping(slot: .l1, binding: .q),
                GamepadMapping(slot: .r1, binding: .w),
                GamepadMapping(slot: .x, binding: .a),
                GamepadMapping(slot: .y, binding: .s),
                GamepadMapping(slot: .a, binding: .z),
                GamepadMapping(slot: .b, binding: .x),
                GamepadMapping(slot: .start, binding: .enter),
                GamepadMapping(slot: .select, binding: .escape)
            ]
            : [
                GamepadMapping(slot: .l1, binding: .q),
                GamepadMapping(slot: .r1, binding: .w),
                GamepadMapping(slot: .x, binding: .shiftLeft),
                GamepadMapping(slot: .y, binding: .ctrlLeft),
                GamepadMapping(slot: .a, binding: .enter),
                GamepadMapping(slot: .b, binding: .escape),
                GamepadMapping(slot: .start, binding: .z),
                GamepadMapping(slot: .select, binding: .x)
            ]

        return DetectedKeyProfile(
            profileName: isXP ? "RPG Maker XP" : "RPG Maker VX / VXA",
            reason: isXP ? "RGSS1 defaults (Z/X/A/S/Q/W)" : "RGSS2/3 defaults (Enter/Esc/Shift/Q/W)",
            mappings: mappings
        )
    }

    private static func extractNativeScriptText(at root: URL) -> String {
        let candidates = [
            "Data/Scripts.rvdata2", "data/Scripts.rvdata2",
            "Data/Scripts.rvdata",  "data/Scripts.rvdata",
            "Data/Scripts.rxdata",  "data/Scripts.rxdata"
        ]
        var fileData: Data?
        for rel in candidates {
            let url = root.appendingPathComponent(rel)
            if let d = try? Data(contentsOf: url, options: .mappedIfSafe) {
                fileData = d
                break
            }
        }
        guard let data = fileData, data.count > 4, data.count < 64 * 1024 * 1024 else { return "" }

        var combined = String()
        combined.reserveCapacity(65536)
        let bytes = [UInt8](data)
        let dstCap = 128 * 1024
        var dst = [UInt8](repeating: 0, count: dstCap)
        var i = 0
        var chunks = 0
        while i + 3 < bytes.count && chunks < 250 {
            if bytes[i] == 0x78 && (bytes[i + 1] == 0x9C || bytes[i + 1] == 0xDA || bytes[i + 1] == 0x01) {
                let sliceLen = min(bytes.count - (i + 2), 128 * 1024)
                let decodedCount: Int = bytes.withUnsafeBytes { raw in
                    guard let base = raw.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return 0 }
                    return compression_decode_buffer(&dst, dstCap, base.advanced(by: i + 2), sliceLen, nil, COMPRESSION_ZLIB)
                }
                if decodedCount > 0, let s = String(bytes: dst[0..<decodedCount], encoding: .utf8) {
                    combined.append(s)
                    combined.append("\n")
                    chunks += 1
                    if combined.count > 300_000 { break }
                }
            }
            i += 1
        }
        return combined
    }

    // MARK: - HTML5 / Flash

    private static func detectHTML5(at root: URL) -> DetectedKeyProfile {
        let htmlURL = root.appendingPathComponent("index.html")
        let htmURL = root.appendingPathComponent("index.htm")
        let indexURL = FileManager.default.fileExists(atPath: htmlURL.path) ? htmlURL : htmURL
        var sample = (try? String(contentsOf: indexURL, encoding: .utf8)) ?? (try? String(contentsOf: indexURL, encoding: .isoLatin1)) ?? ""
        if sample.count > 200_000 { sample = String(sample.prefix(200_000)) }
        let lower = sample.lowercased()

        let hasWASD = lower.contains("keyw") || lower.contains("keya") || lower.contains("keys") || lower.contains("keyd") || lower.contains("arrowup")
        let hasAction = lower.contains("space") && (lower.contains("shift") || lower.contains("attack") || lower.contains("jump") || lower.contains("fire"))

        if hasWASD || hasAction {
            return DetectedKeyProfile(
                profileName: "HTML5 Action",
                reason: "Detected WASD / action key listeners",
                mappings: GamepadMapping.actionPreset
            )
        }

        return DetectedKeyProfile(
            profileName: "HTML5 Standard",
            reason: "General Enter / Escape / Space controls",
            mappings: GamepadMapping.rpgMakerPreset
        )
    }
}
