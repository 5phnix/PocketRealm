import Foundation
import CoreMotion

final class WiiMotionController: ObservableObject {
    @Published var isActive: Bool = false

    private let motionManager = CMMotionManager()
    private var lastShakeTime: CFAbsoluteTime = 0

    func start() {
        guard !isActive, motionManager.isDeviceMotionAvailable else { return }
        isActive = true
        motionManager.deviceMotionUpdateInterval = 1.0 / 60.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion, self.isActive else { return }

            // Tilt steering (roll/pitch mapped to left analog stick)
            let tiltX = max(-1.0, min(1.0, motion.gravity.y * -1.4))
            let tiltY = max(-1.0, min(1.0, motion.gravity.x * 1.4))
            NativeEngineBridge.setLibretroAnalog(
                index: 0,
                x: Int32(tiltX * 32767.0),
                y: Int32(tiltY * 32767.0)
            )

            // Shake gesture -> pulse L2/Shake button
            let acc = motion.userAcceleration
            let mag = sqrt(acc.x * acc.x + acc.y * acc.y + acc.z * acc.z)
            let now = CFAbsoluteTimeGetCurrent()
            if mag > 1.85 && (now - self.lastShakeTime) > 0.35 {
                self.lastShakeTime = now
                NativeEngineBridge.sendLibretroButton(down: true, code: "KeyE")
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    NativeEngineBridge.sendLibretroButton(down: false, code: "KeyE")
                }
            }
        }
    }

    func stop() {
        guard isActive else { return }
        isActive = false
        motionManager.stopDeviceMotionUpdates()
        NativeEngineBridge.setLibretroAnalog(index: 0, x: 0, y: 0)
    }

    deinit {
        stop()
    }
}
