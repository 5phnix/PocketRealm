import Foundation

/// Lightweight, thread-safe on-device engine diagnostic logger.
/// Writes to `Documents/last_engine_log.txt` so native engine (mkxp-z, EasyRPG, Ren'Py, Libretro, Metal)
/// startup steps, window attachment, and frame timings can be copied straight from Settings.
final class EngineLogger: @unchecked Sendable {
    static let shared = EngineLogger()
    private init() {}

    private let queue = DispatchQueue(label: "com.pocketrealm.enginelogger", qos: .utility)
    private let maxBytes = 512 * 1024
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    var logURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return docs.appendingPathComponent("last_engine_log.txt")
    }

    func log(_ message: String) {
        let clean = message.trimmingCharacters(in: .newlines)
        guard !clean.isEmpty else { return }
        let now = Date()
        queue.async { [url = logURL, maxBytes] in
            let ts = Self.dateFormatter.string(from: now)
            let line = "[\(ts)] \(clean)\n"
            guard let data = line.data(using: .utf8) else { return }
            let fm = FileManager.default
            if !fm.fileExists(atPath: url.path) {
                try? data.write(to: url, options: .atomic)
                return
            }
            if let attrs = try? fm.attributesOfItem(atPath: url.path),
               let size = attrs[.size] as? Int, size > maxBytes,
               let existing = try? Data(contentsOf: url) {
                let keep = existing.suffix(maxBytes / 2)
                var combined = Data("--- trimmed ---\n".utf8)
                combined.append(keep)
                combined.append(data)
                try? combined.write(to: url, options: .atomic)
                return
            }
            if let handle = try? FileHandle(forWritingTo: url) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                do {
                    try handle.write(contentsOf: data)
                } catch {
                    // Best-effort diagnostic logging
                }
            }
        }
    }

    func readLog() -> String {
        queue.sync {
            guard let text = (try? String(contentsOf: logURL, encoding: .utf8)) ?? (try? String(contentsOf: logURL, encoding: .isoLatin1)),
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return "(No engine logs recorded yet.)"
            }
            if text.count > 32_000 {
                return "…(showing latest 32,000 chars)…\n" + String(text.suffix(32_000))
            }
            return text
        }
    }

    func logFileSizeFormatted() -> String {
        queue.sync {
            guard let attrs = try? FileManager.default.attributesOfItem(atPath: logURL.path),
                  let bytes = attrs[.size] as? Int64 else {
                return "0 KB"
            }
            return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        }
    }

    func hasLogs() -> Bool {
        queue.sync { FileManager.default.fileExists(atPath: logURL.path) }
    }

    func clear() {
        queue.async { [url = logURL] in
            try? FileManager.default.removeItem(at: url)
        }
    }
}

@_cdecl("zrpg_engine_log")
public func zrpg_engine_log(_ msg: UnsafePointer<CChar>?) {
    guard let msg else { return }
    let str = String(cString: msg)
    guard !str.isEmpty else { return }
    EngineLogger.shared.log(str)
}
