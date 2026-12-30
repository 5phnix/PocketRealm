import SwiftUI

struct GamePlayerView: View {
    @EnvironmentObject private var store: AppStore
    let game: GameEntry

    @StateObject private var webController = GameWebController()
    @StateObject private var hardwareController = GameControllerBridge()
    @StateObject private var wiiMotion = WiiMotionController()
    @ObservedObject private var externalDisplay = ExternalDisplayManager.shared
    @ObservedObject private var screenRecorder = ScreenRecorderManager.shared
    @State private var sessionSeconds: Int = 0
    @State private var isCorePaused = false

    @State private var server: LocalGameServer?
    @State private var gameURL: URL?
    @State private var serverError: String?

    @State private var showPauseMenu = false
    @State private var showQuickKeyboard = false
    @State private var showDebugLog = false
    @State private var showMappingSheet = false
    @State private var showCheatsSheet = false
    @State private var showCoreOptionsSheet = false
    @State private var isRewinding = false
    @State private var showGallerySheet = false
    @State private var showJoiToolbar = true
    @State private var nativeEngineStatus: String?
    @State private var isLaunchingNative = false
    @State private var debugLogs: [String] = []
    @State private var logCopiedToast = false
    @State private var isEditingLayout = false
    @State private var isMuted = false
    @State private var isSkipping = false
    @State private var speedMultiplier: Double = 1.0
    @State private var selectedSaveSlot: Int = 1
    @State private var psxDiscs: [URL] = []
    @State private var activeDiscIndex: Int = 0
    @State private var snapshotToast = false
    @State private var autoMapToast: String?
    @State private var controlsFaded = false
    @State private var fadeWorkItem: DispatchWorkItem?
    @State private var useCustomForThisGame: Bool = false

    private var configBinding: Binding<ControlConfig> {
        Binding(
            get: {
                if let live = store.games.first(where: { $0.id == game.id }) {
                    return store.effectiveConfig(for: live)
                }
                return store.controlConfig
            },
            set: { newVal in
                store.updateEffectiveConfig(newVal, for: game)
            }
        )
    }

    private var activeConfig: ControlConfig {
        configBinding.wrappedValue
    }

    private var isLibretroEngine: Bool {
        game.engine == .retro || game.engine == .psx || game.engine == .gamecube || game.engine == .wii || game.engine == .n64 || game.engine == .psp || game.engine == .ps2 || game.engine == .dreamcast || game.engine == .n3ds || game.engine == .saturn || game.engine == .arcade || game.engine == .dos || game.engine == .pce || game.engine == .vita
    }

    private var isNDSGame: Bool {
        guard game.engine == .retro else { return false }
        let root = store.gameRootURL(for: game)
        let files = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return files.contains { $0.pathExtension.lowercased() == "nds" }
    }

    private var shouldHideVirtualPad: Bool {
        hardwareController.isControllerConnected && activeConfig.hideOnController && !isEditingLayout
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            ZStack {
                Color.black.ignoresSafeArea()

                if game.engine.isNativeEngine {
                    ZStack {
                        VStack(spacing: 14) {
                            Image(systemName: "cpu.fill")
                                .font(.system(size: 44))
                                .foregroundStyle(game.engine.badgeColor)
                            Text(game.engine.displayName)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.white)
                            Text(nativeEngineStatus ?? NativeEngineBridge.statusMessage(for: game.engine))
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.75))
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 28)
                            if game.engine == .rpgMakerXP && NativeEngineBridge.isMKXPZLinked {
                                Button(isLaunchingNative ? "Launching mkxp-z…" : "Launch Game (mkxp-z)") {
                                    isLaunchingNative = true
                                    nativeEngineStatus = "Starting mkxp-z native engine…"
                                    let gameRoot = store.gameRootURL(for: game)
                                    let saveURL = gameRoot.appendingPathComponent("Saves", isDirectory: true)
                                    try? FileManager.default.createDirectory(at: saveURL, withIntermediateDirectories: true)
                                    MKXPZOverlayWindowManager.shared.show(
                                        config: configBinding,
                                        gameId: game.id,
                                        gameTitle: game.title,
                                        onKey: handleKey,
                                        onExit: { NativeEngineBridge.stopMKXPZ() }
                                    )
                                    NativeEngineBridge.launchMKXPZ(gameURL: gameRoot, saveURL: saveURL) { code in
                                        MKXPZOverlayWindowManager.shared.hide()
                                        isLaunchingNative = false
                                        nativeEngineStatus = code == 0
                                            ? "Game exited cleanly."
                                            : "mkxp-z exited with code \(code)."
                                    }
                                }
                                .disabled(isLaunchingNative)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 11)
                                .background(game.engine.badgeColor, in: Capsule())
                                .foregroundStyle(.white)
                                .fontWeight(.semibold)
                                .buttonStyle(GlowPressStyle(tint: game.engine.badgeColor))
                            } else if game.engine == .renpy && NativeEngineBridge.isRenPyLinked {
                                Button(isLaunchingNative ? "Launching Ren'Py…" : "Launch Game (Ren'Py 8)") {
                                    isLaunchingNative = true
                                    nativeEngineStatus = "Starting Ren'Py 8 native engine…"
                                    let gameRoot = store.gameRootURL(for: game)
                                    let saveURL = gameRoot.appendingPathComponent("Saves", isDirectory: true)
                                    try? FileManager.default.createDirectory(at: saveURL, withIntermediateDirectories: true)
                                    NativeEngineBridge.launchRenPy(gameURL: gameRoot, saveURL: saveURL) { code in
                                        isLaunchingNative = false
                                        nativeEngineStatus = code == 0
                                            ? "Visual novel exited cleanly."
                                            : "Ren'Py exited with code \(code)."
                                    }
                                }
                                .disabled(isLaunchingNative)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 11)
                                .background(game.engine.badgeColor, in: Capsule())
                                .foregroundStyle(.white)
                                .fontWeight(.semibold)
                                .buttonStyle(GlowPressStyle(tint: game.engine.badgeColor))
                            } else if game.engine == .rpgMaker2k && NativeEngineBridge.isEasyRPGLinked {
                                Button(isLaunchingNative ? "Launching EasyRPG…" : "Launch Game (EasyRPG)") {
                                    isLaunchingNative = true
                                    nativeEngineStatus = "Starting EasyRPG Player (RM2k/2k3)…"
                                    let gameRoot = store.gameRootURL(for: game)
                                    let saveURL = store.saveRootURL(for: game)
                                    try? FileManager.default.createDirectory(at: saveURL, withIntermediateDirectories: true)
                                    NativeEngineBridge.launchEasyRPG(gameURL: gameRoot, saveURL: saveURL) { code in
                                        isLaunchingNative = false
                                        nativeEngineStatus = code == 0
                                            ? "Game exited cleanly."
                                            : "EasyRPG exited with code \(code)."
                                    }
                                }
                                .disabled(isLaunchingNative)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 11)
                                .background(game.engine.badgeColor, in: Capsule())
                                .foregroundStyle(.white)
                                .fontWeight(.semibold)
                                .buttonStyle(GlowPressStyle(tint: game.engine.badgeColor))
                            } else if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                                if (game.engine == .gamecube || game.engine == .wii || game.engine == .n64 || game.engine == .psp || game.engine == .ps2 || game.engine == .dreamcast || game.engine == .n3ds) && !JITHelper.isJITEnabled && JITHelper.isStikJITInstalled {
                                    Button {
                                        JITHelper.launchStikJIT()
                                    } label: {
                                        Label("Enable JIT (1-Tap StikJIT)", systemImage: "bolt.fill")
                                            .font(.subheadline.weight(.bold))
                                            .padding(.horizontal, 18)
                                            .padding(.vertical, 9)
                                            .background(Color.orange, in: Capsule())
                                            .foregroundStyle(.white)
                                    }
                                    .buttonStyle(TactilePressStyle(scale: 0.95))
                                }

                                let coreLabel = game.engine == .gamecube ? "GameCube" : (game.engine == .wii ? "Wii" : (game.engine == .n64 ? "N64" : (game.engine == .psp ? "PSP" : (game.engine == .ps2 ? "PS2" : (game.engine == .dreamcast ? "Dreamcast" : (game.engine == .n3ds ? "3DS" : (game.engine == .saturn ? "Saturn" : (game.engine == .arcade ? "Arcade" : (game.engine == .dos ? "DOS" : (game.engine == .pce ? "PC Engine" : (game.engine == .psx ? "PS1" : "Retro")))))))))))
                                let coreHint = (game.engine == .gamecube || game.engine == .wii) ? "dolphin" : (game.engine == .n64 ? "mupen64" : (game.engine == .psp ? "ppsspp" : (game.engine == .ps2 ? "play" : (game.engine == .dreamcast ? "flycast" : (game.engine == .n3ds ? "citra" : (game.engine == .saturn ? "yabause" : (game.engine == .arcade ? "fbneo" : (game.engine == .dos ? "dosbox" : (game.engine == .pce ? "pce" : (game.engine == .psx ? "pcsx_rearmed" : "mgba"))))))))))
                                let autoSaveExists = FileManager.default.fileExists(
                                    atPath: store.saveRootURL(for: game).appendingPathComponent("state_slot_0.state").path
                                )
                                Button(isLaunchingNative ? "Running \(coreLabel)…" : "Launch Game (\(coreLabel))") {
                                    isLaunchingNative = true
                                    nativeEngineStatus = "Starting \(coreLabel) core…"
                                    NativeEngineBridge.installLibretroRumbleHandler(true)
                                    let gameRoot = store.gameRootURL(for: game)
                                    let saveURL = store.saveRootURL(for: game)
                                    try? FileManager.default.createDirectory(at: saveURL, withIntermediateDirectories: true)
                                    let romFiles = (try? FileManager.default.contentsOfDirectory(at: gameRoot, includingPropertiesForKeys: nil)) ?? []
                                    if let romURL = romFiles.first(where: { GameImporter.retroExtensions.contains($0.pathExtension.lowercased()) }) {
                                        NativeEngineBridge.setLibretroResolutionScale(activeConfig.resolutionScale)
                                        NativeEngineBridge.setLibretroShaderMode(activeConfig.screenFilter)
                                        if game.engine == .gamecube || game.engine == .wii {
                                            let wide = (activeConfig.aspectMode == .fill || activeConfig.aspectMode == .ratio16x9) ? "enabled" : "disabled"
                                            NativeEngineBridge.setLibretroOption(key: "dolphin_widescreen", value: wide)
                                        }
                                        NativeEngineBridge.launchLibretro(romURL: romURL, saveURL: saveURL, coreHint: coreHint) { code in
                                            isLaunchingNative = false
                                            NativeEngineBridge.installLibretroRumbleHandler(false)
                                            NativeEngineBridge.setLibretroVideoLayer(nil)
                                            nativeEngineStatus = code == 0 ? "Game exited cleanly." : "Core exited with code \(code)."
                                        }
                                        if activeConfig.autoLoadLastState && autoSaveExists {
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                                _ = NativeEngineBridge.loadLibretroState(slot: 0)
                                            }
                                        }
                                    } else {
                                        isLaunchingNative = false
                                        nativeEngineStatus = "No ROM/disc image found inside game folder."
                                    }
                                }
                                .disabled(isLaunchingNative)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 11)
                                .background(game.engine.badgeColor, in: Capsule())
                                .foregroundStyle(.white)
                                .fontWeight(.semibold)
                                .buttonStyle(GlowPressStyle(tint: game.engine.badgeColor))

                                if autoSaveExists && !isLaunchingNative {
                                    Button {
                                        isLaunchingNative = true
                                        nativeEngineStatus = "Resuming \(coreLabel) auto-save…"
                                        NativeEngineBridge.installLibretroRumbleHandler(true)
                                        let gameRoot = store.gameRootURL(for: game)
                                        let saveURL = store.saveRootURL(for: game)
                                        try? FileManager.default.createDirectory(at: saveURL, withIntermediateDirectories: true)
                                        let romFiles = (try? FileManager.default.contentsOfDirectory(at: gameRoot, includingPropertiesForKeys: nil)) ?? []
                                        if let romURL = romFiles.first(where: { GameImporter.retroExtensions.contains($0.pathExtension.lowercased()) }) {
                                            NativeEngineBridge.setLibretroResolutionScale(activeConfig.resolutionScale)
                                            NativeEngineBridge.setLibretroShaderMode(activeConfig.screenFilter)
                                            if game.engine == .gamecube || game.engine == .wii {
                                                let wide = (activeConfig.aspectMode == .fill || activeConfig.aspectMode == .ratio16x9) ? "enabled" : "disabled"
                                                NativeEngineBridge.setLibretroOption(key: "dolphin_widescreen", value: wide)
                                            }
                                            NativeEngineBridge.launchLibretro(romURL: romURL, saveURL: saveURL, coreHint: coreHint) { code in
                                                isLaunchingNative = false
                                                NativeEngineBridge.installLibretroRumbleHandler(false)
                                                NativeEngineBridge.setLibretroVideoLayer(nil)
                                                nativeEngineStatus = code == 0 ? "Game exited cleanly." : "Core exited with code \(code)."
                                            }
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                                _ = NativeEngineBridge.loadLibretroState(slot: 0)
                                            }
                                        } else {
                                            isLaunchingNative = false
                                        }
                                    } label: {
                                        Label("Resume Auto-Save", systemImage: "clock.arrow.circlepath")
                                            .font(.subheadline.weight(.semibold))
                                            .padding(.horizontal, 18)
                                            .padding(.vertical, 9)
                                            .background(Color.green.opacity(0.25), in: Capsule())
                                            .overlay(Capsule().strokeBorder(Color.green.opacity(0.6), lineWidth: 1))
                                            .foregroundStyle(.white)
                                    }
                                    .buttonStyle(TactilePressStyle(scale: 0.95))
                                }
                            }
                            Button("Return to Library") {
                                if isLaunchingNative {
                                    if game.engine == .renpy {
                                        NativeEngineBridge.stopRenPy()
                                    } else if game.engine == .rpgMaker2k {
                                        NativeEngineBridge.stopEasyRPG()
                                    } else if game.engine == .retro || game.engine == .psx || game.engine == .gamecube {
                                        NativeEngineBridge.stopLibretro()
                                        NativeEngineBridge.setLibretroVideoLayer(nil)
                                    } else {
                                        NativeEngineBridge.stopMKXPZ()
                                    }
                                }
                                store.closeActiveGame()
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(Color.white, in: Capsule())
                            .foregroundStyle(.black)
                            .padding(.top, 6)
                        }

                        // Live libretro framebuffer layer + VirtualGamepad overlay
                        if isLaunchingNative && isLibretroEngine {
                            if externalDisplay.isExternalDisplayConnected {
                                VStack(spacing: 10) {
                                    Image(systemName: "tv.fill")
                                        .font(.system(size: 38))
                                        .foregroundStyle(.cyan)
                                    Text("TV Console Mode (\(externalDisplay.externalResolutionLabel))")
                                        .font(.headline.weight(.bold))
                                        .foregroundStyle(.white)
                                    Text("Video is playing on your TV. Use your iPhone as the controller.")
                                        .font(.caption)
                                        .foregroundStyle(.white.opacity(0.65))
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(Color.black)
                                .onAppear {
                                    externalDisplay.attachExternalView(LibretroVideoHost().ignoresSafeArea())
                                }
                            } else {
                                switch activeConfig.aspectMode {
                                case .fill:
                                    LibretroVideoHost()
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                        .ignoresSafeArea()
                                case .ratio4x3:
                                    LibretroVideoHost()
                                        .aspectRatio(4.0 / 3.0, contentMode: .fit)
                                        .ignoresSafeArea()
                                case .ratio16x9:
                                    LibretroVideoHost()
                                        .aspectRatio(16.0 / 9.0, contentMode: .fit)
                                        .ignoresSafeArea()
                                case .fit, .integer:
                                    LibretroVideoHost()
                                        .scaledToFit()
                                        .ignoresSafeArea()
                                }
                            }
                            if isNDSGame {
                                Color.clear
                                    .contentShape(Rectangle())
                                    .gesture(
                                        DragGesture(minimumDistance: 0)
                                            .onChanged { value in
                                                let nx = (value.location.x / max(1, geo.size.width)) * 2.0 - 1.0
                                                let ny = (value.location.y / max(1, geo.size.height)) * 2.0 - 1.0
                                                let px = Int32(max(-32767, min(32767, nx * 32767.0)))
                                                let py = Int32(max(-32767, min(32767, ny * 32767.0)))
                                                NativeEngineBridge.setLibretroPointer(down: true, x: px, y: py)
                                            }
                                            .onEnded { _ in
                                                NativeEngineBridge.setLibretroPointer(down: false, x: 0, y: 0)
                                            }
                                    )
                            }
                            if !shouldHideVirtualPad {
                                VirtualGamepadView(
                                    config: configBinding,
                                    isLandscape: isLandscape,
                                    isEditingLayout: isEditingLayout,
                                    onKey: handleKey
                                )
                            }
                            if activeConfig.macroButtonsEnabled && !shouldHideVirtualPad {
                                VStack(spacing: 8) {
                                    HStack(spacing: 8) {
                                        Button("L1+R1") {}
                                            .font(.caption2.weight(.bold))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(.ultraThinMaterial, in: Capsule())
                                            .foregroundStyle(.white)
                                            .simultaneousGesture(
                                                DragGesture(minimumDistance: 0)
                                                    .onChanged { _ in
                                                        NativeEngineBridge.sendLibretroButton(down: true, code: "KeyQ")
                                                        NativeEngineBridge.sendLibretroButton(down: true, code: "KeyW")
                                                    }
                                                    .onEnded { _ in
                                                        NativeEngineBridge.sendLibretroButton(down: false, code: "KeyQ")
                                                        NativeEngineBridge.sendLibretroButton(down: false, code: "KeyW")
                                                    }
                                            )
                                        Button("A+B") {}
                                            .font(.caption2.weight(.bold))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(.ultraThinMaterial, in: Capsule())
                                            .foregroundStyle(.white)
                                            .simultaneousGesture(
                                                DragGesture(minimumDistance: 0)
                                                    .onChanged { _ in
                                                        NativeEngineBridge.sendLibretroButton(down: true, code: "KeyZ")
                                                        NativeEngineBridge.sendLibretroButton(down: true, code: "KeyX")
                                                    }
                                                    .onEnded { _ in
                                                        NativeEngineBridge.sendLibretroButton(down: false, code: "KeyZ")
                                                        NativeEngineBridge.sendLibretroButton(down: false, code: "KeyX")
                                                    }
                                            )
                                    }
                                    Spacer()
                                }
                                .padding(.top, 56)
                            }
                        }

                        // Direct touch forwarding overlay while a native engine is running
                        if isLaunchingNative && (game.engine == .rpgMakerXP || game.engine == .renpy) {
                            Color.clear
                                .contentShape(Rectangle())
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { value in
                                            let nx = Float(max(0, min(1, value.location.x / max(1, geo.size.width))))
                                            let ny = Float(max(0, min(1, value.location.y / max(1, geo.size.height))))
                                            NativeEngineBridge.sendTouch(engine: game.engine, phase: 0, x: nx, y: ny)
                                        }
                                        .onEnded { value in
                                            let nx = Float(max(0, min(1, value.location.x / max(1, geo.size.width))))
                                            let ny = Float(max(0, min(1, value.location.y / max(1, geo.size.height))))
                                            NativeEngineBridge.sendTouch(engine: game.engine, phase: 2, x: nx, y: ny)
                                        }
                                )
                        }
                    }
                } else if let gameURL {
                    if activeConfig.style == .dockedDeck && !isLandscape && !shouldHideVirtualPad {
                        VStack(spacing: 0) {
                            GameWebView(url: gameURL, controller: webController)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)

                            VirtualGamepadView(
                                config: configBinding,
                                isLandscape: false,
                                isEditingLayout: isEditingLayout,
                                onKey: handleKey
                            )
                        }
                    } else {
                        ZStack {
                            GameWebView(url: gameURL, controller: webController)
                                .ignoresSafeArea()

                            if !shouldHideVirtualPad {
                                VirtualGamepadView(
                                    config: configBinding,
                                    isLandscape: isLandscape,
                                    isEditingLayout: isEditingLayout,
                                    onKey: handleKey
                                )
                                .opacity(controlsFaded && activeConfig.autoFadeControls && !isEditingLayout ? 0.12 : 1.0)
                                .animation(.easeInOut(duration: 0.35), value: controlsFaded)
                            }
                        }
                        .simultaneousGesture(
                            TapGesture().onEnded { wakeControls() }
                        )
                    }
                } else if let serverError {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.largeTitle)
                            .foregroundStyle(.orange)
                        Text("Failed to launch game")
                            .font(.headline)
                            .foregroundStyle(.white)
                        Text(serverError)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.7))
                            .multilineTextAlignment(.center)
                        Button("Return to Library") {
                            store.closeActiveGame()
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Color.white, in: Capsule())
                        .foregroundStyle(.black)
                    }
                    .padding()
                } else {
                    VStack(spacing: 12) {
                        ProgressView().tint(.white)
                        Text("Starting \(game.title)...")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }

                // Optional Screen Filter tint + true CRT horizontal scanlines overlay
                if activeConfig.screenFilter == .warmCRT {
                    ZStack {
                        Color.orange.opacity(0.05)
                        Canvas { context, size in
                            var y: CGFloat = 0
                            while y < size.height {
                                context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(.black.opacity(0.18)))
                                y += 3
                            }
                        }
                    }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                } else if activeConfig.screenFilter == .crisp {
                    Rectangle()
                        .strokeBorder(Color.white.opacity(0.04), lineWidth: 1)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }

                // Crystal Edge / Dual Pill Pro / Neon Frame: sleek frosted corner pill toolbars
                if (activeConfig.style == .crystalEdge || activeConfig.style == .dualPillPro || activeConfig.style == .neonFrame) && !showPauseMenu && !isEditingLayout {
                    VStack {
                        HStack {
                            if activeConfig.style != .neonFrame {
                                HStack(spacing: 4) {
                                    crystalToolIcon("xmark") {
                                        stopServer()
                                        if isLaunchingNative { NativeEngineBridge.stopMKXPZ() }
                                        store.closeActiveGame()
                                    }
                                    crystalToolIcon("rotate.right") {
                                        let next: OrientationMode = activeConfig.orientationMode == .landscape ? .portrait : .landscape
                                        var updated = activeConfig
                                        updated.orientationMode = next
                                        configBinding.wrappedValue = updated
                                        AppDelegate.applyOrientation(next)
                                    }
                                    crystalToolIcon("keyboard") {
                                        showQuickKeyboard.toggle()
                                    }
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 5)
                                .background(.ultraThinMaterial, in: Capsule())
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.8))
                            }

                            Spacer()

                            if isLaunchingNative && isLibretroEngine {
                                HStack(spacing: 5) {
                                    Circle()
                                        .fill(JITHelper.isJITEnabled ? Color.green : Color.orange)
                                        .frame(width: 6, height: 6)
                                    Text(JITHelper.isJITEnabled ? "JIT" : "No-JIT")
                                    Text("•")
                                    Text(String(format: "%02d:%02d", sessionSeconds / 60, sessionSeconds % 60))
                                }
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.85))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(.ultraThinMaterial, in: Capsule())
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7))
                                .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
                                    if isLaunchingNative { sessionSeconds += 1 }
                                }
                            }

                            Spacer()

                            HStack(spacing: 4) {
                                if activeConfig.style == .neonFrame {
                                    crystalToolIcon("xmark") {
                                        stopServer()
                                        if isLaunchingNative { NativeEngineBridge.stopMKXPZ() }
                                        store.closeActiveGame()
                                    }
                                    crystalToolIcon("rotate.right") {
                                        let next: OrientationMode = activeConfig.orientationMode == .landscape ? .portrait : .landscape
                                        var updated = activeConfig
                                        updated.orientationMode = next
                                        configBinding.wrappedValue = updated
                                        AppDelegate.applyOrientation(next)
                                    }
                                    crystalToolIcon("keyboard") {
                                        showQuickKeyboard.toggle()
                                    }
                                }
                                if game.engine == .wii {
                                    crystalToolIcon(wiiMotion.isActive ? "gyroscope" : "iphone.radiowaves.left.and.right") {
                                        if wiiMotion.isActive {
                                            wiiMotion.stop()
                                        } else {
                                            wiiMotion.start()
                                        }
                                        withAnimation {
                                            autoMapToast = wiiMotion.isActive ? "Wii Motion ON (Tilt + Shake)" : "Wii Motion OFF"
                                        }
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                                            withAnimation { autoMapToast = nil }
                                        }
                                    }
                                }
                                crystalToolIcon("wand.and.stars") {
                                    showCheatsSheet = true
                                }
                                if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                                    crystalToolIcon(screenRecorder.isRecording ? "record.circle.fill" : "video.fill") {
                                        screenRecorder.toggleRecording()
                                    }
                                    crystalToolIcon("forward.frame.fill") {
                                        isCorePaused = true
                                        NativeEngineBridge.stepLibretroFrame()
                                        withAnimation { autoMapToast = "Frame Step" }
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                            withAnimation { autoMapToast = nil }
                                        }
                                    }
                                }
                                crystalToolIcon("slider.horizontal.3") {
                                    if isLibretroEngine {
                                        showCoreOptionsSheet = true
                                    } else {
                                        showMappingSheet = true
                                    }
                                }
                                if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                                    Image(systemName: "backward.fill")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(isRewinding ? Color.purple : .white.opacity(0.9))
                                        .frame(width: 28, height: 28)
                                        .contentShape(Rectangle())
                                        .gesture(
                                            DragGesture(minimumDistance: 0)
                                                .onChanged { _ in
                                                    if !isRewinding {
                                                        isRewinding = true
                                                        NativeEngineBridge.setLibretroRewinding(true)
                                                    }
                                                }
                                                .onEnded { _ in
                                                    isRewinding = false
                                                    NativeEngineBridge.setLibretroRewinding(false)
                                                }
                                        )
                                }
                                if isNDSGame {
                                    crystalToolIcon("rectangle.split.1x2") {
                                        let layouts = ["top_bottom", "left_right", "hybrid_top"]
                                        let current = UserDefaults.standard.string(forKey: "zrpg.ndsLayout") ?? "top_bottom"
                                        let nextIdx = ((layouts.firstIndex(of: current) ?? 0) + 1) % layouts.count
                                        let next = layouts[nextIdx]
                                        UserDefaults.standard.set(next, forKey: "zrpg.ndsLayout")
                                        NativeEngineBridge.setLibretroOption(key: "melonds_screen_layout", value: next)
                                        withAnimation { autoMapToast = "DS Layout: \(next.replacingOccurrences(of: "_", with: " ").capitalized)" }
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                                            withAnimation { autoMapToast = nil }
                                        }
                                    }
                                }
                                Button {
                                    let next: Double = speedMultiplier >= 4.0 ? 1.0 : (speedMultiplier == 1.0 ? 2.0 : speedMultiplier + 1.0)
                                    speedMultiplier = next
                                    webController.setSpeed(speedMultiplier)
                                    if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                                        NativeEngineBridge.setLibretroSpeed(speedMultiplier)
                                    }
                                } label: {
                                    Text("\(Int(speedMultiplier))×")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(speedMultiplier > 1.0 ? Color.cyan : .white.opacity(0.9))
                                        .frame(width: 28, height: 26)
                                }
                                crystalToolIcon("pause.fill") {
                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                        showPauseMenu = true
                                    }
                                }
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 5)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.8))
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 10)
                        Spacer()
                    }
                    .opacity(controlsFaded && activeConfig.autoFadeControls ? 0.2 : 1.0)
                    .animation(.easeInOut(duration: 0.35), value: controlsFaded)
                }

                // JoiPlay-style compact top-center toolbar when using JoiPlay Pad
                if activeConfig.style == .joiPlayPad && !showPauseMenu && !isEditingLayout {
                    VStack(spacing: 4) {
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                showJoiToolbar.toggle()
                            }
                        } label: {
                            Image(systemName: showJoiToolbar ? "chevron.up" : "chevron.down")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white.opacity(0.8))
                                .frame(width: 28, height: 18)
                                .background(Color.black.opacity(0.55), in: Capsule())
                        }

                        if showJoiToolbar {
                            HStack(spacing: 8) {
                                joiToolIcon("xmark") {
                                    stopServer()
                                    store.closeActiveGame()
                                }
                                joiToolIcon("rotate.right") {
                                    let next: OrientationMode = activeConfig.orientationMode == .landscape ? .portrait : .landscape
                                    var updated = activeConfig
                                    updated.orientationMode = next
                                    configBinding.wrappedValue = updated
                                    AppDelegate.applyOrientation(next)
                                }
                                joiToolIcon("keyboard") {
                                    showQuickKeyboard.toggle()
                                }
                                joiToolIcon("slider.horizontal.3") {
                                    showMappingSheet = true
                                }
                                joiToolIcon("wand.and.stars") {
                                    showCheatsSheet = true
                                }
                                joiToolIcon(speedMultiplier > 1.0 ? "bolt.fill" : "sun.max.fill") {
                                    let next: Double = speedMultiplier >= 4.0 ? 1.0 : (speedMultiplier == 1.0 ? 2.0 : speedMultiplier + 1.0)
                                    speedMultiplier = next
                                    webController.setSpeed(speedMultiplier)
                                    if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                                        NativeEngineBridge.setLibretroSpeed(speedMultiplier)
                                    }
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.18), lineWidth: 0.7))
                        }
                        Spacer()
                    }
                    .padding(.top, 6)
                }

                // Minimal Top Bar (Controller badge + Done Editing + Pause Pill)
                VStack {
                    HStack(spacing: 8) {
                        if isEditingLayout {
                            Button {
                                isEditingLayout = false
                            } label: {
                                Label("Done Editing", systemImage: "checkmark.circle.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(Color.cyan, in: Capsule())
                            }
                        } else if hardwareController.isControllerConnected {
                            Label(hardwareController.controllerName, systemImage: "gamecontroller.fill")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.9))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(.ultraThinMaterial, in: Capsule())
                                .overlay(Capsule().stroke(Color.white.opacity(0.22), lineWidth: 0.7))
                        }

                        Spacer()

                        if !(activeConfig.style == .crystalEdge || activeConfig.style == .dualPillPro || activeConfig.style == .neonFrame) || showPauseMenu || isEditingLayout {
                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                    showPauseMenu.toggle()
                                    wakeControls()
                                }
                            } label: {
                                Image(systemName: showPauseMenu ? "xmark" : "pause.fill")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 44, height: 32)
                                    .background(.ultraThinMaterial, in: Capsule())
                                    .overlay(Capsule().stroke(Color.white.opacity(0.28), lineWidth: 0.8))
                            }
                        }
                    }
                    .padding(.horizontal, isLandscape ? 20 : 16)
                    .padding(.top, isLandscape ? 12 : 8)

                    Spacer()
                }

                if showDebugLog {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Debug Log (\(debugLogs.count))")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.yellow)
                            Spacer()
                            Button {
                                UIPasteboard.general.string = diagnosticReportText()
                                logCopiedToast = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                    logCopiedToast = false
                                }
                            } label: {
                                Text(logCopiedToast ? "Copied!" : "Report")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(logCopiedToast ? Color.green : Color.cyan)
                            }
                            .padding(.trailing, 4)
                            ShareLink(item: diagnosticReportText()) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.cyan)
                            }
                            .padding(.trailing, 6)
                            Button("Clear") { debugLogs.removeAll() }
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.75))
                            Button { showDebugLog = false } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.white.opacity(0.75))
                            }
                        }
                        ScrollView {
                            VStack(alignment: .leading, spacing: 3) {
                                if debugLogs.isEmpty {
                                    Text("No errors or 404s captured yet.")
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.white.opacity(0.55))
                                } else {
                                    ForEach(Array(debugLogs.enumerated()), id: \.offset) { _, line in
                                        Text(line)
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(line.contains("ERR") || line.contains("404") ? Color.red : Color.yellow)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 160)
                    }
                    .padding(12)
                    .background(Color.black.opacity(0.88), in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.yellow.opacity(0.35), lineWidth: 0.8))
                    .padding(14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, 44)
                }

                if showQuickKeyboard && !showPauseMenu {
                    VStack {
                        Spacer()
                        QuickKeyboardBar(
                            haptics: activeConfig.hapticsEnabled,
                            onKey: handleKey,
                            onClose: { showQuickKeyboard = false }
                        )
                    }
                }

                if showPauseMenu {
                    pauseMenuOverlay
                }

                if snapshotToast {
                    VStack {
                        Text("Screenshot saved to Photos")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(.top, 56)
                        Spacer()
                    }
                    .transition(.opacity)
                }

                if let autoMapToast {
                    VStack {
                        Label(autoMapToast, systemImage: "wand.and.stars")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.cyan)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().stroke(Color.cyan.opacity(0.4), lineWidth: 0.7))
                            .padding(.top, 56)
                        Spacer()
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                }
            }
        }
        .statusBarHidden(true)
        .onAppear {
            useCustomForThisGame = store.games.first(where: { $0.id == game.id })?.useCustomConfig ?? false
            isMuted = activeConfig.startMuted
            AppDelegate.configureAudioSession(mixWithOthers: isMuted)
            speedMultiplier = activeConfig.preferredSpeed
            webController.onLog = { msg in appendLog(msg) }
            hardwareController.onKey = handleKey
            hardwareController.onAnalog = { idx, x, y in
                NativeEngineBridge.setLibretroAnalog(index: idx, x: x, y: y)
            }
            hardwareController.onPlayer2Button = { down, code in
                NativeEngineBridge.sendLibretroButton(down: down, code: code, port: 1)
            }
            hardwareController.onPlayer2Analog = { idx, x, y in
                NativeEngineBridge.setLibretroAnalog(index: idx, x: x, y: y, port: 1)
            }
            hardwareController.mappingsProvider = { activeConfig.buttonMappings }
            hardwareController.swapABXYProvider = { activeConfig.swapPhysicalABXY }
            hardwareController.physicalRemapProvider = { activeConfig.physicalRemap }
            NativeEngineBridge.syncRetroAchievementsSession()
            hardwareController.start()
            if !game.engine.isNativeEngine {
                startServer()
            }
            if game.engine == .psx {
                loadPSXDiscs()
            }
            if activeConfig.autoDetectMappings && !useCustomForThisGame {
                let profile = store.detectKeyProfile(for: game)
                withAnimation {
                    autoMapToast = "Keys: \(profile.profileName)"
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                    withAnimation { autoMapToast = nil }
                }
            }
            scheduleFade()
        }
        .sheet(isPresented: $showMappingSheet) {
            GamepadMappingView(
                mappings: Binding(
                    get: { activeConfig.buttonMappings },
                    set: { newMappings in
                        var updated = activeConfig
                        updated.autoDetectMappings = false
                        updated.buttonMappings = newMappings
                        configBinding.wrappedValue = updated
                    }
                ),
                autoDetectAction: {
                    let profile = store.applyAutoDetectedMappings(for: game)
                    return profile
                }
            )
        }
        .sheet(isPresented: $showCheatsSheet) {
            if isLibretroEngine {
                LibretroCheatsView(gameId: game.id, gameTitle: game.title)
            } else {
                CheatToolView(webController: webController, gameId: game.id, gameTitle: game.title)
            }
        }
        .sheet(isPresented: $showCoreOptionsSheet) {
            CoreOptionsSheetView(gameTitle: game.title)
        }
        .sheet(isPresented: $showGallerySheet) {
            ScreenshotGalleryView(game: game)
        }
        .onDisappear {
            if isLaunchingNative && isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                _ = NativeEngineBridge.saveLibretroState(slot: 0)
            }
            wiiMotion.stop()
            externalDisplay.detachExternalView()
            fadeWorkItem?.cancel()
            hardwareController.stop()
            stopServer()
        }
    }

    private func diagnosticReportText() -> String {
        let profile = store.detectKeyProfile(for: game)
        let mappings = activeConfig.buttonMappings.map { "\($0.slot.rawValue)=\($0.binding.label)" }.joined(separator: ", ")
        let ios = UIDevice.current.systemVersion
        let model = UIDevice.current.model
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.7.0"
        let header = """
        === PocketRealm Diagnostic Report ===
        App: v\(ver) | Device: \(model) | iOS: \(ios)
        Game: \(game.title)
        Engine: \(game.engine.displayName) (\(game.engine.rawValue))
        Layout: \(activeConfig.style.rawValue) | Dir: \(activeConfig.directionalStyle.rawValue) | Filter: \(activeConfig.screenFilter.rawValue)
        Key Profile: \(profile.profileName) (\(profile.reason))
        Mappings: \(mappings)
        === Recent Log (\(debugLogs.count) lines) ===
        """
        let body = debugLogs.isEmpty ? "(no errors or 404s captured)" : debugLogs.joined(separator: "\n")
        return header + "\n" + body
    }

    private func appendLog(_ msg: String) {
        DispatchQueue.main.async {
            if debugLogs.count > 80 { debugLogs.removeFirst() }
            debugLogs.append(msg)
        }
    }

    private func handleKey(_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) {
        wakeControls()
        if game.engine == .rpgMakerXP && NativeEngineBridge.isMKXPZLinked {
            NativeEngineBridge.sendKey(down: down, code: code)
            return
        }
        if game.engine == .renpy && NativeEngineBridge.isRenPyLinked {
            NativeEngineBridge.sendRenPyKey(down: down, code: code)
            return
        }
        if game.engine == .rpgMaker2k && NativeEngineBridge.isEasyRPGLinked {
            NativeEngineBridge.sendEasyRPGKey(down: down, code: code)
            return
        }
        if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
            NativeEngineBridge.sendLibretroButton(down: down, code: code)
            return
        }
        webController.sendKey(down: down, keyCode: keyCode, key: key, code: code)
    }

    private func wakeControls() {
        if controlsFaded { controlsFaded = false }
        scheduleFade()
    }

    private func scheduleFade() {
        fadeWorkItem?.cancel()
        guard activeConfig.autoFadeControls else { return }
        let work = DispatchWorkItem {
            if !showPauseMenu && !isEditingLayout {
                controlsFaded = true
            }
        }
        fadeWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0, execute: work)
    }

    private var pauseMenuOverlay: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture { showPauseMenu = false }

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 15) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(game.title)
                                .font(.headline.weight(.bold))
                                .foregroundStyle(.white)
                            Text(game.engine.displayName)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.65))
                        }
                        Spacer()
                        Button { showPauseMenu = false } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.white.opacity(0.75))
                        }
                    }

                    // Quick Action Grid (Speed, Skip, Mute, Snap, Keys, Cheats, Logs)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                        Button {
                            let next: Double = speedMultiplier >= 4.0 ? 1.0 : (speedMultiplier == 1.0 ? 2.0 : speedMultiplier + 1.0)
                            speedMultiplier = next
                            var updated = activeConfig
                            updated.preferredSpeed = next
                            configBinding.wrappedValue = updated
                            if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                                NativeEngineBridge.setLibretroSpeed(speedMultiplier)
                            } else {
                                webController.setSpeed(speedMultiplier)
                            }
                        } label: {
                            quickActionTile(title: "\(Int(speedMultiplier))x", icon: "forward.fill", active: speedMultiplier > 1.0, activeColor: .indigo)
                        }

                        Button {
                            isSkipping.toggle()
                            webController.sendKey(down: isSkipping, keyCode: 17, key: "Control", code: "ControlLeft")
                        } label: {
                            quickActionTile(title: "Skip", icon: "fastforward.fill", active: isSkipping, activeColor: .purple)
                        }

                        Button {
                            isMuted.toggle()
                            var updated = activeConfig
                            updated.startMuted = isMuted
                            configBinding.wrappedValue = updated
                            AppDelegate.configureAudioSession(mixWithOthers: isMuted)
                            webController.setMuted(isMuted)
                        } label: {
                            quickActionTile(title: isMuted ? "Muted" : "Sound", icon: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill", active: isMuted, activeColor: .orange)
                        }

                        Button {
                            showPauseMenu = false
                            captureSnapshot { img in
                                guard let img else { return }
                                ScreenshotStore.save(img, for: game.id)
                                UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
                                withAnimation { snapshotToast = true }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                                    withAnimation { snapshotToast = false }
                                }
                            }
                        } label: {
                            quickActionTile(title: "Snap", icon: "camera.fill", active: false, activeColor: .blue)
                        }

                        Button {
                            showQuickKeyboard.toggle()
                            showPauseMenu = false
                        } label: {
                            quickActionTile(title: "Keys", icon: "keyboard.fill", active: showQuickKeyboard, activeColor: .cyan)
                        }

                        Button {
                            showCheatsSheet = true
                            showPauseMenu = false
                        } label: {
                            quickActionTile(title: "Cheats", icon: "wand.and.stars", active: false, activeColor: .pink)
                        }

                        Button {
                            showDebugLog.toggle()
                            showPauseMenu = false
                        } label: {
                            quickActionTile(title: "Logs", icon: "ladybug.fill", active: showDebugLog, activeColor: .yellow)
                        }

                        Button {
                            showGallerySheet = true
                            showPauseMenu = false
                        } label: {
                            quickActionTile(title: "Photos", icon: "photo.on.rectangle.angled", active: false, activeColor: .teal)
                        }

                        if isLibretroEngine {
                            Button {
                                showCoreOptionsSheet = true
                                showPauseMenu = false
                            } label: {
                                quickActionTile(title: "Core", icon: "slider.horizontal.3", active: false, activeColor: .orange)
                            }

                            Button {
                                isRewinding.toggle()
                                NativeEngineBridge.setLibretroRewinding(isRewinding)
                            } label: {
                                quickActionTile(title: isRewinding ? "Stop RW" : "Rewind", icon: "backward.fill", active: isRewinding, activeColor: .purple)
                            }
                        }
                    }

                    Toggle("Custom Settings for This Game", isOn: $useCustomForThisGame)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.9))
                        .onChange(of: useCustomForThisGame) { enabled in
                            store.setUseCustomConfig(enabled, for: game)
                        }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Rotation")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.7))
                        Picker("Rotation", selection: configBinding.orientationMode) {
                            ForEach(OrientationMode.allCases) { mode in
                                Text(mode.shortTitle).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: configBinding.wrappedValue.orientationMode) { newMode in
                            AppDelegate.applyOrientation(newMode)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Control Style")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.7))
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(ControlStyle.allCases) { style in
                                    Button {
                                        withAnimation(.spring(response: 0.28, dampingFraction: 0.74)) {
                                            var updated = activeConfig
                                            updated.autoLayoutByEngine = false
                                            updated.style = style
                                            configBinding.wrappedValue = updated
                                        }
                                    } label: {
                                        Text(style.shortTitle)
                                            .font(.caption.weight(.semibold))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(
                                                configBinding.style.wrappedValue == style
                                                    ? Color.cyan.opacity(0.32)
                                                    : Color.white.opacity(0.08),
                                                in: Capsule()
                                            )
                                            .overlay(
                                                Capsule().strokeBorder(
                                                    configBinding.style.wrappedValue == style
                                                        ? Color.cyan
                                                        : Color.white.opacity(0.18),
                                                    lineWidth: 1
                                                )
                                            )
                                            .foregroundStyle(.white)
                                    }
                                    .buttonStyle(TactilePressStyle(scale: 0.92))
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Direction Input")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.7))
                        Picker("Directional", selection: configBinding.directionalStyle) {
                            ForEach(DirectionalStyle.allCases) { dir in
                                Text(dir.shortTitle).tag(dir)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    VStack(spacing: 8) {
                        HStack {
                            Text("Opacity").font(.caption)
                            Spacer()
                            Text("\(Int(activeConfig.opacity * 100))%").font(.caption.monospacedDigit())
                        }
                        .foregroundStyle(.white.opacity(0.85))
                        Slider(value: configBinding.opacity, in: 0.2...1.0)

                        HStack {
                            Text("Size").font(.caption)
                            Spacer()
                            Text(String(format: "%.1fx", activeConfig.scale)).font(.caption.monospacedDigit())
                        }
                        .foregroundStyle(.white.opacity(0.85))
                        Slider(value: configBinding.scale, in: 0.7...1.4)
                    }

                    Toggle("Haptics", isOn: configBinding.hapticsEnabled)
                        .font(.subheadline).foregroundStyle(.white)
                    Toggle("Auto-Fade Idle Controls", isOn: configBinding.autoFadeControls)
                        .font(.subheadline).foregroundStyle(.white)
                    Toggle("Auto Layout Per Engine", isOn: configBinding.autoLayoutByEngine)
                        .font(.subheadline).foregroundStyle(.white)
                    Toggle("Auto-Detect Game Keys", isOn: configBinding.autoDetectMappings)
                        .font(.subheadline).foregroundStyle(.white)
                    Toggle("Action Labels (OK / RUN / SKIP)", isOn: configBinding.showActionLabels)
                        .font(.subheadline).foregroundStyle(.white)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Screen Filter")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.7))
                        Picker("Filter", selection: configBinding.screenFilter) {
                            ForEach(ScreenFilter.allCases) { f in
                                Text(f.rawValue).tag(f)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: configBinding.wrappedValue.screenFilter) { newFilter in
                            webController.applyScreenFilter(newFilter)
                            NativeEngineBridge.setLibretroShaderMode(newFilter)
                        }
                    }

                    if isLibretroEngine {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Internal Resolution (3D Quality)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.7))
                            Picker("Resolution", selection: configBinding.resolutionScale) {
                                Text("1x").tag(1)
                                Text("2x HD").tag(2)
                                Text("3x FHD").tag(3)
                                Text("4x 4K").tag(4)
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: configBinding.wrappedValue.resolutionScale) { newScale in
                                NativeEngineBridge.setLibretroResolutionScale(newScale)
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Aspect Ratio")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.7))
                            Picker("Aspect", selection: configBinding.aspectMode) {
                                ForEach(AspectMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Audio Volume: \(Int(configBinding.wrappedValue.audioVolume * 100))%")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.7))
                            Slider(value: configBinding.audioVolume, in: 0.0...2.0, step: 0.1)
                                .onChange(of: configBinding.wrappedValue.audioVolume) { vol in
                                    NativeEngineBridge.setLibretroVolume(vol)
                                }
                        }
                    }

                    // Quick Save / Quick Load Slots (1 / 2 / 3) for web games & native Libretro cores
                    if !game.engine.isNativeEngine || (isLibretroEngine && NativeEngineBridge.isLibretroLinked) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Save State Slot")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white.opacity(0.7))
                                Spacer()
                                Picker("Slot", selection: $selectedSaveSlot) {
                                    ForEach(1...5, id: \.self) { s in
                                        Text("\(s)").tag(s)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .frame(maxWidth: 200)
                            }
                            ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(1...10, id: \.self) { slot in
                                    let thumb = SaveThumbnailStore.load(for: game.id, slot: slot)
                                        ?? UIImage(contentsOfFile: store.saveRootURL(for: game).appendingPathComponent("state_slot_\(slot).png").path)
                                    let isSelected = selectedSaveSlot == slot
                                    Button {
                                        selectedSaveSlot = slot
                                    } label: {
                                        VStack(spacing: 4) {
                                            RoundedRectangle(cornerRadius: 8)
                                                .fill(Color.white.opacity(0.08))
                                                .frame(width: 68, height: 44)
                                                .overlay {
                                                    if let thumb {
                                                        Image(uiImage: thumb)
                                                            .resizable()
                                                            .scaledToFill()
                                                    } else {
                                                        Image(systemName: "photo")
                                                            .font(.caption2)
                                                            .foregroundStyle(.white.opacity(0.35))
                                                    }
                                                }
                                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 8)
                                                        .strokeBorder(isSelected ? Color.cyan : Color.white.opacity(0.14), lineWidth: isSelected ? 1.8 : 0.7)
                                                )
                                            Text("Slot \(slot)")
                                                .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                                                .foregroundStyle(isSelected ? .cyan : .white.opacity(0.7))
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            }
                            HStack(spacing: 10) {
                                Button {
                                    let slotToSave = selectedSaveSlot
                                    captureSnapshot { snap in
                                        if let snap {
                                            SaveThumbnailStore.save(snap, for: game.id, slot: slotToSave)
                                        }
                                    }
                                    showPauseMenu = false
                                    if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                                        _ = NativeEngineBridge.saveLibretroState(slot: slotToSave)
                                        withAnimation { autoMapToast = "Saved state to Slot \(slotToSave)" }
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                            withAnimation { autoMapToast = nil }
                                        }
                                    } else {
                                        webController.quickSave(slot: slotToSave) { msg in
                                            withAnimation { autoMapToast = msg }
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                                withAnimation { autoMapToast = nil }
                                            }
                                        }
                                    }
                                } label: {
                                    Label("Save \(selectedSaveSlot)", systemImage: "square.and.arrow.down.fill")
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(Color.green.opacity(0.28), in: RoundedRectangle(cornerRadius: 12))
                                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.green.opacity(0.55), lineWidth: 0.8))
                                        .foregroundStyle(.white)
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.95))

                                Button {
                                    showPauseMenu = false
                                    if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                                        _ = NativeEngineBridge.loadLibretroState(slot: selectedSaveSlot)
                                        withAnimation { autoMapToast = "Loaded state from Slot \(selectedSaveSlot)" }
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                            withAnimation { autoMapToast = nil }
                                        }
                                    } else {
                                        webController.quickLoad(slot: selectedSaveSlot) { msg in
                                            withAnimation { autoMapToast = msg }
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                                withAnimation { autoMapToast = nil }
                                            }
                                        }
                                    }
                                } label: {
                                    Label("Load \(selectedSaveSlot)", systemImage: "arrow.counterclockwise.circle.fill")
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(Color.blue.opacity(0.28), in: RoundedRectangle(cornerRadius: 12))
                                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.blue.opacity(0.55), lineWidth: 0.8))
                                        .foregroundStyle(.white)
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.95))
                            }
                        }
                    }

                    // PS1 Multi-Disc Switcher (.m3u playlists like Final Fantasy VII Disc 1 / 2 / 3)
                    if game.engine == .psx && psxDiscs.count > 1 {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("PS1 Disc Switcher")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.7))
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(Array(psxDiscs.enumerated()), id: \.offset) { idx, discURL in
                                        let active = idx == activeDiscIndex
                                        Button {
                                            switchPSXDisc(to: idx, url: discURL)
                                        } label: {
                                            Label("Disc \(idx + 1)", systemImage: active ? "opticaldisc.fill" : "opticaldisc")
                                                .font(.caption.weight(.bold))
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 7)
                                                .background(active ? Color.blue.opacity(0.6) : Color.white.opacity(0.1), in: Capsule())
                                                .foregroundStyle(.white)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Button {
                        showGallerySheet = true
                        showPauseMenu = false
                    } label: {
                        Label("Screenshot Gallery", systemImage: "photo.on.rectangle.angled")
                            .font(.caption.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.95))
                    Toggle("Extra Keys (Menu / Shift / F5)", isOn: configBinding.showExtraKeys)
                        .font(.subheadline).foregroundStyle(.white)

                    HStack(spacing: 10) {
                        Button {
                            showMappingSheet = true
                            showPauseMenu = false
                        } label: {
                            Label("Map Keys", systemImage: "gamecontroller.fill")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.purple.opacity(0.32), in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.purple.opacity(0.6), lineWidth: 0.8))
                                .foregroundStyle(.white)
                        }

                        if activeConfig.style.isFloatingCustomizable {
                            Button {
                                isEditingLayout = true
                                showPauseMenu = false
                            } label: {
                                Label("Move Controls", systemImage: "hand.draw")
                                    .font(.caption.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(Color.cyan.opacity(0.25), in: RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.cyan.opacity(0.6), lineWidth: 0.8))
                                    .foregroundStyle(.white)
                            }
                        }

                        Button {
                            var updated = activeConfig
                            updated.resetOffsets()
                            configBinding.wrappedValue = updated
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.caption.weight(.semibold))
                                .frame(width: 40, height: 34)
                                .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(.white)
                        }
                    }

                    HStack(spacing: 10) {
                        Button {
                            webController.reload()
                            showPauseMenu = false
                        } label: {
                            Label("Reload", systemImage: "arrow.clockwise")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(Color.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 14))
                                .foregroundStyle(.white)
                        }

                        Button {
                            stopServer()
                            store.closeActiveGame()
                        } label: {
                            Label("Exit Game", systemImage: "rectangle.portrait.and.arrow.right")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(Color.red.opacity(0.75), in: RoundedRectangle(cornerRadius: 14))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .padding(20)
            }
            .frame(maxWidth: 390, maxHeight: 560)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Color.white.opacity(0.22), lineWidth: 0.9))
            .padding(20)
            .shadow(color: .black.opacity(0.6), radius: 30, y: 12)
        }
    }

    private func crystalToolIcon(_ systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .frame(width: 28, height: 26)
        }
    }

    private func joiToolIcon(_ systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 28)
                .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
    }

    private func startServer() {
        let root = store.gameRootURL(for: game)
        let saves = store.saveRootURL(for: game)
        let srv = LocalGameServer(gameRoot: root, saveRoot: saves)
        srv.onLog = { msg in appendLog(msg) }
        self.server = srv
        srv.start { result in
            switch result {
            case .success(let port):
                self.gameURL = URL(string: "http://127.0.0.1:\(port)/index.html")
            case .failure(let error):
                self.serverError = error.localizedDescription
            }
        }
    }

    private func loadPSXDiscs() {
        let root = store.gameRootURL(for: game)
        let files = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        if let m3u = files.first(where: { $0.pathExtension.lowercased() == "m3u" }),
           let content = try? String(contentsOf: m3u, encoding: .utf8) {
            let lines = content.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty && !$0.hasPrefix("#") }
            psxDiscs = lines.map { root.appendingPathComponent($0) }
        } else {
            let exts: Set<String> = ["chd", "pbp", "cue", "iso"]
            psxDiscs = files.filter { exts.contains($0.pathExtension.lowercased()) }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        }
    }

    private func switchPSXDisc(to index: Int, url: URL) {
        activeDiscIndex = index
        showPauseMenu = false
        withAnimation { autoMapToast = "Switched to Disc \(index + 1): \(url.deletingPathExtension().lastPathComponent)" }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            withAnimation { autoMapToast = nil }
        }
        if isLaunchingNative {
            NativeEngineBridge.stopLibretro()
            let saveURL = store.saveRootURL(for: game)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                NativeEngineBridge.launchLibretro(romURL: url, saveURL: saveURL, coreHint: "pcsx_rearmed") { code in
                    isLaunchingNative = false
                    NativeEngineBridge.setLibretroVideoLayer(nil)
                    nativeEngineStatus = code == 0 ? "Game exited cleanly." : "PS1 exited with code \(code)."
                }
            }
        }
    }

    private func quickActionTile(title: String, icon: String, active: Bool, activeColor: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(active ? activeColor.opacity(0.55) : Color.white.opacity(0.11), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(active ? activeColor.opacity(0.85) : Color.white.opacity(0.12), lineWidth: 0.8)
        )
        .foregroundStyle(.white)
    }

    private func captureSnapshot(completion: @escaping (UIImage?) -> Void) {
        if !game.engine.isNativeEngine {
            webController.takeSnapshot(completion: completion)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                  let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first else {
                completion(nil)
                return
            }
            let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
            let img = renderer.image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
            }
            completion(img)
        }
    }

    private func stopServer() {
        server?.stop()
        server = nil
        gameURL = nil
    }
}

private final class MetalLayerHostView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
}

private struct LibretroVideoHost: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = MetalLayerHostView()
        view.backgroundColor = .black
        NativeEngineBridge.setLibretroVideoLayer(view.layer)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        NativeEngineBridge.setLibretroVideoLayer(uiView.layer)
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: ()) {
        NativeEngineBridge.setLibretroVideoLayer(nil)
    }
}

private enum SaveThumbnailStore {
    static func fileURL(for gameID: UUID, slot: Int) -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs
            .appendingPathComponent("PocketRealm", isDirectory: true)
            .appendingPathComponent("SaveThumbnails", isDirectory: true)
            .appendingPathComponent(gameID.uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("slot_\(slot).png")
    }

    static func save(_ image: UIImage, for gameID: UUID, slot: Int) {
        guard let data = image.jpegData(compressionQuality: 0.6) else { return }
        try? data.write(to: fileURL(for: gameID, slot: slot), options: .atomic)
    }

    static func load(for gameID: UUID, slot: Int) -> UIImage? {
        UIImage(contentsOfFile: fileURL(for: gameID, slot: slot).path)
    }
}
