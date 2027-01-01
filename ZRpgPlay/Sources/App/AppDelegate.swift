import AVFoundation
import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    static var orientationLock: UIInterfaceOrientationMask = .allButUpsideDown

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        EngineLogger.shared.log("[App] PocketRealm launched")
        Self.configureAudioSession(mixWithOthers: true)
        return true
    }

    static func configureAudioSession(mixWithOthers: Bool) {
        let session = AVAudioSession.sharedInstance()
        do {
            if mixWithOthers {
                try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers, .duckOthers])
            } else {
                try session.setCategory(.playback, mode: .default, options: [])
            }
            try session.setActive(true)
            EngineLogger.shared.log("[Audio] Session active (mixWithOthers=\(mixWithOthers))")
        } catch {
            EngineLogger.shared.log("[Audio] Session config error: \(error.localizedDescription)")
        }
    }

    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        AppDelegate.orientationLock
    }

    static func applyOrientation(_ mode: OrientationMode) {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { applyOrientation(mode) }
            return
        }
        let previous = orientationLock
        switch mode {
        case .auto:
            orientationLock = .allButUpsideDown
        case .portrait:
            orientationLock = .portrait
        case .landscape:
            orientationLock = .landscape
        }

        if previous != orientationLock {
            EngineLogger.shared.log("[Orientation] Applying mode: \(mode.rawValue)")
        }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
        for win in scene.windows {
            var current = win.rootViewController
            while let vc = current {
                vc.setNeedsUpdateOfSupportedInterfaceOrientations()
                current = vc.presentedViewController
            }
        }
        if #available(iOS 16.0, *) {
            let prefs = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: orientationLock)
            scene.requestGeometryUpdate(prefs) { err in
                EngineLogger.shared.log("[Orientation] Update failed: \(err.localizedDescription)")
            }
        }
    }
}
