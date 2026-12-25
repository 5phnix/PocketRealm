import Foundation
import ReplayKit

final class ScreenRecorderManager: ObservableObject {
    static let shared = ScreenRecorderManager()

    @Published var isRecording: Bool = false
    @Published var statusMessage: String?

    private init() {}

    func toggleRecording() {
        let recorder = RPScreenRecorder.shared()
        guard recorder.isAvailable else {
            statusMessage = "Screen recording unavailable"
            return
        }
        if isRecording {
            recorder.stopRecording { [weak self] preview, error in
                DispatchQueue.main.async {
                    self?.isRecording = false
                    if let error {
                        self?.statusMessage = "Record error: \(error.localizedDescription)"
                    } else if preview != nil {
                        self?.statusMessage = "Clip saved!"
                    }
                }
            }
        } else {
            recorder.startRecording { [weak self] error in
                DispatchQueue.main.async {
                    if let error {
                        self?.statusMessage = "Record error: \(error.localizedDescription)"
                    } else {
                        self?.isRecording = true
                        self?.statusMessage = "Recording…"
                    }
                }
            }
        }
    }
}
