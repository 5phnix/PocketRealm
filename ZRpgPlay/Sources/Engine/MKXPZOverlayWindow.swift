import SwiftUI
import UIKit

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
        onExit: @escaping () -> Void
    ) {
        hide()

        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let activeScene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else {
            return
        }

        let window = UIWindow(windowScene: activeScene)
        window.frame = activeScene.coordinateSpace.bounds
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.normal.rawValue + 20)
        window.backgroundColor = .clear

        let rootView = MKXPZOverlayView(
            config: config,
            gameId: gameId,
            gameTitle: gameTitle,
            onKey: onKey,
            onExit: onExit
        )
        let host = UIHostingController(rootView: rootView)
        host.view.backgroundColor = .clear
        window.rootViewController = host
        window.makeKeyAndVisible()
        overlayWindow = window
    }

    func ensureKeyWindow() {
        overlayWindow?.makeKey()
    }

    func hide() {
        overlayWindow?.isHidden = true
        overlayWindow?.rootViewController = nil
        overlayWindow = nil
    }
}

private struct MKXPZOverlayView: View {
    @Binding var config: ControlConfig
    let gameId: UUID?
    let gameTitle: String?
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void
    let onExit: () -> Void

    @State private var showPad = true
    @State private var showToolbar = true
    @State private var showQuickKeyboard = false
    @State private var showCheatsSheet = false
    @State private var showMappingSheet = false
    @StateObject private var dummyWebController = GameWebController()

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            ZStack {
                // Forward direct taps/drags on empty game area to mkxp-z
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let nx = Float(max(0, min(1, value.location.x / max(1, geo.size.width))))
                                let ny = Float(max(0, min(1, value.location.y / max(1, geo.size.height))))
                                NativeEngineBridge.sendTouch(engine: .rpgMakerXP, phase: 0, x: nx, y: ny)
                            }
                            .onEnded { value in
                                let nx = Float(max(0, min(1, value.location.x / max(1, geo.size.width))))
                                let ny = Float(max(0, min(1, value.location.y / max(1, geo.size.height))))
                                NativeEngineBridge.sendTouch(engine: .rpgMakerXP, phase: 2, x: nx, y: ny)
                            }
                    )

                if showPad && !showCheatsSheet && !showMappingSheet {
                    VirtualGamepadView(
                        config: $config,
                        isLandscape: isLandscape,
                        isEditingLayout: false,
                        onKey: onKey
                    )
                }

                // Quick Keyboard Bar (for shooting, reloading, interacting, F-keys, etc.)
                if showQuickKeyboard && !showCheatsSheet && !showMappingSheet {
                    VStack {
                        Spacer()
                        QuickKeyboardBar(
                            haptics: config.hapticsEnabled,
                            onKey: onKey,
                            onClose: { showQuickKeyboard = false }
                        )
                        .padding(.horizontal, 16)
                        .padding(.bottom, max(geo.safeAreaInsets.bottom, 12) + 8)
                    }
                }

                // Top collapsible floating pill toolbar (Exit, Rotate, Keyboard, Cheats, Mapping, Pad)
                if !showCheatsSheet && !showMappingSheet {
                    VStack(spacing: 4) {
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                showToolbar.toggle()
                            }
                        } label: {
                            Image(systemName: showToolbar ? "chevron.up" : "chevron.down")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white.opacity(0.85))
                                .frame(width: 30, height: 18)
                                .background(Color.black.opacity(0.6), in: Capsule())
                        }

                        if showToolbar {
                            HStack(spacing: 10) {
                                toolbarIcon("xmark", action: onExit)
                                toolbarIcon("rotate.right") {
                                    let next: OrientationMode = config.orientationMode == .landscape ? .portrait : .landscape
                                    config.orientationMode = next
                                    AppDelegate.applyOrientation(next)
                                }
                                toolbarIcon("keyboard", active: showQuickKeyboard) {
                                    showQuickKeyboard.toggle()
                                }
                                toolbarIcon("wand.and.stars") {
                                    MKXPZOverlayWindowManager.shared.ensureKeyWindow()
                                    showCheatsSheet = true
                                }
                                toolbarIcon("slider.horizontal.3") {
                                    MKXPZOverlayWindowManager.shared.ensureKeyWindow()
                                    showMappingSheet = true
                                }
                                toolbarIcon(showPad ? "gamecontroller.fill" : "gamecontroller", active: showPad) {
                                    showPad.toggle()
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().strokeBorder(.white.opacity(0.18), lineWidth: 0.8))
                        }

                        Spacer()
                    }
                    .padding(.top, max(geo.safeAreaInsets.top, 8) + 2)
                }

                // In-window modal for Cheat Tool (avoids UIKit .sheet freeze across multiple UIWindows)
                if showCheatsSheet {
                    ZStack {
                        Color.black.opacity(0.65)
                            .ignoresSafeArea()
                            .onTapGesture { showCheatsSheet = false }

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
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }

                // In-window modal for Gamepad Mapping
                if showMappingSheet {
                    ZStack {
                        Color.black.opacity(0.65)
                            .ignoresSafeArea()
                            .onTapGesture { showMappingSheet = false }

                        GamepadMappingView(
                            mappings: $config.buttonMappings,
                            onClose: { showMappingSheet = false }
                        )
                        .frame(maxWidth: min(geo.size.width - 28, 560), maxHeight: geo.size.height - 32)
                        .clipShape(RoundedRectangle(cornerRadius: 22))
                        .overlay(RoundedRectangle(cornerRadius: 22).stroke(.white.opacity(0.14), lineWidth: 1))
                        .shadow(color: .black.opacity(0.55), radius: 24)
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea()
    }

    private func toolbarIcon(_ systemName: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(active ? Color.cyan : Color.white)
                .frame(width: 28, height: 28)
        }
    }
}
