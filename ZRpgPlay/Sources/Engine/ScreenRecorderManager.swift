import Foundation
import ReplayKit
import UIKit

@MainActor
final class ScreenRecorderManager: NSObject, ObservableObject, RPPreviewViewControllerDelegate {
    static let shared = ScreenRecorderManager()

    @Published var isRecording: Bool = false
    @Published var statusMessage: String?
    private var isTransitioning: Bool = false

    private override init() {
        super.init()
    }

    func toggleRecording() {
        guard !isTransitioning else { return }
        let recorder = RPScreenRecorder.shared()
        guard recorder.isAvailable else {
            DispatchQueue.main.async { [weak self] in
                self?.statusMessage = "Screen recording unavailable"
            }
            return
        }
        isTransitioning = true
        if isRecording {
            recorder.stopRecording { [weak self] preview, error in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.isTransitioning = false
                    self.isRecording = false
                    if let error {
                        self.statusMessage = "Record error: \(error.localizedDescription)"
                        EngineLogger.shared.log("[Recorder] Stop error: \(error.localizedDescription)")
                    } else if let preview {
                        EngineLogger.shared.log("[Recorder] Stopped recording; preview ready")
                        preview.previewControllerDelegate = self
                        if let scene = UIApplication.shared.connectedScenes
                            .compactMap({ $0 as? UIWindowScene })
                            .first(where: { $0.activationState == .foregroundActive }),
                           let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController {
                            var top = root
                            while let presented = top.presentedViewController {
                                top = presented
                            }
                            top.present(preview, animated: true)
                            self.statusMessage = "Preview ready to save!"
                        } else {
                            self.statusMessage = "Clip recorded!"
                        }
                    } else {
                        self.statusMessage = "Recording stopped"
                    }
                }
            }
        } else {
            recorder.startRecording { [weak self] error in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.isTransitioning = false
                    if let error {
                        self.statusMessage = "Record error: \(error.localizedDescription)"
                        EngineLogger.shared.log("[Recorder] Start error: \(error.localizedDescription)")
                    } else {
                        self.isRecording = true
                        self.statusMessage = "Recording…"
                        EngineLogger.shared.log("[Recorder] Started recording")
                    }
                }
            }
        }
    }

    func previewControllerDidFinish(_ previewController: RPPreviewViewController) {
        previewController.dismiss(animated: true)
        EngineLogger.shared.log("[Recorder] Preview dismissed")
    }
}
