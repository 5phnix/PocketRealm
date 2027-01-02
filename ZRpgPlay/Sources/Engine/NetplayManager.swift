import Foundation
import Network

final class NetplayManager: ObservableObject, @unchecked Sendable {
    static let shared = NetplayManager()

    @Published var isHosting: Bool = false
    @Published var isConnected: Bool = false
    @Published var statusText: String = "Offline (Single Device)"
    @Published var hostIP: String = "192.168.1.100"

    private var listener: NWListener?
    private var connection: NWConnection?
    private let port: NWEndpoint.Port = 55435

    private init() {}

    deinit {
        listener?.cancel()
        connection?.cancel()
    }

    func startHosting() {
        stop()
        do {
            let listener = try NWListener(using: .udp, on: port)
            listener.stateUpdateHandler = { [weak self] state in
                if case .failed(let err) = state {
                    EngineLogger.shared.log("[Netplay] Listener failed: \(err.localizedDescription)")
                    self?.isHosting = false
                    self?.statusText = "Host failed: \(err.localizedDescription)"
                }
            }
            listener.newConnectionHandler = { [weak self] conn in
                self?.setupConnection(conn, isHost: true)
            }
            listener.start(queue: .main)
            self.listener = listener
            isHosting = true
            if let ip = Self.localWiFiIPAddress() {
                statusText = "Hosting P2 at \(ip):55435"
                EngineLogger.shared.log("[Netplay] Hosting P2 at \(ip):55435")
            } else {
                statusText = "Hosting P2 on UDP port 55435"
            }
        } catch {
            EngineLogger.shared.log("[Netplay] Host error: \(error.localizedDescription)")
            statusText = "Host error: \(error.localizedDescription)"
        }
    }

    func connectToHost() {
        stop()
        let trimmed = hostIP.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            statusText = "Enter a valid host IP first"
            return
        }
        let host = NWEndpoint.Host(trimmed)
        let conn = NWConnection(host: host, port: port, using: .udp)
        setupConnection(conn, isHost: false)
    }

    func sendP2Button(down: Bool, code: String) {
        guard isConnected, let connection, !code.isEmpty else { return }
        let msg = "\(down ? 1 : 0):\(code)\n"
        connection.send(content: msg.data(using: .utf8), completion: .contentProcessed { error in
            if let error {
                EngineLogger.shared.log("[Netplay] Send error: \(error.localizedDescription)")
            }
        })
    }

    private func setupConnection(_ conn: NWConnection, isHost: Bool) {
        connection?.cancel()
        connection = conn
        conn.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready:
                self?.isConnected = true
                self?.statusText = isHost ? "Player 2 connected!" : "Connected as Player 2!"
            case .failed(let err):
                self?.isConnected = false
                self?.statusText = "Netplay failed: \(err.localizedDescription)"
            case .cancelled:
                self?.isConnected = false
            default:
                break
            }
        }
        conn.start(queue: .main)
        if isHost {
            receiveLoop(on: conn)
        }
    }

    private func receiveLoop(on conn: NWConnection) {
        conn.receiveMessage { [weak self] data, _, _, error in
            guard let self, self.connection === conn else { return }
            if let data, let text = String(data: data, encoding: .utf8) {
                for line in text.split(separator: "\n") where !line.isEmpty {
                    let parts = line.split(separator: ":", maxSplits: 1).map(String.init)
                    if parts.count == 2 {
                        NativeEngineBridge.sendLibretroButton(down: parts[0] == "1", code: parts[1], port: 1)
                    }
                }
            }
            if let error {
                EngineLogger.shared.log("[Netplay] Receive error: \(error.localizedDescription)")
            } else {
                self.receiveLoop(on: conn)
            }
        }
    }

    private static func localWiFiIPAddress() -> String? {
        var address: String?
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }
        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            let interface = ptr.pointee
            guard let addrPtr = interface.ifa_addr else { continue }
            let family = addrPtr.pointee.sa_family
            if family == UInt8(AF_INET) {
                let name = String(cString: interface.ifa_name)
                if name == "en0" {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    if getnameinfo(interface.ifa_addr, socklen_t(interface.ifa_addr.pointee.sa_len),
                                   &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 {
                        address = String(cString: hostname)
                        break
                    }
                }
            }
        }
        return address
    }

    func stop() {
        if isHosting || isConnected {
            EngineLogger.shared.log("[Netplay] Session stopped")
        }
        listener?.cancel()
        listener = nil
        connection?.cancel()
        connection = nil
        let reset = { [weak self] in
            self?.isHosting = false
            self?.isConnected = false
            self?.statusText = "Offline (Single Device)"
        }
        if Thread.isMainThread {
            reset()
        } else {
            DispatchQueue.main.async(execute: reset)
        }
    }
}
