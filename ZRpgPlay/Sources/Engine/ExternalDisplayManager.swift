import UIKit
import SwiftUI

final class ExternalDisplayManager: ObservableObject {
    static let shared = ExternalDisplayManager()

    @Published var isExternalDisplayConnected: Bool = false
    @Published var externalResolutionLabel: String = ""

    private var externalWindow: UIWindow?
    private var connectObserver: NSObjectProtocol?
    private var disconnectObserver: NSObjectProtocol?

    deinit {
        if let connectObserver { NotificationCenter.default.removeObserver(connectObserver) }
        if let disconnectObserver { NotificationCenter.default.removeObserver(disconnectObserver) }
    }

    private init() {
        refreshConnectedDisplay()
        connectObserver = NotificationCenter.default.addObserver(
            forName: UIScene.willConnectNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                self?.refreshConnectedDisplay()
            }
        }
        disconnectObserver = NotificationCenter.default.addObserver(
            forName: UIScene.didDisconnectNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let disconnectedScene = note.object as? UIScene
            DispatchQueue.main.async {
                self?.refreshConnectedDisplay(excluding: disconnectedScene)
            }
        }
    }

    func refreshConnectedDisplay(excluding disconnectedScene: UIScene? = nil) {
        let externalScene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0 !== disconnectedScene && $0.session.role == .windowExternalDisplayNonInteractive }

        if let scene = externalScene {
            let bounds = scene.coordinateSpace.bounds
            let newLabel = "\(Int(bounds.width))×\(Int(bounds.height)) TV"
            if !isExternalDisplayConnected || externalResolutionLabel != newLabel {
                EngineLogger.shared.log("[Display] External TV connected: \(newLabel)")
            }
            isExternalDisplayConnected = true
            externalResolutionLabel = newLabel
        } else {
            if isExternalDisplayConnected { isExternalDisplayConnected = false }
            if !externalResolutionLabel.isEmpty { externalResolutionLabel = "" }
            detachExternalView()
        }
    }

    func attachExternalView<Content: View>(_ rootView: Content) {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.session.role == .windowExternalDisplayNonInteractive }) else {
            return
        }
        detachExternalView()
        let window = UIWindow(windowScene: scene)
        window.frame = scene.coordinateSpace.bounds
        let host = UIHostingController(rootView: rootView)
        host.view.backgroundColor = .black
        window.rootViewController = host
        window.isHidden = false
        externalWindow = window
    }

    func detachExternalView() {
        externalWindow?.isHidden = true
        externalWindow?.rootViewController = nil
        externalWindow = nil
    }
}
