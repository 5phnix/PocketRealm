import Foundation
import Network
import Darwin
import UIKit

final class WiFiUploadServer: ObservableObject, @unchecked Sendable {
    @Published var isRunning: Bool = false
    @Published var serverURLString: String = ""
    @Published var lastStatus: String = ""

    private var listener: NWListener?
    private let queue = DispatchQueue(label: "com.zrpgplay.wifi", qos: .userInitiated)
    var onZipUploaded: ((URL) -> Void)?

    private let uploadDir: URL
    private static let headerSeparator = Data("\r\n\r\n".utf8)

    init(uploadDir: URL) {
        self.uploadDir = uploadDir
        try? FileManager.default.removeItem(at: uploadDir)
        do {
            try FileManager.default.createDirectory(at: uploadDir, withIntermediateDirectories: true)
        } catch {
            EngineLogger.shared.log("[WiFiUpload] Failed to create upload directory: \(error.localizedDescription)")
        }
    }

    deinit {
        listener?.cancel()
        DispatchQueue.main.async {
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    func toggle() {
        if isRunning { stop() } else { start() }
    }

    func start() {
        guard !isRunning else { return }
        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let listener = try NWListener(using: params, on: 8080)
            self.listener = listener

            listener.stateUpdateHandler = { [weak self] state in
                guard let self else { return }
                switch state {
                case .ready:
                    let ip = Self.localIPAddress() ?? "127.0.0.1"
                    let port = listener.port?.rawValue ?? 8080
                    DispatchQueue.main.async {
                        self.isRunning = true
                        UIApplication.shared.isIdleTimerDisabled = true
                        self.serverURLString = "http://\(ip):\(port)"
                        EngineLogger.shared.log("[WiFiUpload] Listening at \(self.serverURLString)")
                        self.lastStatus = "Open on your PC browser to upload .zip games"
                    }
                case .failed(let error):
                    DispatchQueue.main.async {
                        self.isRunning = false
                        UIApplication.shared.isIdleTimerDisabled = false
                        self.lastStatus = "Failed: \(error.localizedDescription)"
                        EngineLogger.shared.log("[WiFiUpload] Failed: \(error.localizedDescription)")
                    }
                case .cancelled:
                    DispatchQueue.main.async {
                        self.isRunning = false
                        UIApplication.shared.isIdleTimerDisabled = false
                    }
                default:
                    break
                }
            }

            listener.newConnectionHandler = { [weak self] conn in
                self?.handle(conn)
            }

            listener.start(queue: queue)
        } catch {
            DispatchQueue.main.async {
                self.isRunning = false
                self.lastStatus = error.localizedDescription
            }
        }
    }

    func stop() {
        if isRunning { EngineLogger.shared.log("[WiFiUpload] Stopped") }
        listener?.cancel()
        listener = nil
        DispatchQueue.main.async { [weak self] in
            self?.isRunning = false
            UIApplication.shared.isIdleTimerDisabled = false
            self?.serverURLString = ""
            self?.lastStatus = ""
        }
    }

    private func handle(_ conn: NWConnection) {
        conn.start(queue: queue)
        readRequest(conn: conn, buffer: Data())
    }

    private func readRequest(conn: NWConnection, buffer: Data) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 262_144) { [weak self] data, _, isComplete, error in
            guard let self else { conn.cancel(); return }
            if error != nil { conn.cancel(); return }

            var acc = buffer
            if let data { acc.append(data) }

            guard let headerRange = acc.range(of: Self.headerSeparator) else {
                if isComplete || acc.count > 65_536 { conn.cancel() } else { self.readRequest(conn: conn, buffer: acc) }
                return
            }

            let headerStr = String(decoding: acc[..<headerRange.lowerBound], as: UTF8.self)
            let lines = headerStr.components(separatedBy: "\r\n")
            let parts = (lines.first ?? "").split(separator: " ")
            guard parts.count >= 2 else { conn.cancel(); return }

            let method = String(parts[0]).uppercased()
            let path = String(parts[1]).components(separatedBy: "?").first ?? "/"

            if method == "GET" {
                self.sendHTMLPage(conn: conn)
                return
            }

            let contentLength = max(0, lines.first(where: { $0.lowercased().hasPrefix("content-length:") })
                .flatMap { Int($0.split(separator: ":", maxSplits: 1).last?.trimmingCharacters(in: .whitespaces) ?? "") } ?? 0)
            let bodyStart = headerRange.upperBound
            let currentLen = max(0, acc.count - bodyStart)

            if currentLen < contentLength && !isComplete {
                self.readRequest(conn: conn, buffer: acc)
                return
            }

            let body = acc.subdata(in: bodyStart..<min(bodyStart + contentLength, acc.count))

            if method == "POST" && path == "/upload" {
                let rawName = lines.first(where: { $0.lowercased().hasPrefix("x-filename:") })
                    .map { String($0.split(separator: ":", maxSplits: 1).last ?? "").trimmingCharacters(in: .whitespaces) }
                let decodedName = rawName?.removingPercentEncoding ?? "uploaded-game.zip"
                let baseName = URL(fileURLWithPath: decodedName).lastPathComponent
                let cleanName = baseName.isEmpty ? "uploaded-game.zip" : baseName
                let ext = URL(fileURLWithPath: cleanName).pathExtension.lowercased()
                let isSupportedExt = ext == "zip" || ext == "swf" || GameImporter.retroExtensions.contains(ext)
                let safeName = isSupportedExt ? cleanName : "\(cleanName).zip"
                let tempURL = self.uploadDir.appendingPathComponent("\(UUID().uuidString.prefix(6))-\(safeName)")

                guard !body.isEmpty else {
                    self.sendResponse(status: "400 Bad Request", contentType: "application/json", body: Data("{\"ok\":false,\"error\":\"empty\"}".utf8), conn: conn)
                    return
                }
                do {
                    try body.write(to: tempURL, options: .atomic)
                    DispatchQueue.main.async { [weak self] in
                        self?.lastStatus = "Received \(safeName) — importing..."
                        self?.onZipUploaded?(tempURL)
                    }
                    self.sendResponse(status: "200 OK", contentType: "application/json", body: Data("{\"ok\":true}".utf8), conn: conn)
                } catch {
                    EngineLogger.shared.log("[WiFiUpload] Failed writing \(safeName): \(error.localizedDescription)")
                    self.sendResponse(status: "500 Internal Server Error", contentType: "application/json", body: Data("{\"ok\":false}".utf8), conn: conn)
                }
            } else {
                self.sendResponse(status: "404 Not Found", contentType: "text/plain", body: Data("Not Found".utf8), conn: conn)
            }
        }
    }

    private func sendHTMLPage(conn: NWConnection) {
        let html = """
        <!DOCTYPE html>
        <html lang="en">
        <head>
          <meta charset="utf-8" />
          <meta name="viewport" content="width=device-width,initial-scale=1" />
          <title>PocketRealm — WiFi Upload</title>
          <style>
            body{margin:0;background:#0e0e13;color:#fff;font-family:-apple-system,system-ui,sans-serif;display:flex;align-items:center;justify-content:center;min-height:100vh;padding:20px;box-sizing:border-box}
            .card{max-width:440px;width:100%;background:#181820;border:1px solid #2b2b36;border-radius:24px;padding:28px;text-align:center}
            h1{margin:0 0 6px;font-size:22px;letter-spacing:1px}
            p{margin:0 0 20px;color:#9ea0b0;font-size:14px}
            .drop{border:2px dashed #6e5cfa;border-radius:16px;padding:28px 16px;margin-bottom:16px;cursor:pointer}
            button{width:100%;padding:13px;border:0;border-radius:999px;background:linear-gradient(90deg,#6e5cfa,#eb529e);color:#fff;font-weight:700;font-size:15px;cursor:pointer}
            #status{margin-top:14px;font-size:13px;color:#b8b9c9}
          </style>
        </head>
        <body>
          <div class="card">
            <h1>POCKETREALM</h1>
            <p>Upload a game <b>.zip</b>, Flash <b>.swf</b>, or Retro ROM directly to your iPhone over WiFi.</p>
            <input id="file" type="file" accept=".zip,.swf,.gba,.gbc,.gb,.nds,.nes,.sfc,.smc,.chd,.pbp,.iso,.dosz,.pce" hidden />
            <div class="drop" onclick="document.getElementById('file').click()" id="dropLabel">Tap or drag &amp; drop a game file here</div>
            <button onclick="upload()">Upload to iPhone</button>
            <div id="status"></div>
          </div>
          <script>
            const fileInput = document.getElementById('file');
            const label = document.getElementById('dropLabel');
            const status = document.getElementById('status');
            let droppedFile = null;
            fileInput.onchange = () => {
              droppedFile = null;
              label.textContent = fileInput.files[0] ? fileInput.files[0].name : 'Tap or drag & drop a game file here';
            };
            label.ondragover = (e) => { e.preventDefault(); label.style.borderColor = '#eb529e'; };
            label.ondragleave = () => { label.style.borderColor = '#6e5cfa'; };
            label.ondrop = (e) => {
              e.preventDefault();
              label.style.borderColor = '#6e5cfa';
              if (e.dataTransfer && e.dataTransfer.files && e.dataTransfer.files[0]) {
                droppedFile = e.dataTransfer.files[0];
                label.textContent = droppedFile.name;
              }
            };
            function upload() {
              const f = droppedFile || fileInput.files[0];
              if (!f) { status.textContent = 'Select or drop a game file first.'; return; }
              const xhr = new XMLHttpRequest();
              xhr.open('POST', '/upload');
              xhr.setRequestHeader('X-Filename', encodeURIComponent(f.name));
              xhr.upload.onprogress = (e) => {
                if (e.lengthComputable) {
                  const pct = Math.round((e.loaded / e.total) * 100);
                  const mbLoaded = (e.loaded / (1024 * 1024)).toFixed(1);
                  const mbTotal = (e.total / (1024 * 1024)).toFixed(1);
                  status.textContent = 'Uploading ' + pct + '% (' + mbLoaded + ' / ' + mbTotal + ' MB)...';
                }
              };
              xhr.onload = () => {
                status.textContent = xhr.status >= 200 && xhr.status < 300
                  ? 'Uploaded! PocketRealm is importing it now.'
                  : 'Upload failed (' + xhr.status + ').';
              };
              xhr.onerror = () => { status.textContent = 'Upload failed: network error.'; };
              status.textContent = 'Uploading ' + f.name + '...';
              xhr.send(f);
            }
          </script>
        </body>
        </html>
        """
        sendResponse(status: "200 OK", contentType: "text/html; charset=utf-8", body: Data(html.utf8), conn: conn)
    }

    private func sendResponse(status: String, contentType: String, body: Data, conn: NWConnection) {
        let header = "HTTP/1.1 \(status)\r\nContent-Type: \(contentType)\r\nX-Content-Type-Options: nosniff\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
        var packet = Data(header.utf8)
        packet.append(body)
        conn.send(content: packet, completion: .contentProcessed { err in
            if let err {
                EngineLogger.shared.log("[WiFiUpload] Send error: \(err.localizedDescription)")
            }
            conn.cancel()
        })
    }

    static func localIPAddress() -> String? {
        var address: String?
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        for ptr in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let flags = Int32(ptr.pointee.ifa_flags)
            guard let addrPtr = ptr.pointee.ifa_addr else { continue }
            let addr = addrPtr.pointee
            if (flags & (IFF_UP | IFF_RUNNING | IFF_LOOPBACK)) == (IFF_UP | IFF_RUNNING),
               addr.sa_family == UInt8(AF_INET) {
                let name = String(cString: ptr.pointee.ifa_name)
                if name == "en0" || name == "en1" || address == nil {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    if getnameinfo(ptr.pointee.ifa_addr, socklen_t(addr.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 {
                        address = String(cString: hostname)
                        if name == "en0" { break }
                    }
                }
            }
        }
        return address
    }
}
