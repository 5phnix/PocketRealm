import Foundation
import GameController
import SwiftUI

final class GameControllerBridge: ObservableObject {
    @Published var isControllerConnected: Bool = false
    @Published var controllerName: String = ""

    var onKey: ((_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void)?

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

    private func bindHandlers(to controller: GCController) {
        guard let pad = controller.extendedGamepad else { return }

        pad.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.onKey?(pressed, 13, "Enter", "Enter")
        }
        pad.buttonB.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.onKey?(pressed, 27, "Escape", "Escape")
        }
        pad.buttonX.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.onKey?(pressed, 88, "x", "KeyX")
        }
        pad.buttonY.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.onKey?(pressed, 16, "Shift", "ShiftLeft")
        }
        pad.buttonMenu.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.onKey?(pressed, 27, "Escape", "Escape")
        }
        pad.leftShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.onKey?(pressed, 33, "PageUp", "PageUp")
        }
        pad.rightShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.onKey?(pressed, 34, "PageDown", "PageDown")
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
