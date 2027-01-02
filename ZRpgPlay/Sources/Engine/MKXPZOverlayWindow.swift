import SwiftUI
import UIKit
import GameController

@MainActor
final class MKXPZOverlayWindowManager {
    static let shared = MKXPZOverlayWindowManager()
    private var overlayWindow: UIWindow?

    private init() {}

    func show(
        config: Binding<ControlConfig>,
        gameId: UUID? = nil,
        gameTitle: String? = nil,
        onKey: @escaping (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void,
        onSaveConfig: ((ControlConfig) -> Void)? = nil,
        onExit: @escaping () -> Void
    ) {
        hide()

        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let activeScene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else {
            return
        }

        let window = UIWindow(windowScene: activeScene)
        window.frame = activeScene.coordinateSpace.bounds
        window.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.normal.rawValue + 20)
        window.backgroundColor = .clear

        let rootView = MKXPZOverlayView(
            config: config,
            gameId: gameId,
            gameTitle: gameTitle,
            onKey: onKey,
            onSaveConfig: onSaveConfig,
            onExit: onExit
        )
        let host = UIHostingController(rootView: rootView)
        host.view.backgroundColor = .clear
        window.rootViewController = host
        window.makeKeyAndVisible()
        overlayWindow = window
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak window] in
            window?.makeKey()
        }
    }

    func ensureKeyWindow() {
        overlayWindow?.makeKey()
    }

    func hide() {
        MKXPZCheatSession.shared.setGodMode(false)
        overlayWindow?.isHidden = true
        overlayWindow?.rootViewController = nil
        overlayWindow = nil
    }
}

private struct MKXPZOverlayView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Binding var config: ControlConfig
    let gameId: UUID?
    let gameTitle: String?
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void
    let onSaveConfig: ((ControlConfig) -> Void)?
    let onExit: () -> Void

    @State private var showPad = true
    @State private var showToolbar = true
    @State private var showQuickKeyboard = false
    @State private var typedTextInput = ""
    @State private var showCheatsSheet = false
    @State private var showMappingSheet = false
    @State private var showLogSheet = false
    @State private var logText = ""
    @State private var isEditingLayout = false
    @State private var touchMode: Int = 0 // 0 = Normal, 1 = Right-Click, 2 = Trackpad
    @State private var trackpadPos: CGPoint = CGPoint(x: 0.5, y: 0.5)
    @State private var lastDragLoc: CGPoint? = nil
    @State private var shiftLocked = false
    @State private var ctrlLocked = false
    @State private var isMuted = false
    @State private var speedMultiplier = 1
    @State private var controlsFaded = false
    @State private var fadeWorkItem: DispatchWorkItem?
    @State private var toastMessage: String?
    @State private var sessionSeconds = 0
    @State private var hasHardwareController = !GCController.controllers().isEmpty
    @StateObject private var dummyWebController = GameWebController()
    private let sessionTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private func submitTypedText() {
        let txt = typedTextInput
        guard !txt.isEmpty else { return }
        wakeControls()
        let sent = sendTypedString(txt)
        typedTextInput = ""
        showToast(sent > 0 ? "Sent \(sent) keys" : "No supported keys")
    }

    private static let typedPunctuation: [Character: String] = [
        " ": "Space", "-": "Minus", "=": "Equal", ".": "Period",
        ",": "Comma", "/": "Slash", ";": "Semicolon", "'": "Quote",
        "[": "BracketLeft", "]": "BracketRight", "\\": "Backslash"
    ]

    @discardableResult
    private func sendTypedString(_ text: String) -> Int {
        let chars = Array(text.uppercased())
        var sentCount = 0
        for ch in chars {
            let code: String?
            if ch >= "A" && ch <= "Z" {
                code = "Key\(ch)"
            } else if ch >= "0" && ch <= "9" {
                code = "Digit\(ch)"
            } else {
                code = Self.typedPunctuation[ch]
            }
            guard let code else { continue }
            let delay = Double(sentCount) * 0.03
            sentCount += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                onKey(true, 0, String(ch), code)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.015) {
                    onKey(false, 0, String(ch), code)
                }
            }
        }
        return sentCount
    }

    private func showToast(_ text: String) {
        withAnimation(reduceMotion ? nil : .default) { toastMessage = text }
    }

    private func captureGameScreenshot() {
        guard let gameId else { return }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let sdlWin = scenes.flatMap { $0.windows }.first { NSStringFromClass(type(of: $0)).contains("SDL") }
        guard let target = sdlWin, !target.bounds.isEmpty else {
            showToast("Game window not ready")
            return
        }
        let renderer = UIGraphicsImageRenderer(bounds: target.bounds)
        let img = renderer.image { _ in
            target.drawHierarchy(in: target.bounds, afterScreenUpdates: false)
        }
        if ScreenshotStore.save(img, for: gameId) != nil {
            showToast("Saved 📸")
        } else {
            EngineLogger.shared.log("[Screenshot] Failed saving mkxp-z screenshot")
            showToast("Screenshot failed")
        }
    }

    private func wakeControls() {
        if controlsFaded { controlsFaded = false }
        fadeWorkItem?.cancel()
        guard config.autoFadeControls && !isEditingLayout else { return }
        let work = DispatchWorkItem {
            controlsFaded = true
        }
        fadeWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5, execute: work)
    }

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            ZStack {
                // Forward direct taps/drags on empty game area to mkxp-z (Normal / Right-Click / Trackpad)
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                wakeControls()
                                if isEditingLayout || touchMode == 1 { return }
                                guard value.location.x.isFinite, value.location.y.isFinite else { return }
                                if touchMode == 2 {
                                    if let prev = lastDragLoc {
                                        let dx = (value.location.x - prev.x) / max(1, geo.size.width)
                                        let dy = (value.location.y - prev.y) / max(1, geo.size.height)
                                        trackpadPos.x = max(0, min(1, trackpadPos.x + dx))
                                        trackpadPos.y = max(0, min(1, trackpadPos.y + dy))
                                        NativeEngineBridge.sendTouch(engine: .rpgMakerXP, phase: 0, x: Float(trackpadPos.x), y: Float(trackpadPos.y))
                                    }
                                    lastDragLoc = value.location
                                    return
                                }
                                let nx = Float(max(0, min(1, value.location.x / max(1, geo.size.width))))
                                let ny = Float(max(0, min(1, value.location.y / max(1, geo.size.height))))
                                NativeEngineBridge.sendTouch(engine: .rpgMakerXP, phase: 0, x: nx, y: ny)
                            }
                            .onEnded { value in
                                wakeControls()
                                if isEditingLayout { return }
                                if touchMode == 1 {
                                    onKey(true, 27, "Escape", "Escape")
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                                        onKey(false, 27, "Escape", "Escape")
                                    }
                                    return
                                }
                                if touchMode == 2 {
                                    lastDragLoc = nil
                                    let dist = hypot(value.translation.width, value.translation.height)
                                    if dist < 8 {
                                        let fx = Float(trackpadPos.x)
                                        let fy = Float(trackpadPos.y)
                                        NativeEngineBridge.sendTouch(engine: .rpgMakerXP, phase: 0, x: fx, y: fy)
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                                            NativeEngineBridge.sendTouch(engine: .rpgMakerXP, phase: 2, x: fx, y: fy)
                                        }
                                    }
                                    return
                                }
                                let nx = Float(max(0, min(1, value.location.x / max(1, geo.size.width))))
                                let ny = Float(max(0, min(1, value.location.y / max(1, geo.size.height))))
                                guard nx.isFinite, ny.isFinite else { return }
                                NativeEngineBridge.sendTouch(engine: .rpgMakerXP, phase: 2, x: nx, y: ny)
                            }
                    )

                if touchMode == 2 {
                    Circle()
                        .fill(Color.cyan.opacity(0.85))
                        .frame(width: 12, height: 12)
                        .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                        .shadow(color: .black.opacity(0.45), radius: 4)
                        .position(x: trackpadPos.x * geo.size.width, y: trackpadPos.y * geo.size.height)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }

                if showPad && !showCheatsSheet && !showMappingSheet && !showLogSheet && !(hasHardwareController && config.hideOnController && !isEditingLayout) {
                    VirtualGamepadView(
                        config: $config,
                        isLandscape: isLandscape,
                        isEditingLayout: isEditingLayout,
                        onKey: { down, keyCode, key, code in
                            wakeControls()
                            onKey(down, keyCode, key, code)
                        }
                    )
                    .opacity(controlsFaded && config.autoFadeControls && !isEditingLayout ? 0.14 : 1.0)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: controlsFaded)
                }

                // Quick Keyboard Bar + System Text Entry (for naming, passwords, F-keys, shooting, etc.)
                if showQuickKeyboard && !showCheatsSheet && !showMappingSheet && !showLogSheet && !isEditingLayout {
                    VStack(spacing: 8) {
                        Spacer()
                        HStack(spacing: 8) {
                            TextField("Type text for name/password...", text: $typedTextInput)
                                .accessibilityLabel("Text input for game")
                                .accessibilityHint("Sends typed characters as keyboard presses to the game")
                                .font(.caption)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                                .submitLabel(.send)
                                .onSubmit {
                                    submitTypedText()
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .background(Color.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.16), lineWidth: 0.7))
                                .foregroundStyle(.white)
                            Button("Send") {
                                submitTypedText()
                            }
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .accessibilityLabel("Send typed text to game")
                            .accessibilityHint("Sends typed characters to the game window")
                            .disabled(typedTextInput.isEmpty)
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(typedTextInput.isEmpty ? Color.cyan.opacity(0.4) : Color.cyan, in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.black)
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: typedTextInput.isEmpty)

                            modifierLockButton(
                                title: "SHIFT",
                                isLocked: $shiftLocked,
                                keyCode: 16,
                                key: "Shift",
                                code: "ShiftLeft",
                                accessibilityName: "Shift"
                            )

                            modifierLockButton(
                                title: "CTRL",
                                isLocked: $ctrlLocked,
                                keyCode: 17,
                                key: "Control",
                                code: "ControlLeft",
                                accessibilityName: "Control"
                            )

                            quickKeyPill(
                                "QS",
                                keyCode: 116,
                                key: "F5",
                                code: "F5",
                                color: .green,
                                label: "Quick Save F5",
                                hint: "Sends F5 key to trigger quick save",
                                toast: "Quick Save (F5)"
                            )

                            quickKeyPill(
                                "QL",
                                keyCode: 120,
                                key: "F9",
                                code: "F9",
                                color: .orange,
                                label: "Quick Load F9",
                                hint: "Sends F9 key to trigger quick load",
                                toast: "Quick Load (F9)"
                            )
                        }
                        .padding(.horizontal, 16)

                        QuickKeyboardBar(
                            haptics: config.hapticsEnabled,
                            onKey: { down, keyCode, key, code in
                                wakeControls()
                                onKey(down, keyCode, key, code)
                            },
                            onClose: { showQuickKeyboard = false }
                        )
                        .padding(.horizontal, 16)
                        .padding(.bottom, max(geo.safeAreaInsets.bottom, 12) + 8)
                    }
                }

                // Top collapsible floating pill toolbar (or Done Editing pill)
                if !showCheatsSheet && !showMappingSheet && !showLogSheet {
                    VStack(spacing: 4) {
                        if isEditingLayout {
                            HStack(spacing: 8) {
                                Button {
                                    config.resetOffsets()
                                } label: {
                                    Text("Reset")
                                        .font(.caption.weight(.bold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(Color.red.opacity(0.75), in: Capsule())
                                        .contentShape(Capsule())
                                        .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.95))
                                .accessibilityLabel("Reset control layout positions")
                                .accessibilityHint("Resets virtual button positions to defaults")
                                Button {
                                    isEditingLayout = false
                                    onSaveConfig?(config)
                                    wakeControls()
                                } label: {
                                    Label("Done Editing Layout", systemImage: "checkmark.circle.fill")
                                        .font(.caption.weight(.bold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(Color.cyan, in: Capsule())
                                        .contentShape(Capsule())
                                        .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.95))
                                .accessibilityHint("Saves your updated control layout positions")
                            }
                        } else {
                            Button {
                                withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.85)) {
                                    showToolbar.toggle()
                                    wakeControls()
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: showToolbar ? "chevron.up" : "chevron.down")
                                        .font(.system(size: 10, weight: .bold))
                                        .accessibilityHidden(true)
                                    if !showToolbar {
                                        Text(String(format: "%02d:%02d", sessionSeconds / 60, sessionSeconds % 60))
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                    }
                                }
                                .foregroundStyle(.white.opacity(0.85))
                                .padding(.horizontal, showToolbar ? 0 : 8)
                                .frame(minWidth: 30)
                                .frame(height: 18)
                                .background(Color.black.opacity(0.6), in: Capsule())
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.6))
                                .contentShape(Capsule())
                            }
                            .buttonStyle(TactilePressStyle(scale: 0.92))
                            .accessibilityLabel(showToolbar ? "Collapse toolbar" : "Expand toolbar")
                            .accessibilityValue(showToolbar ? "Expanded" : "Collapsed")
                            .accessibilityHint("Shows or hides the floating game toolbar")

                            if showToolbar {
                                HStack(spacing: 8) {
                                    toolbarIcon("xmark", label: "Exit Game", action: onExit)
                                        .accessibilityHint("Closes the game and returns to library")
                                    toolbarIcon("rotate.right", label: "Rotate Screen") {
                                        wakeControls()
                                        let next: OrientationMode = config.orientationMode == .landscape ? .portrait : .landscape
                                        config.orientationMode = next
                                        onSaveConfig?(config)
                                        AppDelegate.applyOrientation(next)
                                    }
                                    .accessibilityHint("Switches between portrait and landscape")
                                    toolbarIcon("keyboard", label: "Toggle Quick Keyboard", active: showQuickKeyboard) {
                                        wakeControls()
                                        showQuickKeyboard.toggle()
                                    }
                                    .accessibilityHint("Shows or hides the on-screen quick keyboard")
                                    toolbarIcon("wand.and.stars", label: "Open Cheats") {
                                        MKXPZOverlayWindowManager.shared.ensureKeyWindow()
                                        showCheatsSheet = true
                                    }
                                    .accessibilityHint("Opens Cheat Studio")
                                    toolbarIcon("slider.horizontal.3", label: "Open Key Mapping") {
                                        MKXPZOverlayWindowManager.shared.ensureKeyWindow()
                                        showMappingSheet = true
                                    }
                                    .accessibilityHint("Opens button key mapping editor")
                                    toolbarIcon("arrow.up.and.down.and.arrow.left.and.right", label: "Edit Control Layout") {
                                        showPad = true
                                        isEditingLayout = true
                                        controlsFaded = false
                                    }
                                    .accessibilityHint("Drag virtual buttons to reposition them")
                                    Button {
                                        wakeControls()
                                        speedMultiplier = speedMultiplier >= 3 ? 1 : speedMultiplier + 1
                                        let fps = 60 * speedMultiplier
                                        NativeEngineBridge.evalMKXPZRuby("Graphics.frame_rate = \(fps) if defined?(Graphics) && Graphics.respond_to?(:frame_rate=)") { _, _ in }
                                        showToast("Speed: \(speedMultiplier)x")
                                    } label: {
                                        Text("\(speedMultiplier)x")
                                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                            .foregroundStyle(speedMultiplier > 1 ? Color.yellow : Color.white)
                                            .frame(width: 26, height: 26)
                                            .contentShape(Rectangle())
                                    }
                                    .accessibilityLabel("Game Speed \(speedMultiplier)x")
                                    .accessibilityHint("Cycles speed between 1x, 2x, and 3x")
                                    .accessibilityValue("\(speedMultiplier)x")
                                    toolbarIcon(touchMode == 0 ? "computermouse" : "computermouse.fill", label: "Touch Mode", active: touchMode != 0) {
                                        wakeControls()
                                        touchMode = (touchMode + 1) % 3
                                        let label = touchMode == 0 ? "Normal Touch" : (touchMode == 1 ? "Right-Click Touch ON" : "Trackpad Mouse ON")
                                        showToast(label)
                                    }
                                    .accessibilityValue(touchMode == 0 ? "Normal" : (touchMode == 1 ? "Right-Click" : "Trackpad"))
                                    .accessibilityHint("Cycles between Normal, Right-Click, and Trackpad mouse modes")
                                    toolbarIcon(isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill", label: isMuted ? "Unmute Audio" : "Mute Audio", active: isMuted) {
                                        wakeControls()
                                        isMuted.toggle()
                                        AppDelegate.configureAudioSession(mixWithOthers: isMuted)
                                        let vol = isMuted ? 0 : 100
                                        NativeEngineBridge.evalMKXPZRuby("[:bgm_volume=, :bgs_volume=, :me_volume=, :se_volume=].each { |m| Audio.send(m, \(vol)) if Audio.respond_to?(m) }") { _, _ in }
                                        showToast(isMuted ? "Audio Muted" : "Audio Unmuted")
                                    }
                                    .accessibilityHint("Mutes or unmutes game audio")
                                    if gameId != nil {
                                        toolbarIcon("camera.fill", label: "Screenshot") {
                                            captureGameScreenshot()
                                        }
                                        .accessibilityHint("Saves a screenshot to Gallery and Photos")
                                    }
                                    toolbarIcon("doc.text", label: "Engine Log") {
                                        logText = EngineLogger.shared.readLog()
                                        MKXPZOverlayWindowManager.shared.ensureKeyWindow()
                                        showLogSheet = true
                                    }
                                    .accessibilityHint("Opens mkxp-z diagnostic log")
                                    toolbarIcon(showPad ? "gamecontroller.fill" : "gamecontroller", label: showPad ? "Hide Virtual Pad" : "Show Virtual Pad", active: showPad) {
                                        showPad.toggle()
                                    }
                                    .accessibilityHint("Shows or hides on-screen virtual gamepad controls")
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(.ultraThinMaterial, in: Capsule())
                                .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.8))
                                .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                            }
                        }

                        Spacer()
                    }
                    .padding(.top, max(geo.safeAreaInsets.top, 8) + 2)
                }

                // In-window modal for Cheat Tool
                if showCheatsSheet {
                    ZStack {
                        Color.black.opacity(0.65)
                            .ignoresSafeArea()
                            .onTapGesture { showCheatsSheet = false }
                            .accessibilityLabel("Close cheats overlay")
                            .accessibilityHint("Dismisses Cheat Studio")
                            .accessibilityAddTraits(.isButton)

                        CheatToolView(
                            webController: dummyWebController,
                            gameId: gameId,
                            gameTitle: gameTitle,
                            isMKXPZ: true,
                            onClose: { showCheatsSheet = false }
                        )
                        .frame(maxWidth: min(geo.size.width - 28, 560), maxHeight: geo.size.height - 32)
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                        .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.14), lineWidth: 1))
                        .shadow(color: .black.opacity(0.55), radius: 24)
                        .accessibilityAddTraits(.isModal)
                    }
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
                }

                // In-window modal for Gamepad Mapping (persists per-game custom mappings on close)
                if showMappingSheet {
                    ZStack {
                        Color.black.opacity(0.65)
                            .ignoresSafeArea()
                            .onTapGesture {
                                onSaveConfig?(config)
                                showMappingSheet = false
                            }
                            .accessibilityLabel("Save and close mapping overlay")
                            .accessibilityHint("Saves button mappings and closes editor")
                            .accessibilityAddTraits(.isButton)

                        GamepadMappingView(
                            mappings: $config.buttonMappings,
                            selectedStyle: $config.style,
                            directionalStyle: $config.directionalStyle,
                            opacity: $config.opacity,
                            scale: $config.scale,
                            onClose: {
                                onSaveConfig?(config)
                                showMappingSheet = false
                            }
                        )
                        .frame(maxWidth: min(geo.size.width - 28, 560), maxHeight: geo.size.height - 32)
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                        .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.14), lineWidth: 1))
                        .shadow(color: .black.opacity(0.55), radius: 24)
                        .accessibilityAddTraits(.isModal)
                    }
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
                }

                if showLogSheet {
                    ZStack {
                        Color.black.opacity(0.65)
                            .ignoresSafeArea()
                            .onTapGesture { showLogSheet = false }
                            .accessibilityLabel("Close engine log overlay")
                            .accessibilityHint("Dismisses the engine debug log")
                            .accessibilityAddTraits(.isButton)

                        NavigationStack {
                            ScrollViewReader { proxy in
                                ScrollView {
                                    Text(logText)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.9))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(14)
                                        .textSelection(.enabled)
                                    Color.clear.frame(height: 1).id("logBottom")
                                }
                                .onAppear {
                                    proxy.scrollTo("logBottom", anchor: .bottom)
                                }
                            }
                            .background(Color(red: 0.055, green: 0.055, blue: 0.075))
                            .navigationTitle("Engine Debug Log")
                            .navigationBarTitleDisplayMode(.inline)
                            .toolbar {
                                ToolbarItem(placement: .topBarLeading) {
                                    HStack(spacing: 12) {
                                        ShareLink(item: EngineLogger.shared.logURL) {
                                            Image(systemName: "square.and.arrow.up")
                                                .contentShape(Rectangle())
                                        }
                                        .accessibilityLabel("Share engine log")
                                        .accessibilityHint("Exports the engine debug log file")
                                        Button {
                                            UIPasteboard.general.string = logText
                                            showToast("Log Copied")
                                        } label: {
                                            Image(systemName: "doc.on.doc")
                                                .contentShape(Rectangle())
                                        }
                                        .accessibilityLabel("Copy engine log")
                                        .accessibilityHint("Copies the engine debug log to clipboard")
                                        Button {
                                            logText = EngineLogger.shared.readLog()
                                        } label: {
                                            Image(systemName: "arrow.clockwise")
                                                .contentShape(Rectangle())
                                        }
                                        .accessibilityLabel("Refresh engine log")
                                        .accessibilityHint("Reloads the latest engine log entries")
                                        Button {
                                            EngineLogger.shared.clear()
                                            logText = "(Log cleared)"
                                        } label: {
                                            Image(systemName: "trash")
                                                .foregroundStyle(.red)
                                                .contentShape(Rectangle())
                                        }
                                        .accessibilityLabel("Clear engine log")
                                        .accessibilityHint("Clears all saved engine log entries")
                                    }
                                }
                                ToolbarItem(placement: .topBarTrailing) {
                                    Button {
                                        showLogSheet = false
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(.white.opacity(0.7))
                                            .contentShape(Circle())
                                    }
                                    .accessibilityLabel("Close Engine Debug Log")
                                    .accessibilityHint("Closes the engine debug log viewer")
                                }
                            }
                        }
                        .preferredColorScheme(.dark)
                        .frame(maxWidth: min(geo.size.width - 28, 560), maxHeight: geo.size.height - 32)
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                        .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.14), lineWidth: 1))
                        .shadow(color: .black.opacity(0.55), radius: 24)
                        .accessibilityAddTraits(.isModal)
                    }
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
                }

                if let toastMessage {
                    VStack {
                        Spacer()
                        Text(toastMessage)
                            .font(.caption.weight(.bold))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.white)
                            .accessibilityAddTraits(.updatesFrequently)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(.black.opacity(0.78), in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.7))
                            .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
                            .padding(.bottom, max(geo.safeAreaInsets.bottom, 16) + 12)
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                    .task(id: toastMessage) {
                        guard let current = toastMessage else { return }
                        try? await Task.sleep(nanoseconds: 1_800_000_000)
                        if toastMessage == current {
                            withAnimation(reduceMotion ? nil : .default) { toastMessage = nil }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .task {
                let prefSpeed = max(1, min(3, Int(config.preferredSpeed.rounded())))
                let shouldMute = config.startMuted
                if prefSpeed > 1 || shouldMute {
                    try? await Task.sleep(nanoseconds: 1_200_000_000)
                    guard !Task.isCancelled else { return }
                    if prefSpeed > 1 {
                        let fps = 60 * prefSpeed
                        NativeEngineBridge.evalMKXPZRuby("Graphics.frame_rate = \(fps) if defined?(Graphics) && Graphics.respond_to?(:frame_rate=)") { _, _ in }
                    }
                    if shouldMute {
                        NativeEngineBridge.evalMKXPZRuby("[:bgm_volume=, :bgs_volume=, :me_volume=, :se_volume=].each { |m| Audio.send(m, 0) if Audio.respond_to?(m) }") { _, _ in }
                    }
                }
            }
            .onAppear {
                hasHardwareController = !GCController.controllers().isEmpty
                isMuted = config.startMuted
                speedMultiplier = max(1, min(3, Int(config.preferredSpeed.rounded())))
                wakeControls()
            }
            .onDisappear {
                fadeWorkItem?.cancel()
                if shiftLocked {
                    shiftLocked = false
                    onKey(false, 16, "Shift", "ShiftLeft")
                }
                if ctrlLocked {
                    ctrlLocked = false
                    onKey(false, 17, "Control", "ControlLeft")
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidConnect)) { _ in
                hasHardwareController = true
                showToast("Controller Connected 🎮")
            }
            .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidDisconnect)) { _ in
                hasHardwareController = !GCController.controllers().isEmpty
                if !hasHardwareController {
                    showToast("Controller Disconnected")
                }
            }
            .onReceive(sessionTimer) { _ in
                sessionSeconds += 1
            }
        }
        .ignoresSafeArea()
    }

    private func toolbarIcon(_ systemName: String, label: String? = nil, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(active ? Color.cyan : Color.white)
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressStyle(scale: 0.9))
        .accessibilityLabel(label ?? systemName)
        .accessibilityAddTraits(active ? [.isButton, .isSelected] : .isButton)
    }

    private func quickKeyPill(
        _ title: String,
        keyCode: Int,
        key: String,
        code: String,
        color: Color,
        label: String,
        hint: String,
        toast: String
    ) -> some View {
        Button(title) {
            sendQuickKey(keyCode: keyCode, key: key, code: code, toast: toast)
        }
        .font(.caption.weight(.bold))
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .lineLimit(1)
        .background(color.opacity(0.85), in: RoundedRectangle(cornerRadius: 10))
        .contentShape(RoundedRectangle(cornerRadius: 10))
        .foregroundStyle(.white)
        .buttonStyle(TactilePressStyle(scale: 0.94))
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }

    private func sendQuickKey(keyCode: Int, key: String, code: String, toast: String) {
        wakeControls()
        onKey(true, keyCode, key, code)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            onKey(false, keyCode, key, code)
        }
        showToast(toast)
    }

    private func modifierLockButton(
        title: String,
        isLocked: Binding<Bool>,
        keyCode: Int,
        key: String,
        code: String,
        accessibilityName: String
    ) -> some View {
        Button(isLocked.wrappedValue ? "\(title)🔒" : title) {
            wakeControls()
            isLocked.wrappedValue.toggle()
            let locked = isLocked.wrappedValue
            onKey(locked, keyCode, key, code)
            showToast(locked ? "\(accessibilityName) Hold Locked" : "\(accessibilityName) Released")
        }
        .font(.caption.weight(.bold))
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .lineLimit(1)
        .background(isLocked.wrappedValue ? Color.purple : Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))
        .contentShape(RoundedRectangle(cornerRadius: 10))
        .foregroundStyle(.white)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isLocked.wrappedValue)
        .buttonStyle(TactilePressStyle(scale: 0.94))
        .accessibilityLabel(isLocked.wrappedValue ? "Unlock \(accessibilityName) key" : "Lock \(accessibilityName) key")
        .accessibilityAddTraits(isLocked.wrappedValue ? .isSelected : [])
        .accessibilityHint("Toggles holding the \(accessibilityName) key down")
    }
}
