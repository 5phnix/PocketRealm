import Foundation
import Network

final class NetplayManager: ObservableObject {
    static let shared = NetplayManager()

    @Published var isHosting: Bool = false
    @Published var isConnected: Bool = false
    @Published var statusText: String = "Offline (Single Device)"
    @Published var hostIP: String = "192.168.1.100"

    private var listener: NWListener?
    private var connection: NWConnection?
    private let port: NWEndpoint.Port = 55435

    private init() {}

    func startHosting() {
        stop()
        do {
            let listener = try NWListener(using: .udp, on: port)
            listener.stateUpdateHandler = { [weak self] state in
                if case .failed(let err) = state {
                    DispatchQueue.main.async {
                        self?.isHosting = false
                        self?.statusText = "Host failed: \(err.localizedDescription)"
                    }
                }
            }
            listener.newConnectionHandler = { [weak self] conn in
                self?.setupConnection(conn, isHost: true)
            }
            listener.start(queue: .main)
            self.listener = listener
            isHosting = true
            statusText = "Hosting P2 on UDP port 55435"
        } catch {
            statusText = "Host error: \(error.localizedDescription)"
        }
    }

    func connectToHost() {
        stop()
        let host = NWEndpoint.Host(hostIP.trimmingCharacters(in: .whitespacesAndNewlines))
        let conn = NWConnection(host: host, port: port, using: .udp)
        setupConnection(conn, isHost: false)
    }

    func sendP2Button(down: Bool, code: String) {
        guard isConnected, let connection else { return }
        let msg = "\(down ? 1 : 0):\(code)\n"
        connection.send(content: msg.data(using: .utf8), completion: .contentProcessed { _ in })
    }

    private func setupConnection(_ conn: NWConnection, isHost: Bool) {
        connection = conn
        conn.stateUpdateHandler = { [weak self] state in
            DispatchQueue.main.async {
                switch state {
                case .ready:
                    self?.isConnected = true
                    self?.statusText = isHost ? "Player 2 connected!" : "Connected as Player 2!"
                case .failed(let err):
                    self?.isConnected = false
                    self?.statusText = "Netplay failed: \(err.localizedDescription)"
                default:
                    break
                }
            }
        }
        conn.start(queue: .main)
        if isHost {
            receiveLoop(on: conn)
        }
    }

    private func receiveLoop(on conn: NWConnection) {
        conn.receiveMessage { [weak self] data, _, _, error in
            if let data, let text = String(data: data, encoding: .utf8) {
                for line in text.split(separator: "\n") {
                    let parts = line.split(separator: ":", maxSplits: 1).map(String.init)
                    if parts.count == 2 {
                        NativeEngineBridge.sendLibretroButton(down: parts[0] == "1", code: parts[1], port: 1)
                    }
                }
            }
            if let self, self.connection === conn, error == nil {
                self.receiveLoop(on: conn)
            }
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        connection?.cancel()
        connection = nil
        isHosting = false
        isConnected = false
        statusText = "Offline (Single Device)"
    }
}
