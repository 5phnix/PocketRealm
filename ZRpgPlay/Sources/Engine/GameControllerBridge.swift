import Foundation
import GameController
import SwiftUI

final class GameControllerBridge: ObservableObject {
    @Published var isControllerConnected: Bool = false
    @Published var controllerName: String = ""

    var onKey: ((_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void)?
    var onAnalog: ((_ index: Int32, _ x: Int32, _ y: Int32) -> Void)?
    var onPlayer2Button: ((_ down: Bool, _ code: String) -> Void)?
    var onPlayer2Analog: ((_ index: Int32, _ x: Int32, _ y: Int32) -> Void)?
    var mappingsProvider: (() -> [GamepadMapping])?
    var swapABXYProvider: (() -> Bool)?
    var physicalRemapProvider: (() -> [String: GamepadSlot])?

    private var activeDirections: Set<String> = []
    private var connectObserver: NSObjectProtocol?
    private var disconnectObserver: NSObjectProtocol?

    deinit {
        stop()
    }

    func start() {
        if let connectObserver { NotificationCenter.default.removeObserver(connectObserver) }
        if let disconnectObserver { NotificationCenter.default.removeObserver(disconnectObserver) }
        updateConnectedState()

        connectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.updateConnectedState()
        }

        disconnectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidDisconnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.updateConnectedState()
        }
    }

    func stop() {
        if let connectObserver { NotificationCenter.default.removeObserver(connectObserver) }
        if let disconnectObserver { NotificationCenter.default.removeObserver(disconnectObserver) }
        connectObserver = nil
        disconnectObserver = nil
        for dir in activeDirections { sendDirection(dir, down: false) }
        activeDirections.removeAll()
        onAnalog?(0, 0, 0)
        onAnalog?(1, 0, 0)
        onPlayer2Analog?(0, 0, 0)
        onPlayer2Analog?(1, 0, 0)
    }

    private func updateConnectedState() {
        let controllers = GCController.controllers()
        guard let controller = controllers.first else {
            for dir in activeDirections { sendDirection(dir, down: false) }
            activeDirections.removeAll()
            onAnalog?(0, 0, 0)
            onAnalog?(1, 0, 0)
            onPlayer2Analog?(0, 0, 0)
            onPlayer2Analog?(1, 0, 0)
            if isControllerConnected { EngineLogger.shared.log("[Controller] Disconnected") }
            isControllerConnected = false
            controllerName = ""
            return
        }

        isControllerConnected = true
        EngineLogger.shared.log("[Controller] Connected \(controller.vendorName ?? "Controller") (total: \(controllers.count))")
        controllerName = controllers.count > 1
            ? "\(controller.vendorName ?? "Controller") + P2"
            : (controller.vendorName ?? "Controller")
        bindHandlers(to: controller)
        if controllers.count > 1 {
            bindPlayer2Handlers(to: controllers[1])
        } else {
            onPlayer2Analog?(0, 0, 0)
            onPlayer2Analog?(1, 0, 0)
        }
    }

    private func bindPlayer2Handlers(to controller: GCController) {
        guard let pad = controller.extendedGamepad else { return }
        pad.buttonA.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "KeyZ") }
        pad.buttonB.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "KeyX") }
        pad.buttonX.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "KeyA") }
        pad.buttonY.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "KeyS") }
        pad.buttonMenu.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "Enter") }
        pad.buttonOptions?.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "ShiftLeft") }
        pad.leftShoulder.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "KeyQ") }
        pad.rightShoulder.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "KeyW") }
        pad.leftTrigger.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "KeyE") }
        pad.rightTrigger.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "KeyR") }
        pad.dpad.up.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "ArrowUp") }
        pad.dpad.down.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "ArrowDown") }
        pad.dpad.left.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "ArrowLeft") }
        pad.dpad.right.pressedChangedHandler = { [weak self] _, _, p in self?.onPlayer2Button?(p, "ArrowRight") }
        pad.leftThumbstick.valueChangedHandler = { [weak self] _, x, y in
            let cx = max(-1.0, min(1.0, x)); let cy = max(-1.0, min(1.0, y))
            self?.onPlayer2Analog?(0, Int32(cx * 32767.0), Int32(-cy * 32767.0))
        }
        pad.rightThumbstick.valueChangedHandler = { [weak self] _, x, y in
            let cx = max(-1.0, min(1.0, x)); let cy = max(-1.0, min(1.0, y))
            self?.onPlayer2Analog?(1, Int32(cx * 32767.0), Int32(-cy * 32767.0))
        }
    }

    private func fire(slot: GamepadSlot, pressed: Bool, fallback: KeyBinding) {
        let binding = mappingsProvider?().first(where: { $0.slot == slot })?.binding ?? fallback
        onKey?(pressed, binding.keyCode, binding.key, binding.code)
    }

    private func firePhysical(_ physicalName: String, defaultSlot: GamepadSlot, pressed: Bool, fallback: KeyBinding) {
        let remap = physicalRemapProvider?() ?? [:]
        var targetSlot = remap[physicalName] ?? defaultSlot
        if (swapABXYProvider?() ?? false) && remap[physicalName] == nil {
            switch defaultSlot {
            case .a: targetSlot = .b
            case .b: targetSlot = .a
            case .x: targetSlot = .y
            case .y: targetSlot = .x
            default: break
            }
        }
        fire(slot: targetSlot, pressed: pressed, fallback: fallback)
    }

    private func bindHandlers(to controller: GCController) {
        guard let pad = controller.extendedGamepad else { return }

        pad.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.firePhysical("A", defaultSlot: .a, pressed: pressed, fallback: .enter)
        }
        pad.buttonB.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.firePhysical("B", defaultSlot: .b, pressed: pressed, fallback: .escape)
        }
        pad.buttonX.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.firePhysical("X", defaultSlot: .x, pressed: pressed, fallback: .x)
        }
        pad.buttonY.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.firePhysical("Y", defaultSlot: .y, pressed: pressed, fallback: .shiftLeft)
        }
        pad.buttonMenu.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.firePhysical("Start", defaultSlot: .start, pressed: pressed, fallback: .enter)
        }
        pad.buttonOptions?.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.firePhysical("Select", defaultSlot: .select, pressed: pressed, fallback: .shiftLeft)
        }
        pad.leftShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.firePhysical("L1", defaultSlot: .l1, pressed: pressed, fallback: .q)
        }
        pad.rightShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.firePhysical("R1", defaultSlot: .r1, pressed: pressed, fallback: .w)
        }
        pad.leftTrigger.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.firePhysical("L2", defaultSlot: .l2, pressed: pressed, fallback: .e)
        }
        pad.rightTrigger.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.firePhysical("R2", defaultSlot: .r2, pressed: pressed, fallback: .r)
        }

        pad.dpad.valueChangedHandler = { [weak self] _, xValue, yValue in
            self?.applyAxes(x: xValue, y: yValue)
        }
        pad.leftThumbstick.valueChangedHandler = { [weak self] _, xValue, yValue in
            let cx = max(-1.0, min(1.0, xValue)); let cy = max(-1.0, min(1.0, yValue))
            self?.applyAxes(x: cx, y: cy)
            self?.onAnalog?(0, Int32(cx * 32767.0), Int32(-cy * 32767.0))
        }
        pad.rightThumbstick.valueChangedHandler = { [weak self] _, xValue, yValue in
            let cx = max(-1.0, min(1.0, xValue)); let cy = max(-1.0, min(1.0, yValue))
            self?.onAnalog?(1, Int32(cx * 32767.0), Int32(-cy * 32767.0))
        }
    }

    private func applyAxes(x: Float, y: Float) {
        let threshold: Float = 0.45
        var next = Set<String>()
        if x < -threshold { next.insert("left") }
        if x > threshold { next.insert("right") }
        if y > threshold { next.insert("up") }
        if y < -threshold { next.insert("down") }

        if next == activeDirections { return }
        for dir in activeDirections.subtracting(next) { sendDirection(dir, down: false) }
        for dir in next.subtracting(activeDirections) { sendDirection(dir, down: true) }
        activeDirections = next
    }

    private func sendDirection(_ dir: String, down: Bool) {
        switch dir {
        case "up": onKey?(down, 38, "ArrowUp", "ArrowUp")
        case "down": onKey?(down, 40, "ArrowDown", "ArrowDown")
        case "left": onKey?(down, 37, "ArrowLeft", "ArrowLeft")
        case "right": onKey?(down, 39, "ArrowRight", "ArrowRight")
        default: break
        }
    }

    deinit {
        stop()
    }
}
