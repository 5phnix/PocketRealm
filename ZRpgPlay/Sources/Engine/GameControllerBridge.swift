import Foundation
import GameController
import SwiftUI

final class GameControllerBridge: ObservableObject {
    @Published var isControllerConnected: Bool = false
    @Published var controllerName: String = ""

    var onKey: ((_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void)?
    var mappingsProvider: (() -> [GamepadMapping])?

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
        guard let controller = GCController.controllers().first else {
            isControllerConnected = false
            controllerName = ""
            return
        }

        isControllerConnected = true
        controllerName = controller.vendorName ?? "Controller"
        bindHandlers(to: controller)
    }

    private func fire(slot: GamepadSlot, pressed: Bool, fallback: KeyBinding) {
        let binding = mappingsProvider?().first(where: { $0.slot == slot })?.binding ?? fallback
        onKey?(pressed, binding.keyCode, binding.key, binding.code)
    }

    private func bindHandlers(to controller: GCController) {
        guard let pad = controller.extendedGamepad else { return }

        pad.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.fire(slot: .a, pressed: pressed, fallback: .enter)
        }
        pad.buttonB.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.fire(slot: .b, pressed: pressed, fallback: .escape)
        }
        pad.buttonX.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.fire(slot: .x, pressed: pressed, fallback: .x)
        }
        pad.buttonY.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.fire(slot: .y, pressed: pressed, fallback: .shiftLeft)
        }
        pad.buttonMenu.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.fire(slot: .start, pressed: pressed, fallback: .enter)
        }
        pad.leftShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.fire(slot: .l1, pressed: pressed, fallback: .enter)
        }
        pad.rightShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.fire(slot: .r1, pressed: pressed, fallback: .escape)
        }

        pad.dpad.valueChangedHandler = { [weak self] _, xValue, yValue in
            self?.applyAxes(x: xValue, y: yValue)
        }
        pad.leftThumbstick.valueChangedHandler = { [weak self] _, xValue, yValue in
            self?.applyAxes(x: xValue, y: yValue)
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
