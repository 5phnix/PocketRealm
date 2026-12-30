import SwiftUI
import UIKit

@MainActor
final class MKXPZOverlayWindowManager {
    static let shared = MKXPZOverlayWindowManager()
    private var overlayWindow: UIWindow?

    private init() {}

    func show(
        config: Binding<ControlConfig>,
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

        let rootView = MKXPZOverlayView(config: config, onKey: onKey, onExit: onExit)
        let host = UIHostingController(rootView: rootView)
        host.view.backgroundColor = .clear
        window.rootViewController = host
        window.isHidden = false
        overlayWindow = window
    }

    func hide() {
        overlayWindow?.isHidden = true
        overlayWindow?.rootViewController = nil
        overlayWindow = nil
    }
}

private struct MKXPZOverlayView: View {
    @Binding var config: ControlConfig
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void
    let onExit: () -> Void

    @State private var showPad = true

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            ZStack(alignment: .topLeading) {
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

                if showPad {
                    VirtualGamepadView(
                        config: $config,
                        isLandscape: isLandscape,
                        isEditingLayout: false,
                        onKey: onKey
                    )
                }

                // Top-left Exit + Gamepad Toggle pill
                HStack(spacing: 8) {
                    Button(action: onExit) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(.black.opacity(0.62), in: Circle())
                            .overlay(Circle().strokeBorder(.white.opacity(0.22), lineWidth: 0.8))
                    }

                    Button {
                        showPad.toggle()
                    } label: {
                        Image(systemName: showPad ? "gamecontroller.fill" : "gamecontroller")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(showPad ? .white : .white.opacity(0.65))
                            .frame(width: 34, height: 34)
                            .background(.black.opacity(0.62), in: Circle())
                            .overlay(Circle().strokeBorder(.white.opacity(0.22), lineWidth: 0.8))
                    }
                }
                .padding(.top, max(geo.safeAreaInsets.top, 12) + 4)
                .padding(.leading, max(geo.safeAreaInsets.leading, 12) + 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea()
    }
}
