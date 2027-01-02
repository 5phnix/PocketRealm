import Foundation
import Network
import UniformTypeIdentifiers

final class LocalGameServer: @unchecked Sendable {
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "com.zrpgplay.server", qos: .userInitiated, attributes: .concurrent)
    var onLog: ((String) -> Void)?

    let gameRoot: URL
    let saveRoot: URL
    private(set) var port: UInt16 = 0
    private static let headerSeparator = Data("\r\n\r\n".utf8)

    init(gameRoot: URL, saveRoot: URL) {
        self.gameRoot = gameRoot.standardizedFileURL
        self.saveRoot = saveRoot.standardizedFileURL
        do {
            try FileManager.default.createDirectory(at: saveRoot, withIntermediateDirectories: true)
        } catch {
            EngineLogger.shared.log("[Server] Failed creating saveRoot: \(error.localizedDescription)")
        }
    }

    deinit {
        stop()
    }

    func start(completion: @escaping (Result<UInt16, Error>) -> Void) {
        stop()
        var didComplete = false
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
                        EngineLogger.shared.log("[Server] Listening on 127.0.0.1:\(port)")
                        guard !didComplete else { return }
                        didComplete = true
                        DispatchQueue.main.async { completion(.success(port)) }
                    }
                case .failed(let error):
                    EngineLogger.shared.log("[Server] Failed: \(error.localizedDescription)")
                    guard !didComplete else { return }
                    didComplete = true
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
        if listener != nil {
            EngineLogger.shared.log("[Server] Stopped (port \(port))")
        }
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

            guard let headerRange = accumulated.range(of: Self.headerSeparator) else {
                if isComplete || accumulated.count > 65_536 { connection.cancel() }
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

            let contentLength = max(0, lines.first(where: { $0.lowercased().hasPrefix("content-length:") })
                .flatMap { Int($0.split(separator: ":", maxSplits: 1).last?.trimmingCharacters(in: .whitespaces) ?? "") } ?? 0)
            let maxBodyBytes = 64 * 1024 * 1024
            if contentLength > maxBodyBytes {
                self.send(status: "413 Payload Too Large", mime: "text/plain", data: Data("Payload Too Large".utf8), connection: connection)
                return
            }

            let bodyStart = headerRange.upperBound
            let currentBodyLength = max(0, accumulated.count - bodyStart)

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

    private func emitLog(_ msg: String) {
        DispatchQueue.main.async { [weak self] in
            self?.onLog?(msg)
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

        // Serve bundled offline Ruffle Flash player assets (/__ruffle/*)
        if path.hasPrefix("/__ruffle/") {
            let fileName = String(path.dropFirst(10)).components(separatedBy: "?").first ?? ""
            let safeName = (fileName as NSString).lastPathComponent
            guard !safeName.isEmpty else {
                send(status: "400 Bad Request", mime: "text/plain", data: Data("Bad request".utf8), connection: connection)
                return
            }
            let urlA = Bundle.main.resourceURL?.appendingPathComponent("ruffle/\(safeName)")
            let urlB = Bundle.main.resourceURL?.appendingPathComponent(safeName)
            let resolved = [urlA, urlB].compactMap { $0 }.first { FileManager.default.fileExists(atPath: $0.path) }

            if let resolved, let ruffleData = try? Data(contentsOf: resolved, options: .mappedIfSafe) {
                send(status: "200 OK", mime: mimeType(for: resolved), data: ruffleData, headOnly: method == "HEAD", connection: connection)
                return
            }
            send(status: "404 Not Found", mime: "text/plain", data: Data("Ruffle asset missing".utf8), connection: connection)
            return
        }

        let trimmed = path == "/" ? "index.html" : String(path.drop(while: { $0 == "/" }))
        var target = gameRoot.appendingPathComponent(trimmed).standardizedFileURL

        guard target.path == gameRoot.path || target.path.hasPrefix(gameRoot.path + "/") else {
            send(status: "403 Forbidden", mime: "text/plain", data: Data("Forbidden".utf8), connection: connection)
            return
        }

        // Walk every path segment case-insensitively (fixes img/Layers/ vs img/layers/ etc.)
        if !FileManager.default.fileExists(atPath: target.path),
           let ciMatch = resolveCaseInsensitiveDeep(relativePath: trimmed) {
            target = ciMatch
        }

        // RPG Maker MV/MZ audio cross-format fallback:
        // - If .m4a requested (default on iOS WebKit!) and missing, look for sibling .ogg and decode via stb_vorbis!
        // - If .ogg requested and missing, look for sibling .m4a.
        let reqExt = target.pathExtension.lowercased()
        if reqExt == "m4a" && !FileManager.default.fileExists(atPath: target.path) {
            let oggSibling = target.deletingPathExtension().appendingPathExtension("ogg")
            if FileManager.default.fileExists(atPath: oggSibling.path) {
                target = oggSibling
            } else if let ciOgg = resolveCaseInsensitiveDeep(relativePath: trimmed.replacingOccurrences(of: ".m4a", with: ".ogg", options: .caseInsensitive)) {
                target = ciOgg
            }
        } else if reqExt == "ogg" && !FileManager.default.fileExists(atPath: target.path) {
            let m4aSibling = target.deletingPathExtension().appendingPathExtension("m4a")
            if FileManager.default.fileExists(atPath: m4aSibling.path) {
                target = m4aSibling
            } else if let ciM4a = resolveCaseInsensitiveDeep(relativePath: trimmed.replacingOccurrences(of: ".ogg", with: ".m4a", options: .caseInsensitive)) {
                target = ciM4a
            }
        }

        // Also handle literal '%' filenames (e.g. $rodywalkingwine5%(5).png) using raw un-decoded target
        if !FileManager.default.fileExists(atPath: target.path), path.contains("%") {
            let rawClean = String(path.drop(while: { $0 == "/" }))
            let rawCandidate = gameRoot.appendingPathComponent(rawClean).standardizedFileURL
            if (rawCandidate.path == gameRoot.path || rawCandidate.path.hasPrefix(gameRoot.path + "/")) && FileManager.default.fileExists(atPath: rawCandidate.path) {
                target = rawCandidate
            }
        }

        // RPG Maker MV encrypted asset fallback (.rpgmvp / .png_ / .rpgmvo / .rpgmvm)
        if !FileManager.default.fileExists(atPath: target.path) {
            let ext = target.pathExtension.lowercased()
            if ext == "png" {
                for encExt in ["rpgmvp", "png_"] {
                    let encURL = target.deletingPathExtension().appendingPathExtension(encExt)
                    if FileManager.default.fileExists(atPath: encURL.path),
                       let dec = Self.decryptRPGMakerAsset(at: encURL, gameRoot: gameRoot) {
                        send(status: "200 OK", mime: "image/png", data: dec, connection: connection)
                        return
                    }
                }
            } else if ext == "m4a" || ext == "ogg" || ext == "rpgmvm" || ext == "rpgmvo" {
                let encOgg = target.deletingPathExtension().appendingPathExtension("rpgmvo")
                let encM4a = target.deletingPathExtension().appendingPathExtension("rpgmvm")
                if ext != "rpgmvm", FileManager.default.fileExists(atPath: encM4a.path), let dec = Self.decryptRPGMakerAsset(at: encM4a, gameRoot: gameRoot) {
                    send(status: "200 OK", mime: "audio/mp4", data: dec, connection: connection)
                    return
                }
                if FileManager.default.fileExists(atPath: encOgg.path), let dec = Self.decryptRPGMakerAsset(at: encOgg, gameRoot: gameRoot) {
                    if let wav = Self.cachedDecodeOggToWav(sourceURL: encOgg, oggData: dec) {
                        let out = (ext == "rpgmvm" || ext == "rpgmvo") ? Self.wrapAsRPGMV(wav, gameRoot: gameRoot) : wav
                        send(status: "200 OK", mime: (ext == "rpgmvm" || ext == "rpgmvo") ? "application/octet-stream" : "audio/wav", data: out, connection: connection)
                        return
                    }
                }
            }
        }

        guard FileManager.default.fileExists(atPath: target.path),
              var data = try? Data(contentsOf: target, options: .mappedIfSafe) else {
            // Optional missing layer/parallax PNGs should not crash indie RPG Maker MV games
            if trimmed.lowercased().hasPrefix("img/") {
                let ext = target.pathExtension.lowercased()
                if ext == "png" {
                    emitLog("404 fallback PNG: \(trimmed)")
                    send(status: "200 OK", mime: "image/png", data: Self.transparentPixelPNG, connection: connection)
                    return
                } else if ext == "rpgmvp" || ext == "png_" {
                    emitLog("404 fallback encrypted PNG: \(trimmed)")
                    let wrapped = Self.wrapAsRPGMV(Self.transparentPixelPNG, gameRoot: gameRoot)
                    send(status: "200 OK", mime: "application/octet-stream", data: wrapped, connection: connection)
                    return
                }
            }
            // Unused missing audio SFX/BGM should return silent WAV so preloaders never hang on black screen.
            // Wrap with RPGMV 16-byte header when requested as .rpgmvm/.rpgmvo so Decrypter never throws "Header is wrong".
            if trimmed.lowercased().hasPrefix("audio/") {
                let ext = target.pathExtension.lowercased()
                if ext == "rpgmvm" || ext == "rpgmvo" {
                    emitLog("404 silent RPGMV WAV: \(trimmed)")
                    let wrapped = Self.wrapAsRPGMV(Self.silentWAV, gameRoot: gameRoot)
                    send(status: "200 OK", mime: "application/octet-stream", data: wrapped, connection: connection)
                    return
                }
                emitLog("404 silent WAV: \(trimmed)")
                send(status: "200 OK", mime: "audio/wav", data: Self.silentWAV, connection: connection)
                return
            }
            emitLog("404 Not Found: \(trimmed)")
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
        if let rangeHeader, rangeHeader.lowercased().hasPrefix("bytes="), !data.isEmpty {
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

        send(status: "200 OK", mime: mime, data: data, extraHeaders: "Accept-Ranges: bytes\r\n", headOnly: method == "HEAD", connection: connection)
    }

    private func handleFSBridge(endpoint: String, body: Data, connection: NWConnection) {
        guard let req = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              let relPath = req["path"] as? String,
              !relPath.isEmpty else {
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
                EngineLogger.shared.log("[Server] writeFileSync error: \(error.localizedDescription)")
                sendJSON(["error": error.localizedDescription], status: "500 Internal Server Error", connection: connection)
            }

        case "mkdirSync":
            do {
                try FileManager.default.createDirectory(at: resolved, withIntermediateDirectories: true)
            } catch {
                EngineLogger.shared.log("[Server] mkdirSync error: \(error.localizedDescription)")
            }
            sendJSON(["ok": true], connection: connection)

        case "unlinkSync":
            do {
                if FileManager.default.fileExists(atPath: resolved.path) {
                    try FileManager.default.removeItem(at: resolved)
                }
            } catch {
                EngineLogger.shared.log("[Server] unlinkSync error: \(error.localizedDescription)")
            }
            sendJSON(["ok": true], connection: connection)

        case "readdirSync":
            let entries = ((try? FileManager.default.contentsOfDirectory(atPath: resolved.path)) ?? []).filter { !$0.hasPrefix(".") }
            sendJSON(["entries": entries], connection: connection)

        default:
            sendJSON(["error": "unknown endpoint"], status: "404 Not Found", connection: connection)
        }
    }

    private static func fnv1aHex(_ string: String) -> String {
        let hash = string.utf8.reduce(UInt64(14695981039346656037)) { acc, byte in
            (acc ^ UInt64(byte)) &* 1099511628211
        }
        return String(hash, radix: 16)
    }

    private static func cachedDecodeOggToWav(sourceURL: URL, oggData: Data) -> Data? {
        let fm = FileManager.default
        guard let cachesDir = fm.urls(for: .cachesDirectory, in: .userDomainMask).first else { return decodeOggToWav(oggData) }
        let cacheRoot = cachesDir.appendingPathComponent("ZRpgOggCache", isDirectory: true)
        do {
            try fm.createDirectory(at: cacheRoot, withIntermediateDirectories: true)
        } catch {
            EngineLogger.shared.log("[Server] Failed to create Ogg cache directory: \(error.localizedDescription)")
        }

        let key = "\(fnv1aHex(sourceURL.lastPathComponent))-\(oggData.count).wav"
        let cacheFile = cacheRoot.appendingPathComponent(key)

        if let cached = try? Data(contentsOf: cacheFile, options: .mappedIfSafe), !cached.isEmpty {
            return cached
        }

        guard let decoded = decodeOggToWav(oggData) else { return nil }
        do {
            try decoded.write(to: cacheFile, options: .atomic)
        } catch {
            EngineLogger.shared.log("[Server] Failed to write Ogg cache \(key): \(error.localizedDescription)")
        }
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

    // 1x1 transparent PNG fallback so missing optional img/layers/*.png files never block gameplay
    private static let transparentPixelPNG = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=")!

    // Minimal valid 1-sample silent PCM WAV so missing audio/se/*.m4a never hang preloaders
    private static let silentWAV: Data = {
        var bytes: [UInt8] = [
            0x52,0x49,0x46,0x46, 0x26,0x00,0x00,0x00, 0x57,0x41,0x56,0x45,
            0x66,0x6D,0x74,0x20, 0x10,0x00,0x00,0x00, 0x01,0x00, 0x01,0x00,
            0x44,0xAC,0x00,0x00, 0x88,0x58,0x01,0x00, 0x02,0x00, 0x10,0x00,
            0x64,0x61,0x74,0x61, 0x02,0x00,0x00,0x00, 0x00,0x00
        ]
        return Data(bytes)
    }()

    private static func encryptionKeyBytes(gameRoot: URL) -> [UInt8]? {
        guard let json = GameImporter.readSystemJSON(at: gameRoot),
              let keyHex = json["encryptionKey"] as? String, keyHex.count >= 32 else {
            return nil
        }
        var keyBytes: [UInt8] = []
        var idx = keyHex.startIndex
        for _ in 0..<16 {
            let next = keyHex.index(idx, offsetBy: 2)
            if let byte = UInt8(keyHex[idx..<next], radix: 16) {
                keyBytes.append(byte)
            }
            idx = next
        }
        return keyBytes.count == 16 ? keyBytes : nil
    }

    private static func decryptRPGMakerAsset(at fileURL: URL, gameRoot: URL) -> Data? {
        // Check fast disk cache first so encrypted games load 3x faster on repeat launches
        guard let cachesBase = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
        let cacheDir = cachesBase.appendingPathComponent("PocketRealmDecryptCache", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        } catch {
            EngineLogger.shared.log("[Server] Failed to create decrypt cache directory: \(error.localizedDescription)")
        }
        let relKey = "\(gameRoot.lastPathComponent)/\(fileURL.deletingLastPathComponent().lastPathComponent)/\(fileURL.lastPathComponent)"
        let cachedURL = cacheDir.appendingPathComponent("\(fnv1aHex(relKey))-\(fileURL.lastPathComponent)")
        if let cached = try? Data(contentsOf: cachedURL, options: .mappedIfSafe), !cached.isEmpty {
            return cached
        }

        guard let raw = try? Data(contentsOf: fileURL, options: .mappedIfSafe), raw.count > 32,
              let keyBytes = encryptionKeyBytes(gameRoot: gameRoot) else { return nil }

        // Strip 16-byte fake RPGMV header, XOR next 16 bytes with encryptionKey
        var out = Data(raw.dropFirst(16))
        for i in 0..<min(16, out.count) {
            out[i] ^= keyBytes[i]
        }
        do {
            try out.write(to: cachedURL, options: .atomic)
        } catch {
            EngineLogger.shared.log("[Server] Failed to cache decrypted asset \(fileURL.lastPathComponent): \(error.localizedDescription)")
        }
        return out
    }

    private static func wrapAsRPGMV(_ data: Data, gameRoot: URL) -> Data {
        // Standard 16-byte RPG Maker MV fake header ("RPGMV\0\0\0\0\x03\x01\0\0\0\0\0")
        let header: [UInt8] = [
            0x52, 0x50, 0x47, 0x4D, 0x56, 0x00, 0x00, 0x00,
            0x00, 0x03, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00
        ]
        var payload = data
        if let keyBytes = encryptionKeyBytes(gameRoot: gameRoot) {
            for i in 0..<min(16, payload.count) {
                payload[i] ^= keyBytes[i]
            }
        }
        var out = Data(header)
        out.append(payload)
        return out
    }

    private func resolveCaseInsensitiveDeep(relativePath: String) -> URL? {
        let components = relativePath.split(separator: "/").map(String.init)
        var current = gameRoot
        let fm = FileManager.default
        for part in components {
            let exact = current.appendingPathComponent(part)
            if fm.fileExists(atPath: exact.path) {
                current = exact
                continue
            }
            guard let entries = try? fm.contentsOfDirectory(at: current, includingPropertiesForKeys: nil, options: .skipsHiddenFiles),
                  let match = entries.first(where: { $0.lastPathComponent.lowercased() == part.lowercased() }) else {
                return nil
            }
            current = match
        }
        return current
    }

    private func resolveBridgePath(_ raw: String) -> URL {
        var cleaned = raw.trimmingCharacters(in: CharacterSet(charactersIn: "/\\"))
            .replacingOccurrences(of: "\\", with: "/")
        while cleaned.hasPrefix("./") {
            cleaned = String(cleaned.dropFirst(2))
        }

        let lower = cleaned.lowercased()
        let savePrefixLen: Int? = (lower.hasPrefix("save/") || lower == "save") ? 4 : ((lower.hasPrefix("www/save/") || lower == "www/save") ? 8 : nil)
        if let prefixLen = savePrefixLen {
            let sub = cleaned.dropFirst(prefixLen).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            guard !sub.isEmpty else { return saveRoot }
            let resolved = saveRoot.appendingPathComponent(sub).standardizedFileURL
            return (resolved.path == saveRoot.path || resolved.path.hasPrefix(saveRoot.path + "/")) ? resolved : saveRoot
        }

        let candidate = gameRoot.appendingPathComponent(cleaned).standardizedFileURL
        if candidate.path == gameRoot.path || candidate.path.hasPrefix(gameRoot.path + "/") {
            return candidate
        }
        return saveRoot.appendingPathComponent((cleaned as NSString).lastPathComponent).standardizedFileURL
    }

    private func sendJSON(_ obj: [String: Any], status: String = "200 OK", connection: NWConnection) {
        let data = (try? JSONSerialization.data(withJSONObject: obj)) ?? Data("{}".utf8)
        send(status: status, mime: "application/json; charset=utf-8", data: data, connection: connection)
    }

    private func send(status: String, mime: String, data: Data, extraHeaders: String = "", headOnly: Bool = false, connection: NWConnection) {
        let header = "HTTP/1.1 \(status)\r\nContent-Type: \(mime)\r\nContent-Length: \(data.count)\r\nAccess-Control-Allow-Origin: *\r\nAccess-Control-Allow-Methods: GET, HEAD, POST, OPTIONS\r\nAccess-Control-Allow-Headers: Content-Type\r\nCache-Control: no-cache\r\nX-Content-Type-Options: nosniff\r\n\(extraHeaders)Connection: close\r\n\r\n"
        var packet = Data(header.utf8)
        if !headOnly {
            packet.append(data)
        }
        connection.send(content: packet, completion: .contentProcessed { error in
            if let error {
                EngineLogger.shared.log("[Server] Send error (\(status)): \(error.localizedDescription)")
            }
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
        case "ico": return "image/x-icon"
        case "m4a": return "audio/mp4"
        case "mp3": return "audio/mpeg"
        case "wav": return "audio/wav"
        case "ogg": return "audio/ogg"
        case "opus": return "audio/opus"
        case "aac": return "audio/aac"
        case "flac": return "audio/flac"
        case "mid", "midi": return "audio/midi"
        case "webm": return "video/webm"
        case "mp4": return "video/mp4"
        case "m4v": return "video/x-m4v"
        case "mov": return "video/quicktime"
        case "woff": return "font/woff"
        case "woff2": return "font/woff2"
        case "ttf": return "font/ttf"
        case "otf": return "font/otf"
        case "swf": return "application/x-shockwave-flash"
        case "wasm": return "application/wasm"
        case "txt", "csv", "map": return "text/plain; charset=utf-8"
        case "xml": return "application/xml; charset=utf-8"
        case "vtt": return "text/vtt; charset=utf-8"
        case "bin": return "application/octet-stream"
        default:
            return UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        }
    }
}
