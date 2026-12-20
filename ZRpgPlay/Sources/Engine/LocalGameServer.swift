import Foundation
import Network
import UniformTypeIdentifiers

final class LocalGameServer {
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "com.zrpgplay.server", qos: .userInitiated)

    let gameRoot: URL
    let saveRoot: URL
    private(set) var port: UInt16 = 0

    init(gameRoot: URL, saveRoot: URL) {
        self.gameRoot = gameRoot.standardizedFileURL
        self.saveRoot = saveRoot.standardizedFileURL
        try? FileManager.default.createDirectory(at: saveRoot, withIntermediateDirectories: true)
    }

    func start(completion: @escaping (Result<UInt16, Error>) -> Void) {
        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let listener = try NWListener(using: params, on: .any)
            self.listener = listener

            listener.stateUpdateHandler = { [weak self] state in
                switch state {
                case .ready:
                    if let port = self?.listener?.port?.rawValue {
                        self?.port = port
                        DispatchQueue.main.async { completion(.success(port)) }
                    }
                case .failed(let error):
                    DispatchQueue.main.async { completion(.failure(error)) }
                default:
                    break
                }
            }

            listener.newConnectionHandler = { [weak self] conn in
                self?.handle(connection: conn)
            }

            listener.start(queue: queue)
        } catch {
            DispatchQueue.main.async { completion(.failure(error)) }
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    private func handle(connection: NWConnection) {
        connection.start(queue: queue)
        readRequest(connection: connection, buffer: Data())
    }

    private func readRequest(connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else { connection.cancel(); return }
            if error != nil {
                connection.cancel()
                return
            }

            var accumulated = buffer
            if let data { accumulated.append(data) }

            guard let headerRange = accumulated.range(of: Data("\r\n\r\n".utf8)) else {
                if isComplete { connection.cancel() }
                else { self.readRequest(connection: connection, buffer: accumulated) }
                return
            }

            let headerData = accumulated[..<headerRange.lowerBound]
            let headerText = String(decoding: headerData, as: UTF8.self)
            let lines = headerText.components(separatedBy: "\r\n")
            let requestLine = lines.first?.split(separator: " ") ?? []
            guard requestLine.count >= 2 else {
                connection.cancel()
                return
            }

            let method = String(requestLine[0]).uppercased()
            let rawTarget = String(requestLine[1])
            let pathPart = rawTarget.components(separatedBy: "?").first ?? "/"
            let decodedPath = pathPart.removingPercentEncoding ?? pathPart

            let contentLength = lines.first(where: { $0.lowercased().hasPrefix("content-length:") })
                .flatMap { Int($0.split(separator: ":", maxSplits: 1).last?.trimmingCharacters(in: .whitespaces) ?? "") } ?? 0

            let bodyStart = headerRange.upperBound
            let currentBodyLength = accumulated.count - bodyStart

            if currentBodyLength < contentLength && !isComplete {
                self.readRequest(connection: connection, buffer: accumulated)
                return
            }

            let body = accumulated[bodyStart..<min(bodyStart + contentLength, accumulated.count)]
            let rangeHeader = lines.first(where: { $0.lowercased().hasPrefix("range:") })
                .map { String($0.split(separator: ":", maxSplits: 1).last ?? "").trimmingCharacters(in: .whitespaces) }

            self.route(method: method, path: decodedPath, body: Data(body), rangeHeader: rangeHeader, connection: connection)
        }
    }

    private func route(method: String, path: String, body: Data, rangeHeader: String?, connection: NWConnection) {
        if method == "OPTIONS" {
            send(status: "204 No Content", mime: "text/plain", data: Data(), connection: connection)
            return
        }

        if path.hasPrefix("/__fs/") {
            let endpoint = String(path.dropFirst(6))
            handleFSBridge(endpoint: endpoint, body: body, connection: connection)
            return
        }

        let trimmed = path == "/" ? "index.html" : String(path.drop(while: { $0 == "/" }))
        var target = gameRoot.appendingPathComponent(trimmed).standardizedFileURL

        guard target.path.hasPrefix(gameRoot.path) else {
            send(status: "403 Forbidden", mime: "text/plain", data: Data("Forbidden".utf8), connection: connection)
            return
        }

        // Case-insensitive lookup fallback for assets with mismatched casing
        if !FileManager.default.fileExists(atPath: target.path),
           let ciMatch = resolveCaseInsensitive(url: target) {
            target = ciMatch
        }

        // RPG Maker MV/MZ fallback: prefer .m4a when .ogg is requested on iOS WebKit
        if target.pathExtension.lowercased() == "ogg" {
            let m4a = target.deletingPathExtension().appendingPathExtension("m4a")
            if FileManager.default.fileExists(atPath: m4a.path) {
                target = m4a
            }
        }

        guard FileManager.default.fileExists(atPath: target.path),
              var data = try? Data(contentsOf: target, options: .mappedIfSafe) else {
            send(status: "404 Not Found", mime: "text/plain", data: Data("Not Found".utf8), connection: connection)
            return
        }

        var mime = mimeType(for: target)

        // Native stb_vorbis transcode for .ogg-only RPG Maker MZ audio (with disk cache)
        if target.pathExtension.lowercased() == "ogg" {
            if let wav = Self.cachedDecodeOggToWav(sourceURL: target, oggData: data) {
                data = wav
                mime = "audio/wav"
            }
        }

        // Basic single-range support for audio/video playback
        if let rangeHeader, rangeHeader.hasPrefix("bytes="), !data.isEmpty {
            let spec = rangeHeader.dropFirst(6).split(separator: "-", omittingEmptySubsequences: false)
            let start = Int(spec.first ?? "") ?? 0
            let end = spec.count > 1 && !spec[1].isEmpty ? (Int(spec[1]) ?? (data.count - 1)) : (data.count - 1)
            let safeStart = max(0, min(start, data.count - 1))
            let safeEnd = max(safeStart, min(end, data.count - 1))
            let slice = data.subdata(in: safeStart..<(safeEnd + 1))

            let extra = "Accept-Ranges: bytes\r\nContent-Range: bytes \(safeStart)-\(safeEnd)/\(data.count)\r\n"
            send(status: "206 Partial Content", mime: mime, data: slice, extraHeaders: extra, connection: connection)
            return
        }

        send(status: "200 OK", mime: mime, data: data, extraHeaders: "Accept-Ranges: bytes\r\n", connection: connection)
    }

    private func handleFSBridge(endpoint: String, body: Data, connection: NWConnection) {
        guard let req = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              let relPath = req["path"] as? String else {
            sendJSON(["error": "invalid request"], status: "400 Bad Request", connection: connection)
            return
        }

        let resolved = resolveBridgePath(relPath)

        switch endpoint {
        case "existsSync":
            let exists = FileManager.default.fileExists(atPath: resolved.path)
            sendJSON(["exists": exists], connection: connection)

        case "readFileSync":
            guard let data = try? Data(contentsOf: resolved) else {
                sendJSON(["error": "ENOENT"], status: "404 Not Found", connection: connection)
                return
            }
            sendJSON(["data": data.base64EncodedString()], connection: connection)

        case "writeFileSync":
            guard let b64 = req["data"] as? String,
                  let data = Data(base64Encoded: b64) else {
                sendJSON(["error": "invalid data"], status: "400 Bad Request", connection: connection)
                return
            }
            do {
                try FileManager.default.createDirectory(at: resolved.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: resolved, options: .atomic)
                sendJSON(["ok": true], connection: connection)
            } catch {
                sendJSON(["error": error.localizedDescription], status: "500 Internal Server Error", connection: connection)
            }

        case "mkdirSync":
            try? FileManager.default.createDirectory(at: resolved, withIntermediateDirectories: true)
            sendJSON(["ok": true], connection: connection)

        case "unlinkSync":
            try? FileManager.default.removeItem(at: resolved)
            sendJSON(["ok": true], connection: connection)

        case "readdirSync":
            let entries = (try? FileManager.default.contentsOfDirectory(atPath: resolved.path)) ?? []
            sendJSON(["entries": entries], connection: connection)

        default:
            sendJSON(["error": "unknown endpoint"], status: "404 Not Found", connection: connection)
        }
    }

    private static func cachedDecodeOggToWav(sourceURL: URL, oggData: Data) -> Data? {
        let fm = FileManager.default
        let cacheRoot = fm.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ZRpgOggCache", isDirectory: true)
        try? fm.createDirectory(at: cacheRoot, withIntermediateDirectories: true)

        let key = "\(sourceURL.path.hashValue)-\(oggData.count).wav"
        let cacheFile = cacheRoot.appendingPathComponent(key)

        if let cached = try? Data(contentsOf: cacheFile, options: .mappedIfSafe), !cached.isEmpty {
            return cached
        }

        guard let decoded = decodeOggToWav(oggData) else { return nil }
        try? decoded.write(to: cacheFile, options: .atomic)
        return decoded
    }

    private static func decodeOggToWav(_ oggData: Data) -> Data? {
        var outLen: Int = 0
        guard let wavPtr = oggData.withUnsafeBytes({ rawBuf -> UnsafeMutablePointer<UInt8>? in
            guard let base = rawBuf.bindMemory(to: UInt8.self).baseAddress else { return nil }
            return zrpg_decode_ogg_to_wav(base, oggData.count, &outLen)
        }), outLen > 0 else {
            return nil
        }
        defer { zrpg_free_wav(wavPtr) }
        return Data(bytes: wavPtr, count: outLen)
    }

    private func resolveCaseInsensitive(url: URL) -> URL? {
        let parent = url.deletingLastPathComponent()
        let wanted = url.lastPathComponent.lowercased()
        guard let entries = try? FileManager.default.contentsOfDirectory(at: parent, includingPropertiesForKeys: nil) else {
            return nil
        }
        return entries.first { $0.lastPathComponent.lowercased() == wanted }
    }

    private func resolveBridgePath(_ raw: String) -> URL {
        let cleaned = raw.trimmingCharacters(in: CharacterSet(charactersIn: "/\\"))
            .replacingOccurrences(of: "\\", with: "/")

        if cleaned.lowercased().hasPrefix("save/") || cleaned.lowercased() == "save" {
            let sub = cleaned.dropFirst(4).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            return sub.isEmpty ? saveRoot : saveRoot.appendingPathComponent(sub).standardizedFileURL
        }

        if cleaned.lowercased().hasPrefix("www/save/") {
            let sub = cleaned.dropFirst(9)
            return saveRoot.appendingPathComponent(String(sub)).standardizedFileURL
        }

        let candidate = gameRoot.appendingPathComponent(cleaned).standardizedFileURL
        if candidate.path.hasPrefix(gameRoot.path) {
            return candidate
        }
        return saveRoot.appendingPathComponent((cleaned as NSString).lastPathComponent).standardizedFileURL
    }

    private func sendJSON(_ obj: [String: Any], status: String = "200 OK", connection: NWConnection) {
        let data = (try? JSONSerialization.data(withJSONObject: obj)) ?? Data("{}".utf8)
        send(status: status, mime: "application/json; charset=utf-8", data: data, connection: connection)
    }

    private func send(status: String, mime: String, data: Data, extraHeaders: String = "", connection: NWConnection) {
        let header = "HTTP/1.1 \(status)\r\nContent-Type: \(mime)\r\nContent-Length: \(data.count)\r\nAccess-Control-Allow-Origin: *\r\nAccess-Control-Allow-Methods: GET, POST, OPTIONS\r\nAccess-Control-Allow-Headers: Content-Type\r\nCache-Control: no-cache\r\n\(extraHeaders)Connection: close\r\n\r\n"
        var packet = Data(header.utf8)
        packet.append(data)
        connection.send(content: packet, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    private func mimeType(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "html", "htm": return "text/html; charset=utf-8"
        case "js", "mjs": return "application/javascript; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "json": return "application/json; charset=utf-8"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "webp": return "image/webp"
        case "gif": return "image/gif"
        case "svg": return "image/svg+xml"
        case "m4a": return "audio/mp4"
        case "mp3": return "audio/mpeg"
        case "wav": return "audio/wav"
        case "ogg": return "audio/ogg"
        case "webm": return "video/webm"
        case "mp4": return "video/mp4"
        case "woff": return "font/woff"
        case "woff2": return "font/woff2"
        case "ttf": return "font/ttf"
        case "otf": return "font/otf"
        case "swf": return "application/x-shockwave-flash"
        case "wasm": return "application/wasm"
        default:
            return UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        }
    }

    deinit {
        stop()
    }
}
