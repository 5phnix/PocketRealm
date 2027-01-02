import SwiftUI

struct GamePlayerView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let game: GameEntry

    @StateObject private var webController = GameWebController()
    @StateObject private var hardwareController = GameControllerBridge()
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
    @State private var autoToastWorkItem: DispatchWorkItem?
    @State private var controlsFaded = false
    @State private var fadeWorkItem: DispatchWorkItem?
    @State private var useCustomForThisGame: Bool = false
    @State private var hasAutoLaunchedNative: Bool = false
    @State private var isNDSGame: Bool = false
    private let sessionTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private static let quickActionColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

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
        game.engine == .retro || game.engine == .psx || game.engine == .arcade || game.engine == .dos || game.engine == .pce
    }

    private var libretroCoreLabel: String {
        switch game.engine {
        case .arcade: return "Arcade"
        case .dos: return "DOS"
        case .pce: return "PC Engine"
        case .psx: return "PS1"
        default: return "Retro"
        }
    }

    private var libretroCoreHint: String {
        switch game.engine {
        case .arcade: return "fbneo"
        case .dos: return "dosbox"
        case .pce: return "pce"
        case .psx: return "pcsx_rearmed"
        default: return "mgba"
        }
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
                    nativeEngineView(isLandscape: isLandscape, geo: geo)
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
                                .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: controlsFaded)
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
                            .accessibilityHidden(true)
                        Text("Failed to launch game")
                            .font(.headline)
                            .lineLimit(1)
                            .foregroundStyle(.white)
                            .accessibilityAddTraits(.isHeader)
                        Text(serverError)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.7))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                        Button("Return to Library") {
                            store.closeActiveGame()
                        }
                        .lineLimit(1)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Color.white, in: Capsule())
                        .contentShape(Capsule())
                        .foregroundStyle(.black)
                        .accessibilityHint("Closes the game and returns to your library")
                    }
                    .padding()
                } else {
                    VStack(spacing: 12) {
                        ProgressView().tint(.white)
                        Text("Starting \(game.title)...")
                            .font(.subheadline)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                            .foregroundStyle(.white.opacity(0.8))
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                }

                // Optional Screen Filter tint + true CRT horizontal scanlines overlay
                if activeConfig.screenFilter == .warmCRT {
                    ZStack {
                        Color.orange.opacity(0.05)
                        Canvas { context, size in
                            var scanlines = Path()
                            var y: CGFloat = 0
                            while y < size.height {
                                scanlines.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
                                y += 3
                            }
                            context.fill(scanlines, with: .color(.black.opacity(0.18)))
                        }
                    }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                } else if activeConfig.screenFilter == .lcdGrid {
                    Canvas { context, size in
                        var rows = Path()
                        var y: CGFloat = 0
                        while y < size.height {
                            rows.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
                            y += 4
                        }
                        context.fill(rows, with: .color(.black.opacity(0.14)))

                        var cols = Path()
                        var x: CGFloat = 0
                        while x < size.width {
                            cols.addRect(CGRect(x: x, y: 0, width: 1, height: size.height))
                            x += 4
                        }
                        context.fill(cols, with: .color(.black.opacity(0.10)))
                    }
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                } else if activeConfig.screenFilter == .dmgGreen {
                    Color(red: 0.45, green: 0.58, blue: 0.15)
                        .opacity(0.20)
                        .blendMode(.multiply)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                } else if activeConfig.screenFilter == .crisp {
                    Rectangle()
                        .strokeBorder(Color.white.opacity(0.04), lineWidth: 1)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }

                // Crystal Edge / Dual Pill Pro / Neon Frame: sleek frosted corner pill toolbars
                playerOverlayChrome(isLandscape: isLandscape)
            }
        }
        .statusBarHidden(true)
        .onAppear {
            useCustomForThisGame = store.games.first(where: { $0.id == game.id })?.useCustomConfig ?? false
            isMuted = activeConfig.startMuted
            AppDelegate.configureAudioSession(mixWithOthers: isMuted)
            speedMultiplier = activeConfig.preferredSpeed
            if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                NativeEngineBridge.setLibretroVolume(activeConfig.audioVolume)
                NativeEngineBridge.setLibretroSpeed(activeConfig.preferredSpeed)
            }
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
            if game.engine == .retro {
                let root = store.gameRootURL(for: game)
                let files = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
                isNDSGame = files.contains { $0.pathExtension.lowercased() == "nds" }
            }
            if activeConfig.autoDetectMappings && !useCustomForThisGame {
                let profile = store.detectKeyProfile(for: game)
                showAutoToast("Keys: \(profile.profileName)", duration: 2.4)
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
            if isSkipping {
                isSkipping = false
                handleKey(false, 17, "Control", "ControlLeft")
            }
            if isRewinding {
                isRewinding = false
                NativeEngineBridge.setLibretroRewinding(false)
            }
            if isCorePaused {
                isCorePaused = false
                NativeEngineBridge.setLibretroPaused(false)
            }
            if game.engine == .rpgMakerXP {
                MKXPZOverlayWindowManager.shared.hide()
            }
            externalDisplay.detachExternalView()
            autoToastWorkItem?.cancel()
            fadeWorkItem?.cancel()
            hardwareController.stop()
            stopServer()
        }
    }

    @ViewBuilder
    private func playerOverlayChrome(isLandscape: Bool) -> some View {
    if (activeConfig.style == .crystalEdge || activeConfig.style == .dualPillPro || activeConfig.style == .neonFrame) && !showPauseMenu && !isEditingLayout {
        VStack {
            HStack {
                if activeConfig.style != .neonFrame {
                    HStack(spacing: 4) {
                        crystalToolIcon("xmark") {
                            exitActiveGame()
                        }
                        .accessibilityLabel("Exit game")
                    .accessibilityHint("Returns to the game library")
                        crystalToolIcon("rotate.right") {
                            rotateOrientation()
                        }
                        .accessibilityLabel("Rotate orientation")
                        .accessibilityHint("Switches between portrait and landscape")
                        crystalToolIcon("keyboard") {
                            showQuickKeyboard.toggle()
                        }
                        .accessibilityLabel("Toggle quick keyboard")
                        .accessibilityHint("Shows or hides the quick keyboard bar")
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
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                            .accessibilityHidden(true)
                        Text("Native")
                        Text("•")
                        Text(sessionSeconds >= 3600
                             ? String(format: "%d:%02d:%02d", sessionSeconds / 3600, (sessionSeconds % 3600) / 60, sessionSeconds % 60)
                             : String(format: "%02d:%02d", sessionSeconds / 60, sessionSeconds % 60))
                    }
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .lineLimit(1)
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.7))
                    .accessibilityElement(children: .combine)
                    .onReceive(sessionTimer) { _ in
                        if isLaunchingNative && !isCorePaused { sessionSeconds += 1 }
                    }
                }

                Spacer()

                HStack(spacing: 4) {
                    if activeConfig.style == .neonFrame {
                        crystalToolIcon("xmark") {
                            exitActiveGame()
                        }
                        .accessibilityLabel("Exit game")
                    .accessibilityHint("Returns to the game library")
                        crystalToolIcon("rotate.right") {
                            rotateOrientation()
                        }
                        .accessibilityLabel("Rotate orientation")
                        .accessibilityHint("Switches between portrait and landscape")
                        crystalToolIcon("keyboard") {
                            showQuickKeyboard.toggle()
                        }
                        .accessibilityLabel("Toggle quick keyboard")
                        .accessibilityHint("Shows or hides the quick keyboard bar")
                    }
                    crystalToolIcon("wand.and.stars") {
                        showCheatsSheet = true
                    }
                    .accessibilityLabel("Open cheats")
                    .accessibilityHint("Opens Cheat Studio")
                    if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                        crystalToolIcon(screenRecorder.isRecording ? "record.circle.fill" : "video.fill") {
                            screenRecorder.toggleRecording()
                        }
                        .accessibilityLabel(screenRecorder.isRecording ? "Stop screen recording" : "Start screen recording")
                        crystalToolIcon("forward.frame.fill") {
                            isCorePaused = true
                            NativeEngineBridge.stepLibretroFrame()
                            showAutoToast("Frame Step", duration: 1.0)
                        }
                        .accessibilityLabel("Step forward one frame")
                    }
                    crystalToolIcon("slider.horizontal.3") {
                        if isLibretroEngine {
                            showCoreOptionsSheet = true
                        } else {
                            showMappingSheet = true
                        }
                    }
                    .accessibilityLabel(isLibretroEngine ? "Open core options" : "Open key mapping")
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
                            .onDisappear {
                                if isRewinding {
                                    isRewinding = false
                                    NativeEngineBridge.setLibretroRewinding(false)
                                }
                            }
                            .accessibilityLabel("Hold to rewind")
                            .accessibilityHint("Rewinds gameplay while held")
                            .accessibilityAddTraits(.isButton)
                    }
                    if isNDSGame {
                        crystalToolIcon("rectangle.split.1x2") {
                            let layouts = ["top_bottom", "left_right", "hybrid_top"]
                            let current = UserDefaults.standard.string(forKey: "zrpg.ndsLayout") ?? "top_bottom"
                            let nextIdx = ((layouts.firstIndex(of: current) ?? 0) + 1) % layouts.count
                            let next = layouts[nextIdx]
                            UserDefaults.standard.set(next, forKey: "zrpg.ndsLayout")
                            NativeEngineBridge.setLibretroOption(key: "melonds_screen_layout", value: next)
                            showAutoToast("DS Layout: \(next.replacingOccurrences(of: "_", with: " ").capitalized)", duration: 1.8)
                        }
                        .accessibilityLabel("Cycle DS screen layout")
                        .accessibilityHint("Cycles Nintendo DS top and bottom screen layout")
                    }
                    Button {
                        cycleGameSpeed()
                    } label: {
                        Text("\(Int(speedMultiplier))×")
                            .font(.system(size: 11, weight: .bold))
                            .lineLimit(1)
                            .foregroundStyle(speedMultiplier > 1.0 ? Color.cyan : .white.opacity(0.9))
                            .frame(width: 28, height: 26)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Game speed \(Int(speedMultiplier))x")
                    .accessibilityHint("Cycles game speed from 1x up to 4x")
                    crystalToolIcon("pause.fill") {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85)) {
                            showPauseMenu = true
                        }
                    }
                    .accessibilityLabel("Open pause menu")
                    .accessibilityHint("Opens the in-game pause menu")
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
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: controlsFaded)
    }

    // JoiPlay-style compact top-center toolbar when using JoiPlay Pad
    if activeConfig.style == .joiPlayPad && !showPauseMenu && !isEditingLayout {
        VStack(spacing: 4) {
            Button {
                withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.85)) {
                    showJoiToolbar.toggle()
                }
            } label: {
                Image(systemName: showJoiToolbar ? "chevron.up" : "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(width: 28, height: 18)
                    .background(Color.black.opacity(0.55), in: Capsule())
                    .contentShape(Capsule())
                    .accessibilityHidden(true)
            }
            .accessibilityLabel(showJoiToolbar ? "Collapse toolbar" : "Expand toolbar")
            .accessibilityValue(showJoiToolbar ? "Expanded" : "Collapsed")
            .accessibilityHint("Shows or hides the JoiPlay toolbar")

            if showJoiToolbar {
                HStack(spacing: 8) {
                    joiToolIcon("xmark") {
                        stopServer()
                        store.closeActiveGame()
                    }
                    .accessibilityLabel("Exit game")
                    .accessibilityHint("Returns to the game library")
                    joiToolIcon("rotate.right") {
                        rotateOrientation()
                    }
                    .accessibilityLabel("Rotate screen")
                    .accessibilityHint("Switches between portrait and landscape")
                    joiToolIcon("keyboard") {
                        showQuickKeyboard.toggle()
                    }
                    .accessibilityLabel("Toggle quick keyboard")
                    .accessibilityHint("Shows or hides the quick keyboard bar")
                    joiToolIcon("slider.horizontal.3") {
                        showMappingSheet = true
                    }
                    .accessibilityLabel("Open key mapping")
                    .accessibilityHint("Opens button key mapping editor")
                    joiToolIcon("wand.and.stars") {
                        showCheatsSheet = true
                    }
                    .accessibilityLabel("Open cheats")
                    .accessibilityHint("Opens Cheat Studio")
                    joiToolIcon(speedMultiplier > 1.0 ? "bolt.fill" : "sun.max.fill") {
                        cycleGameSpeed()
                    }
                    .accessibilityLabel("Cycle game speed")
                    .accessibilityHint("Cycles game speed from 1x up to 4x")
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
                        .lineLimit(1)
                        .foregroundStyle(.black)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.cyan, in: Capsule())
                        .contentShape(Capsule())
                }
                .accessibilityHint("Saves your moved touch control positions")
            } else if hardwareController.isControllerConnected {
                Label(hardwareController.controllerName, systemImage: "gamecontroller.fill")
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.22), lineWidth: 0.7))
                    .accessibilityLabel("Connected controller: \(hardwareController.controllerName)")
            }

            Spacer()

            if !(activeConfig.style == .crystalEdge || activeConfig.style == .dualPillPro || activeConfig.style == .neonFrame) || showPauseMenu || isEditingLayout {
                Button {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.85)) {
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
                .accessibilityLabel(showPauseMenu ? "Close pause menu" : "Open pause menu")
                .accessibilityHint("Opens or closes the in-game pause menu")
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
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                    .foregroundStyle(.yellow)
                Spacer()
                Button {
                    UIPasteboard.general.string = diagnosticReportText()
                    logCopiedToast = true
                } label: {
                    Text(logCopiedToast ? "Copied!" : "Report")
                        .font(.caption2.weight(.semibold))
                        .lineLimit(1)
                        .foregroundStyle(logCopiedToast ? Color.green : Color.cyan)
                }
                .padding(.trailing, 4)
                .accessibilityLabel("Copy diagnostic report")
                .accessibilityHint("Copies engine and device diagnostics to clipboard")
                .task(id: logCopiedToast) {
                    guard logCopiedToast else { return }
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    logCopiedToast = false
                }
                ShareLink(item: diagnosticReportText()) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.cyan)
                        .padding(4)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Share diagnostic report")
                .accessibilityHint("Opens share sheet with the diagnostic report")
                .padding(.trailing, 6)
                Button("Clear") { debugLogs.removeAll() }
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .foregroundStyle(.white.opacity(0.75))
                    .accessibilityLabel("Clear debug log")
                    .accessibilityHint("Clears captured debug log lines")
                Button { showDebugLog = false } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.white.opacity(0.75))
                        .contentShape(Circle())
                }
                .accessibilityLabel("Close debug log")
                .accessibilityHint("Closes the debug log overlay")
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 3) {
                    if debugLogs.isEmpty {
                        Text("No errors or 404s captured yet.")
                            .font(.caption2.monospaced())
                            .lineLimit(2)
                            .foregroundStyle(.white.opacity(0.55))
                    } else {
                        ForEach(Array(debugLogs.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(line.contains("ERR") || line.contains("404") ? Color.red : Color.yellow)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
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
            Label("Screenshot saved to Gallery ✓", systemImage: "camera.fill")
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .accessibilityAddTraits(.updatesFrequently)
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.top, 56)
            Spacer()
        }
        .allowsHitTesting(false)
        .transition(.opacity)
        .task(id: snapshotToast) {
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            withAnimation(reduceMotion ? nil : .default) { snapshotToast = false }
        }
    }

    if let autoMapToast {
        VStack {
            Label(autoMapToast, systemImage: "wand.and.stars")
                .font(.caption.weight(.semibold))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.updatesFrequently)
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

    @ViewBuilder
    private func nativeEngineView(isLandscape: Bool, geo: GeometryProxy) -> some View {
        ZStack {
            VStack(spacing: 14) {
                Image(systemName: "cpu.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(game.engine.badgeColor)
                    .accessibilityHidden(true)
                Text(game.engine.displayName)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .accessibilityAddTraits(.isHeader)
                Text(nativeEngineStatus ?? NativeEngineBridge.statusMessage(for: game.engine))
                    .font(.subheadline)
                    .lineLimit(4)
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                if game.engine == .rpgMakerXP && NativeEngineBridge.isMKXPZLinked {
                    Button(isLaunchingNative ? "Launching mkxp-z…" : "Launch Game (mkxp-z)") {
                        launchMKXPZGame()
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .disabled(isLaunchingNative)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 11)
                    .background(game.engine.badgeColor, in: Capsule())
                    .contentShape(Capsule())
                    .foregroundStyle(.white)
                    .fontWeight(.semibold)
                    .buttonStyle(GlowPressStyle(tint: game.engine.badgeColor))
                    .onAppear {
                        if !hasAutoLaunchedNative && !isLaunchingNative {
                            hasAutoLaunchedNative = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                                if store.activeGame?.id == game.id && !isLaunchingNative { launchMKXPZGame() }
                            }
                        }
                    }
                } else if game.engine == .renpy && NativeEngineBridge.isRenPyLinked {
                    Button(isLaunchingNative ? "Launching Ren'Py…" : "Launch Game (Ren'Py 8)") {
                        launchRenPyGame()
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .disabled(isLaunchingNative)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 11)
                    .background(game.engine.badgeColor, in: Capsule())
                    .contentShape(Capsule())
                    .foregroundStyle(.white)
                    .fontWeight(.semibold)
                    .buttonStyle(GlowPressStyle(tint: game.engine.badgeColor))
                    .onAppear {
                        if !hasAutoLaunchedNative && !isLaunchingNative {
                            hasAutoLaunchedNative = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                                if store.activeGame?.id == game.id && !isLaunchingNative { launchRenPyGame() }
                            }
                        }
                    }
                } else if game.engine == .rpgMaker2k && NativeEngineBridge.isEasyRPGLinked {
                    Button(isLaunchingNative ? "Launching EasyRPG…" : "Launch Game (EasyRPG)") {
                        isLaunchingNative = true
                        nativeEngineStatus = "Starting EasyRPG Player (RM2k/2k3)…"
                        let gameRoot = store.gameRootURL(for: game)
                        let saveURL = store.saveRootURL(for: game)
                        try? FileManager.default.createDirectory(at: saveURL, withIntermediateDirectories: true)
                        NativeEngineBridge.launchEasyRPG(gameURL: gameRoot, saveURL: saveURL) { code in
                            store.backupSavesOnExit(for: game)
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
                    .contentShape(Capsule())
                    .foregroundStyle(.white)
                    .fontWeight(.semibold)
                    .buttonStyle(GlowPressStyle(tint: game.engine.badgeColor))
                } else if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                    let coreLabel = libretroCoreLabel
                    let coreHint = libretroCoreHint
                    let autoSaveExists = FileManager.default.fileExists(
                        atPath: store.saveRootURL(for: game).appendingPathComponent("state_slot_0.state").path
                    )
                    Button(isLaunchingNative ? "Running \(coreLabel)…" : "Launch Game (\(coreLabel))") {
                        launchLibretroGame(loadAutoSave: activeConfig.autoLoadLastState && autoSaveExists)
                    }
                    .disabled(isLaunchingNative)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 11)
                    .background(game.engine.badgeColor, in: Capsule())
                    .contentShape(Capsule())
                    .foregroundStyle(.white)
                    .fontWeight(.semibold)
                    .buttonStyle(GlowPressStyle(tint: game.engine.badgeColor))

                    if autoSaveExists && !isLaunchingNative {
                        Button {
                            launchLibretroGame(loadAutoSave: true)
                        } label: {
                            Label("Resume Auto-Save", systemImage: "clock.arrow.circlepath")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 9)
                                .background(Color.green.opacity(0.25), in: Capsule())
                                .overlay(Capsule().strokeBorder(Color.green.opacity(0.6), lineWidth: 1))
                                .contentShape(Capsule())
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.95))
                        .accessibilityHint("Resumes from the most recent auto-save state")
                    }
                }
                Button("Return to Library") {
                    if isLaunchingNative {
                        if game.engine == .renpy {
                            NativeEngineBridge.stopRenPy()
                        } else if game.engine == .rpgMaker2k {
                            NativeEngineBridge.stopEasyRPG()
                        } else if isLibretroEngine {
                            NativeEngineBridge.stopLibretro()
                            NativeEngineBridge.setLibretroVideoLayer(nil)
                        } else {
                            NativeEngineBridge.stopMKXPZ()
                        }
                    }
                    store.closeActiveGame()
                }
                .lineLimit(1)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(Color.white, in: Capsule())
                .contentShape(Capsule())
                .foregroundStyle(.black)
                .padding(.top, 6)
                .accessibilityHint("Closes the active game view and returns to the library")
            }

            // Live libretro framebuffer layer + VirtualGamepad overlay
            if isLaunchingNative && isLibretroEngine {
                if externalDisplay.isExternalDisplayConnected {
                    VStack(spacing: 10) {
                        Image(systemName: "tv.fill")
                            .font(.system(size: 38))
                            .foregroundStyle(.cyan)
                            .accessibilityHidden(true)
                        Text("TV Console Mode (\(externalDisplay.externalResolutionLabel))")
                            .font(.headline.weight(.bold))
                            .lineLimit(1)
                            .accessibilityAddTraits(.isHeader)
                            .foregroundStyle(.white)
                        Text("Video is playing on your TV. Use your iPhone as the controller.")
                            .font(.caption)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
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
                        .onDisappear {
                            NativeEngineBridge.setLibretroPointer(down: false, x: 0, y: 0)
                        }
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
                                .lineLimit(1)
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
                                .onDisappear {
                                    NativeEngineBridge.sendLibretroButton(down: false, code: "KeyQ")
                                    NativeEngineBridge.sendLibretroButton(down: false, code: "KeyW")
                                }
                                .accessibilityLabel("Macro L1 plus R1")
                                .accessibilityHint("Holds L1 and R1 together")
                            Button("A+B") {}
                                .font(.caption2.weight(.bold))
                                .lineLimit(1)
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
                                .onDisappear {
                                    NativeEngineBridge.sendLibretroButton(down: false, code: "KeyZ")
                                    NativeEngineBridge.sendLibretroButton(down: false, code: "KeyX")
                                }
                                .accessibilityLabel("Macro A plus B")
                                .accessibilityHint("Holds A and B together")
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
    }

    private func launchMKXPZGame() {
        guard !isLaunchingNative else { return }
        isLaunchingNative = true
        nativeEngineStatus = "Starting mkxp-z native engine…"
        let gameRoot = store.gameRootURL(for: game)
        let saveURL = store.saveRootURL(for: game)
        try? FileManager.default.createDirectory(at: saveURL, withIntermediateDirectories: true)
        MKXPZOverlayWindowManager.shared.show(
            config: configBinding,
            gameId: game.id,
            gameTitle: game.title,
            onKey: handleKey,
            onSaveConfig: { newConfig in
                store.setUseCustomConfig(true, for: game)
                store.updateEffectiveConfig(newConfig, for: game)
                useCustomForThisGame = true
            },
            onExit: { NativeEngineBridge.stopMKXPZ() }
        )
        NativeEngineBridge.launchMKXPZ(gameURL: gameRoot, saveURL: saveURL) { code in
            MKXPZCheatSession.shared.setGodMode(false)
            MKXPZOverlayWindowManager.shared.hide()
            store.backupSavesOnExit(for: game)
            isLaunchingNative = false
            if code == 0 {
                store.closeActiveGame()
            } else {
                nativeEngineStatus = "mkxp-z exited with code \(code)."
            }
        }
    }

    private func launchRenPyGame() {
        guard !isLaunchingNative else { return }
        isLaunchingNative = true
        nativeEngineStatus = "Starting Ren'Py 8 native engine…"
        let gameRoot = store.gameRootURL(for: game)
        let saveURL = store.saveRootURL(for: game)
        try? FileManager.default.createDirectory(at: saveURL, withIntermediateDirectories: true)
        NativeEngineBridge.launchRenPy(gameURL: gameRoot, saveURL: saveURL) { code in
            store.backupSavesOnExit(for: game)
            isLaunchingNative = false
            if code == 0 {
                store.closeActiveGame()
            } else {
                nativeEngineStatus = "Ren'Py exited with code \(code)."
            }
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
        guard !msg.isEmpty else { return }
        DispatchQueue.main.async {
            if debugLogs.count >= 80 {
                debugLogs.removeFirst(debugLogs.count - 79)
            }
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
                .accessibilityLabel("Dismiss pause menu")
                .accessibilityHint("Closes the pause menu and resumes gameplay")
                .accessibilityAddTraits(.isButton)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 15) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(game.title)
                                .font(.headline.weight(.bold))
                                .lineLimit(1)
                                .foregroundStyle(.white)
                                .accessibilityAddTraits(.isHeader)
                            Text(game.engine.displayName)
                                .font(.caption)
                                .lineLimit(1)
                                .foregroundStyle(.white.opacity(0.65))
                        }
                        Spacer()
                        Button { showPauseMenu = false } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.white.opacity(0.75))
                                .contentShape(Circle())
                        }
                        .accessibilityLabel("Close pause menu")
                        .accessibilityHint("Closes the pause menu and resumes gameplay")
                    }

                    // Quick Action Grid (Speed, Skip, Mute, Snap, Keys, Cheats, Logs)
                    LazyVGrid(columns: Self.quickActionColumns, spacing: 8) {
                        Button {
                            cycleGameSpeed(persist: true)
                        } label: {
                            quickActionTile(title: "\(Int(speedMultiplier))x", icon: "forward.fill", active: speedMultiplier > 1.0, activeColor: .indigo)
                        }
                        .accessibilityLabel("Game speed \(Int(speedMultiplier))x")
                        .accessibilityHint("Cycles game speed from 1x up to 4x")

                        Button {
                            isSkipping.toggle()
                            handleKey(isSkipping, 17, "Control", "ControlLeft")
                        } label: {
                            quickActionTile(title: "Skip", icon: "fastforward.fill", active: isSkipping, activeColor: .purple)
                        }
                        .accessibilityLabel(isSkipping ? "Stop dialogue skip" : "Hold Control to skip dialogue")
                        .accessibilityAddTraits(isSkipping ? .isSelected : [])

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
                        .accessibilityLabel(isMuted ? "Unmute audio" : "Mute audio")
                        .accessibilityAddTraits(isMuted ? .isSelected : [])

                        Button {
                            showPauseMenu = false
                            captureSnapshot { img in
                                guard let img else { return }
                                ScreenshotStore.save(img, for: game.id)
                                UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
                                withAnimation(reduceMotion ? nil : .default) { snapshotToast = true }
                            }
                        } label: {
                            quickActionTile(title: "Snap", icon: "camera.fill", active: false, activeColor: .blue)
                        }
                        .accessibilityLabel("Take screenshot")
                        .accessibilityHint("Captures a screenshot to Gallery and Photos")

                        Button {
                            showQuickKeyboard.toggle()
                            showPauseMenu = false
                        } label: {
                            quickActionTile(title: "Keys", icon: "keyboard.fill", active: showQuickKeyboard, activeColor: .cyan)
                        }
                        .accessibilityLabel("Toggle quick keyboard")
                        .accessibilityAddTraits(showQuickKeyboard ? .isSelected : [])

                        Button {
                            showCheatsSheet = true
                            showPauseMenu = false
                        } label: {
                            quickActionTile(title: "Cheats", icon: "wand.and.stars", active: false, activeColor: .pink)
                        }
                        .accessibilityLabel("Open cheats")
                        .accessibilityHint("Opens Cheat Studio")

                        Button {
                            showDebugLog.toggle()
                            showPauseMenu = false
                        } label: {
                            quickActionTile(title: "Logs", icon: "ladybug.fill", active: showDebugLog, activeColor: .yellow)
                        }
                        .accessibilityLabel("Toggle debug log")
                        .accessibilityAddTraits(showDebugLog ? .isSelected : [])

                        Button {
                            showGallerySheet = true
                            showPauseMenu = false
                        } label: {
                            quickActionTile(title: "Photos", icon: "photo.on.rectangle.angled", active: false, activeColor: .teal)
                        }
                        .accessibilityLabel("Screenshot gallery")
                        .accessibilityHint("Opens saved screenshots for this game")

                        if isLibretroEngine {
                            Button {
                                showCoreOptionsSheet = true
                                showPauseMenu = false
                            } label: {
                                quickActionTile(title: "Core", icon: "slider.horizontal.3", active: false, activeColor: .orange)
                            }
                            .accessibilityLabel("Open core options")
                            .accessibilityHint("Configures libretro core graphics and audio options")

                            Button {
                                isRewinding.toggle()
                                NativeEngineBridge.setLibretroRewinding(isRewinding)
                            } label: {
                                quickActionTile(title: isRewinding ? "Stop RW" : "Rewind", icon: "backward.fill", active: isRewinding, activeColor: .purple)
                            }
                            .accessibilityLabel(isRewinding ? "Stop rewinding" : "Start rewinding")
                            .accessibilityHint("Toggles libretro gameplay rewind")
                            .accessibilityAddTraits(isRewinding ? .isSelected : [])
                        }
                    }

                    Toggle("Custom Settings for This Game", isOn: $useCustomForThisGame)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.9))
                        .onChange(of: useCustomForThisGame) { enabled in
                            store.setUseCustomConfig(enabled, for: game)
                        }
                        .accessibilityHint("Stores independent control and display settings for this game")

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Rotation")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.7))
                            .accessibilityHidden(true)
                        Picker("Rotation", selection: configBinding.orientationMode) {
                            ForEach(OrientationMode.allCases) { mode in
                                Text(mode.shortTitle).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel("Rotation mode")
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
                                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.74)) {
                                            var updated = activeConfig
                                            updated.autoLayoutByEngine = false
                                            updated.style = style
                                            configBinding.wrappedValue = updated
                                        }
                                    } label: {
                                        Text(style.shortTitle)
                                            .font(.caption.weight(.semibold))
                                            .lineLimit(1)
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
                                            .contentShape(Capsule())
                                    }
                                    .buttonStyle(TactilePressStyle(scale: 0.92))
                                    .accessibilityLabel("\(style.shortTitle) control style")
                                    .accessibilityAddTraits(configBinding.style.wrappedValue == style ? .isSelected : [])
                                    .accessibilityHint("Applies \(style.shortTitle) controller layout")
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Direction Input")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.7))
                            .accessibilityHidden(true)
                        Picker("Directional", selection: configBinding.directionalStyle) {
                            ForEach(DirectionalStyle.allCases) { dir in
                                Text(dir.shortTitle).tag(dir)
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel("Direction input style")
                    }

                    VStack(spacing: 8) {
                        HStack {
                            Text("Opacity").font(.caption)
                            Spacer()
                            Text("\(Int(activeConfig.opacity * 100))%").font(.caption.monospacedDigit())
                        }
                        .foregroundStyle(.white.opacity(0.85))
                        .accessibilityHidden(true)
                        Slider(value: configBinding.opacity, in: 0.2...1.0)
                            .accessibilityLabel("Controls opacity")
                            .accessibilityValue("\(Int(activeConfig.opacity * 100)) percent")

                        HStack {
                            Text("Size").font(.caption)
                            Spacer()
                            Text(String(format: "%.1fx", activeConfig.scale)).font(.caption.monospacedDigit())
                        }
                        .foregroundStyle(.white.opacity(0.85))
                        .accessibilityHidden(true)
                        Slider(value: configBinding.scale, in: 0.7...1.4)
                            .accessibilityLabel("Controls size")
                            .accessibilityValue(String(format: "%.1fx", activeConfig.scale))
                    }

                    Toggle("Haptics", isOn: configBinding.hapticsEnabled)
                        .font(.subheadline).foregroundStyle(.white)
                        .accessibilityHint("Enables tactile vibration on virtual button presses")
                    Toggle("Auto-Fade Idle Controls", isOn: configBinding.autoFadeControls)
                        .font(.subheadline).foregroundStyle(.white)
                        .accessibilityHint("Fades touch controls after inactivity")
                    Toggle("Auto Layout Per Engine", isOn: configBinding.autoLayoutByEngine)
                        .font(.subheadline).foregroundStyle(.white)
                        .accessibilityHint("Automatically picks a recommended controller layout per engine")
                    Toggle("Auto-Detect Game Keys", isOn: configBinding.autoDetectMappings)
                        .font(.subheadline).foregroundStyle(.white)
                        .accessibilityHint("Detects optimal key bindings from game files")
                    Toggle("Action Labels (OK / RUN / SKIP)", isOn: configBinding.showActionLabels)
                        .font(.subheadline).foregroundStyle(.white)
                        .accessibilityHint("Shows RPG action names instead of raw key labels")
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Screen Filter")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.7))
                            .accessibilityHidden(true)
                        Picker("Filter", selection: configBinding.screenFilter) {
                            ForEach(ScreenFilter.allCases) { f in
                                Text(f.rawValue).tag(f)
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel("Screen filter")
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
                                .accessibilityHidden(true)
                            Picker("Resolution", selection: configBinding.resolutionScale) {
                                Text("1x").tag(1)
                                Text("2x HD").tag(2)
                                Text("3x FHD").tag(3)
                                Text("4x 4K").tag(4)
                            }
                            .pickerStyle(.segmented)
                            .accessibilityLabel("Internal resolution scale")
                            .onChange(of: configBinding.wrappedValue.resolutionScale) { newScale in
                                NativeEngineBridge.setLibretroResolutionScale(newScale)
                            }
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Aspect Ratio")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.7))
                                .accessibilityHidden(true)
                            Picker("Aspect", selection: configBinding.aspectMode) {
                                ForEach(AspectMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .accessibilityLabel("Aspect ratio")
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Audio Volume: \(Int(configBinding.wrappedValue.audioVolume * 100))%")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.7))
                                .accessibilityHidden(true)
                            Slider(value: configBinding.audioVolume, in: 0.0...2.0, step: 0.1)
                                .accessibilityLabel("Audio volume")
                                .accessibilityValue("\(Int(configBinding.wrappedValue.audioVolume * 100)) percent")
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
                                    .lineLimit(1)
                                    .accessibilityAddTraits(.isHeader)
                                    .foregroundStyle(.white.opacity(0.7))
                                Spacer()
                                Picker("Slot", selection: $selectedSaveSlot) {
                                    ForEach(1...5, id: \.self) { s in
                                        Text("\(s)").tag(s)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .frame(maxWidth: 200)
                                .accessibilityLabel("Select save slot")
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
                                                            .accessibilityHidden(true)
                                                    }
                                                }
                                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 8)
                                                        .strokeBorder(isSelected ? Color.cyan : Color.white.opacity(0.14), lineWidth: isSelected ? 1.8 : 0.7)
                                                )
                                            Text("Slot \(slot)")
                                                .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                                                .lineLimit(1)
                                                .foregroundStyle(isSelected ? .cyan : .white.opacity(0.7))
                                        }
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Save slot \(slot)")
                                    .accessibilityAddTraits(isSelected ? .isSelected : [])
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
                                        showAutoToast("Saved state to Slot \(slotToSave)")
                                    } else {
                                        webController.quickSave(slot: slotToSave) { msg in
                                            showAutoToast(msg)
                                        }
                                    }
                                } label: {
                                    Label("Save \(selectedSaveSlot)", systemImage: "square.and.arrow.down.fill")
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(Color.green.opacity(0.28), in: RoundedRectangle(cornerRadius: 12))
                                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.green.opacity(0.55), lineWidth: 0.8))
                                        .contentShape(RoundedRectangle(cornerRadius: 12))
                                        .foregroundStyle(.white)
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.95))
                                .accessibilityHint("Saves current progress to slot \(selectedSaveSlot)")

                                Button {
                                    showPauseMenu = false
                                    if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                                        _ = NativeEngineBridge.loadLibretroState(slot: selectedSaveSlot)
                                        showAutoToast("Loaded state from Slot \(selectedSaveSlot)")
                                    } else {
                                        webController.quickLoad(slot: selectedSaveSlot) { msg in
                                            showAutoToast(msg)
                                        }
                                    }
                                } label: {
                                    Label("Load \(selectedSaveSlot)", systemImage: "arrow.counterclockwise.circle.fill")
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(Color.blue.opacity(0.28), in: RoundedRectangle(cornerRadius: 12))
                                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.blue.opacity(0.55), lineWidth: 0.8))
                                        .contentShape(RoundedRectangle(cornerRadius: 12))
                                        .foregroundStyle(.white)
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.95))
                                .accessibilityHint("Loads saved progress from slot \(selectedSaveSlot)")
                            }
                        }
                    }

                    // PS1 Multi-Disc Switcher (.m3u playlists like Final Fantasy VII Disc 1 / 2 / 3)
                    if game.engine == .psx && psxDiscs.count > 1 {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("PS1 Disc Switcher")
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .accessibilityAddTraits(.isHeader)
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
                                                .lineLimit(1)
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 7)
                                                .background(active ? Color.blue.opacity(0.6) : Color.white.opacity(0.1), in: Capsule())
                                                .contentShape(Capsule())
                                                .foregroundStyle(.white)
                                        }
                                        .accessibilityAddTraits(active ? .isSelected : [])
                                        .accessibilityHint("Switches PlayStation disc to Disc \(idx + 1)")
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
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                            .contentShape(RoundedRectangle(cornerRadius: 12))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.95))
                    .accessibilityHint("Opens saved screenshots for \(game.title)")
                    Toggle("Extra Keys (Menu / Shift / F5)", isOn: configBinding.showExtraKeys)
                        .font(.subheadline).foregroundStyle(.white)
                        .accessibilityHint("Shows extra shortcut keys above the virtual pad")

                    HStack(spacing: 10) {
                        Button {
                            showMappingSheet = true
                            showPauseMenu = false
                        } label: {
                            Label("Map Keys", systemImage: "gamecontroller.fill")
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.purple.opacity(0.32), in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.purple.opacity(0.6), lineWidth: 0.8))
                                .contentShape(RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(.white)
                        }
                        .accessibilityHint("Opens button key mapping editor")

                        if activeConfig.style.isFloatingCustomizable {
                            Button {
                                isEditingLayout = true
                                showPauseMenu = false
                            } label: {
                                Label("Move Controls", systemImage: "hand.draw")
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(Color.cyan.opacity(0.25), in: RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.cyan.opacity(0.6), lineWidth: 0.8))
                                    .contentShape(RoundedRectangle(cornerRadius: 12))
                                    .foregroundStyle(.white)
                            }
                            .accessibilityHint("Lets you drag on-screen controls to custom positions")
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
                                .contentShape(RoundedRectangle(cornerRadius: 12))
                                .foregroundStyle(.white)
                        }
                        .accessibilityLabel("Reset control positions")
                        .accessibilityHint("Restores default on-screen control positions")
                    }

                    HStack(spacing: 10) {
                        Button {
                            if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
                                NativeEngineBridge.resetLibretro()
                            } else {
                                webController.reload()
                            }
                            showPauseMenu = false
                        } label: {
                            Label(isLibretroEngine ? "Reset" : "Reload", systemImage: "arrow.clockwise")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(Color.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 14))
                                .contentShape(RoundedRectangle(cornerRadius: 14))
                                .foregroundStyle(.white)
                        }
                        .accessibilityHint("Restarts the active game session")

                        Button {
                            exitActiveGame()
                        } label: {
                            Label("Exit Game", systemImage: "rectangle.portrait.and.arrow.right")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(Color.red.opacity(0.75), in: RoundedRectangle(cornerRadius: 14))
                                .contentShape(RoundedRectangle(cornerRadius: 14))
                                .foregroundStyle(.white)
                        }
                        .accessibilityHint("Closes the game and returns to the library")
                    }
                }
                .padding(20)
            }
            .frame(maxWidth: 390, maxHeight: 560)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Color.white.opacity(0.22), lineWidth: 0.9))
            .padding(20)
            .shadow(color: .black.opacity(0.6), radius: 30, y: 12)
            .accessibilityAddTraits(.isModal)
        }
    }

    private func crystalToolIcon(_ systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .frame(width: 28, height: 26)
                .contentShape(Rectangle())
        }
    }

    private func joiToolIcon(_ systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 28)
                .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 6))
                .contentShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
    }

    private func startServer() {
        stopServer()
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

    private func exitActiveGame() {
        stopServer()
        if isLaunchingNative { NativeEngineBridge.stopMKXPZ() }
        store.closeActiveGame()
    }

    private func rotateOrientation() {
        let next: OrientationMode = activeConfig.orientationMode == .landscape ? .portrait : .landscape
        var updated = activeConfig
        updated.orientationMode = next
        configBinding.wrappedValue = updated
        AppDelegate.applyOrientation(next)
    }

    private func cycleGameSpeed(persist: Bool = false) {
        let next: Double = speedMultiplier >= 4.0 ? 1.0 : (speedMultiplier == 1.0 ? 2.0 : speedMultiplier + 1.0)
        speedMultiplier = next
        if persist {
            var updated = activeConfig
            updated.preferredSpeed = next
            configBinding.wrappedValue = updated
        }
        if isLibretroEngine && NativeEngineBridge.isLibretroLinked {
            NativeEngineBridge.setLibretroSpeed(speedMultiplier)
        } else {
            webController.setSpeed(speedMultiplier)
        }
    }

    private func launchLibretroGame(loadAutoSave: Bool) {
        guard !isLaunchingNative else { return }
        let coreLabel = libretroCoreLabel
        let coreHint = libretroCoreHint
        nativeEngineStatus = loadAutoSave ? "Resuming \(coreLabel) auto-save…" : "Starting \(coreLabel) core…"
        let gameRoot = store.gameRootURL(for: game)
        guard let romURL = firstRetroROMURL(in: gameRoot) else {
            nativeEngineStatus = "No ROM/disc image found inside game folder."
            return
        }
        runLibretro(romURL: romURL, coreHint: coreHint, loadAutoSave: loadAutoSave)
    }

    private func runLibretro(romURL: URL, coreHint: String, loadAutoSave: Bool) {
        isLaunchingNative = true
        NativeEngineBridge.installLibretroRumbleHandler(true)
        let saveURL = store.saveRootURL(for: game)
        try? FileManager.default.createDirectory(at: saveURL, withIntermediateDirectories: true)
        NativeEngineBridge.setLibretroResolutionScale(activeConfig.resolutionScale)
        NativeEngineBridge.setLibretroShaderMode(activeConfig.screenFilter)
        NativeEngineBridge.launchLibretro(romURL: romURL, saveURL: saveURL, coreHint: coreHint) { code in
            store.backupSavesOnExit(for: game)
            isLaunchingNative = false
            NativeEngineBridge.installLibretroRumbleHandler(false)
            NativeEngineBridge.setLibretroVideoLayer(nil)
            nativeEngineStatus = code == 0 ? "Game exited cleanly." : "Core exited with code \(code)."
        }
        if loadAutoSave {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                guard store.activeGame?.id == game.id, isLaunchingNative else { return }
                _ = NativeEngineBridge.loadLibretroState(slot: 0)
            }
        }
    }

    private func firstRetroROMURL(in root: URL) -> URL? {
        let romFiles = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return romFiles.first(where: { GameImporter.retroExtensions.contains($0.pathExtension.lowercased()) })
    }

    private func loadPSXDiscs() {
        let root = store.gameRootURL(for: game)
        let files = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        if let m3u = files.first(where: { $0.pathExtension.lowercased() == "m3u" }),
           let content = (try? String(contentsOf: m3u, encoding: .utf8)) ?? (try? String(contentsOf: m3u, encoding: .isoLatin1)) {
            let lines = content.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty && !$0.hasPrefix("#") }
            psxDiscs = lines.map { root.appendingPathComponent($0) }
        } else {
            let exts: Set<String> = ["chd", "pbp", "cue", "iso"]
            psxDiscs = files.filter { exts.contains($0.pathExtension.lowercased()) }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        }
    }

    private func showAutoToast(_ message: String, duration: TimeInterval = 2.0) {
        let apply = {
            autoToastWorkItem?.cancel()
            withAnimation(reduceMotion ? nil : .default) { autoMapToast = message }
            let work = DispatchWorkItem {
                if autoMapToast == message {
                    withAnimation(reduceMotion ? nil : .default) { autoMapToast = nil }
                }
            }
            autoToastWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: work)
        }
        if Thread.isMainThread {
            apply()
        } else {
            DispatchQueue.main.async(execute: apply)
        }
    }

    private func switchPSXDisc(to index: Int, url: URL) {
        activeDiscIndex = index
        showPauseMenu = false
        showAutoToast("Switched to Disc \(index + 1): \(url.deletingPathExtension().lastPathComponent)", duration: 2.4)
        if isLaunchingNative {
            NativeEngineBridge.stopLibretro()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                guard store.activeGame?.id == game.id else { return }
                runLibretro(romURL: url, coreHint: "pcsx_rearmed", loadAutoSave: false)
            }
        }
    }

    private func quickActionTile(title: String, icon: String, active: Bool, activeColor: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .accessibilityHidden(true)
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
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .foregroundStyle(.white)
    }

    private func captureSnapshot(completion: @escaping (UIImage?) -> Void) {
        if !game.engine.isNativeEngine {
            webController.takeSnapshot(completion: completion)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first,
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
    static func fileURL(for gameID: UUID, slot: Int, createDirectory: Bool = false) -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = docs
            .appendingPathComponent("PocketRealm", isDirectory: true)
            .appendingPathComponent("SaveThumbnails", isDirectory: true)
            .appendingPathComponent(gameID.uuidString, isDirectory: true)
        if createDirectory {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir.appendingPathComponent("slot_\(slot).png")
    }

    static func save(_ image: UIImage, for gameID: UUID, slot: Int) {
        guard let data = image.jpegData(compressionQuality: 0.6) else { return }
        let url = fileURL(for: gameID, slot: slot, createDirectory: true)
        do {
            try data.write(to: url, options: .atomic)
        } catch {
            EngineLogger.shared.log("[SaveThumbnail] Failed saving slot \(slot): \(error.localizedDescription)")
        }
    }

    static func load(for gameID: UUID, slot: Int) -> UIImage? {
        UIImage(contentsOfFile: fileURL(for: gameID, slot: slot).path)
    }
}
