import Foundation

/// Lightweight, thread-safe on-device engine diagnostic logger.
/// Writes to `Documents/last_engine_log.txt` so native engine (mkxp-z, EasyRPG, Ren'Py, Libretro, Metal)
/// startup steps, window attachment, and frame timings can be copied straight from Settings.
final class EngineLogger {
    static let shared = EngineLogger()

    private let queue = DispatchQueue(label: "com.pocketrealm.enginelogger")
    private let maxBytes = 512 * 1024

    var logURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return docs.appendingPathComponent("last_engine_log.txt")
    }

    func log(_ message: String) {
        let ts = Self.timestamp()
        let line = "[\(ts)] \(message)\n"
        queue.async { [url = logURL, maxBytes] in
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
                try? handle.write(contentsOf: data)
            }
        }
    }

    func readLog() -> String {
        queue.sync {
            (try? String(contentsOf: logURL, encoding: .utf8)) ?? "(No engine logs recorded yet.)"
        }
    }

    func clear() {
        queue.async { [url = logURL] in
            try? FileManager.default.removeItem(at: url)
        }
    }

    private static func timestamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f.string(from: Date())
    }
}

@_cdecl("zrpg_engine_log")
public func zrpg_engine_log(_ msg: UnsafePointer<CChar>?) {
    guard let msg else { return }
    let str = String(cString: msg)
    EngineLogger.shared.log(str)
}
