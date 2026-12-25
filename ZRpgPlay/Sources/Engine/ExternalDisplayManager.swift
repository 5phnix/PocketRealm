import UIKit
import SwiftUI

final class ExternalDisplayManager: ObservableObject {
    static let shared = ExternalDisplayManager()

    @Published var isExternalDisplayConnected: Bool = false
    @Published var externalResolutionLabel: String = ""

    private var externalWindow: UIWindow?
    private var connectObserver: NSObjectProtocol?
    private var disconnectObserver: NSObjectProtocol?

    private init() {
        refreshConnectedDisplay()
        connectObserver = NotificationCenter.default.addObserver(
            forName: UIScene.willConnectNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshConnectedDisplay()
        }
        disconnectObserver = NotificationCenter.default.addObserver(
            forName: UIScene.didDisconnectNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshConnectedDisplay()
        }
    }

    func refreshConnectedDisplay() {
        let externalScene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.session.role == .windowExternalDisplayNonInteractive }

        if let scene = externalScene {
            isExternalDisplayConnected = true
            let bounds = scene.coordinateSpace.bounds
            externalResolutionLabel = "\(Int(bounds.width))×\(Int(bounds.height)) TV"
        } else {
            isExternalDisplayConnected = false
            externalResolutionLabel = ""
            detachExternalView()
        }
    }

    func attachExternalView<Content: View>(_ rootView: Content) {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.session.role == .windowExternalDisplayNonInteractive }) else {
            return
        }
        let window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: rootView)
        host.view.backgroundColor = .black
        window.rootViewController = host
        window.isHidden = false
        externalWindow = window
    }

    func detachExternalView() {
        externalWindow?.isHidden = true
        externalWindow = nil
    }
}
