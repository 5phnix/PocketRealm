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

    private var activeDirections: Set<String> = []
    private var connectObserver: NSObjectProtocol?
    private var disconnectObserver: NSObjectProtocol?

    func start() {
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
    }

    private func updateConnectedState() {
        let controllers = GCController.controllers()
        guard let controller = controllers.first else {
            isControllerConnected = false
            controllerName = ""
            return
        }

        isControllerConnected = true
        controllerName = controllers.count > 1
            ? "\(controller.vendorName ?? "Controller") + P2"
            : (controller.vendorName ?? "Controller")
        bindHandlers(to: controller)
        if controllers.count > 1 {
            bindPlayer2Handlers(to: controllers[1])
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
        pad.leftThumbstick.valueChangedHandler = { [weak self] _, x, y in
            self?.onPlayer2Analog?(0, Int32(x * 32767.0), Int32(-y * 32767.0))
        }
        pad.rightThumbstick.valueChangedHandler = { [weak self] _, x, y in
            self?.onPlayer2Analog?(1, Int32(x * 32767.0), Int32(-y * 32767.0))
        }
    }

    private func fire(slot: GamepadSlot, pressed: Bool, fallback: KeyBinding) {
        let binding = mappingsProvider?().first(where: { $0.slot == slot })?.binding ?? fallback
        onKey?(pressed, binding.keyCode, binding.key, binding.code)
    }

    private func bindHandlers(to controller: GCController) {
        guard let pad = controller.extendedGamepad else { return }

        pad.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
            let swap = self?.swapABXYProvider?() ?? false
            self?.fire(slot: swap ? .b : .a, pressed: pressed, fallback: swap ? .escape : .enter)
        }
        pad.buttonB.pressedChangedHandler = { [weak self] _, _, pressed in
            let swap = self?.swapABXYProvider?() ?? false
            self?.fire(slot: swap ? .a : .b, pressed: pressed, fallback: swap ? .enter : .escape)
        }
        pad.buttonX.pressedChangedHandler = { [weak self] _, _, pressed in
            let swap = self?.swapABXYProvider?() ?? false
            self?.fire(slot: swap ? .y : .x, pressed: pressed, fallback: swap ? .shiftLeft : .x)
        }
        pad.buttonY.pressedChangedHandler = { [weak self] _, _, pressed in
            let swap = self?.swapABXYProvider?() ?? false
            self?.fire(slot: swap ? .x : .y, pressed: pressed, fallback: swap ? .x : .shiftLeft)
        }
        pad.buttonMenu.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.fire(slot: .start, pressed: pressed, fallback: .enter)
        }
        pad.buttonOptions?.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.fire(slot: .select, pressed: pressed, fallback: .shiftLeft)
        }
        pad.leftShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.fire(slot: .l1, pressed: pressed, fallback: .q)
        }
        pad.rightShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.fire(slot: .r1, pressed: pressed, fallback: .w)
        }
        pad.leftTrigger.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.fire(slot: .l2, pressed: pressed, fallback: .e)
        }
        pad.rightTrigger.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.fire(slot: .r2, pressed: pressed, fallback: .r)
        }

        pad.dpad.valueChangedHandler = { [weak self] _, xValue, yValue in
            self?.applyAxes(x: xValue, y: yValue)
        }
        pad.leftThumbstick.valueChangedHandler = { [weak self] _, xValue, yValue in
            self?.applyAxes(x: xValue, y: yValue)
            self?.onAnalog?(0, Int32(xValue * 32767.0), Int32(-yValue * 32767.0))
        }
        pad.rightThumbstick.valueChangedHandler = { [weak self] _, xValue, yValue in
            self?.onAnalog?(1, Int32(xValue * 32767.0), Int32(-yValue * 32767.0))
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
