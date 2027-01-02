import Foundation

enum CoverScraper {
    private static let libretroRegions = [
        "", " (USA)", " (USA) (En,Fr,Es)", " (Europe)", " (Europe) (En,Fr,De,Es,It)", " (USA, Europe)", " (Japan)", " (World)"
    ]
    private static let libretroFolders = ["Named_Boxarts", "Named_Titles"]

    /// Attempts to fetch matching boxart (with title-screen & Steam Store fallback).
    static func fetchBoxart(title: String, engine: GameEngine, romFilename: String? = nil) async -> Data? {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let candidates = candidateTitles(from: title, romFilename: romFilename)
        guard !candidates.isEmpty else { return nil }

        let systems = candidateSystems(for: engine, romFilename: romFilename)
        if !systems.isEmpty {
            for sys in systems {
                guard !Task.isCancelled else { return nil }
                guard let escSys = sys.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { continue }
                for folder in libretroFolders {
                    for rawCandidate in candidates {
                        let encodedTitle = rawCandidate
                            .replacingOccurrences(of: "&", with: "_")
                            .replacingOccurrences(of: "/", with: "_")
                            .replacingOccurrences(of: ":", with: "_")
                        for region in libretroRegions {
                            let name = "\(encodedTitle)\(region).png"
                            guard let escName = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
                                  let url = URL(string: "https://thumbnails.libretro.com/\(escSys)/\(folder)/\(escName)") else {
                                continue
                            }
                            if let data = await fetchImageData(from: url) {
                                return data
                            }
                        }
                    }
                }
            }
        }

        // Fallback for PC / RPG Maker / Ren'Py / indie / console games via Steam Store Search
        for rawCandidate in candidates {
            guard !Task.isCancelled else { return nil }
            let clean = cleanGameTitle(
                rawCandidate
                    .replacingOccurrences(of: " - ", with: " ")
                    .replacingOccurrences(of: ":", with: " ")
            )
            var searchComps = URLComponents(string: "https://store.steampowered.com/api/storesearch/")
            searchComps?.queryItems = [
                URLQueryItem(name: "term", value: clean),
                URLQueryItem(name: "l", value: "english"),
                URLQueryItem(name: "cc", value: "us")
            ]
            guard !clean.isEmpty,
                  let searchURL = searchComps?.url else {
                continue
            }
            var searchReq = URLRequest(url: searchURL, timeoutInterval: 6)
            searchReq.setValue("PocketRealm-iOS", forHTTPHeaderField: "User-Agent")
            if let (jsonData, resp) = try? await URLSession.shared.data(for: searchReq),
               let http = resp as? HTTPURLResponse, http.statusCode == 200,
               let root = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
               let items = root["items"] as? [[String: Any]],
               let first = items.first {
                var imageCandidates: [String] = []
                if let appId = first["id"] as? Int {
                    imageCandidates.append("https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/\(appId)/library_600x900.jpg")
                    imageCandidates.append("https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/\(appId)/header.jpg")
                }
                if let tiny = first["tiny_image"] as? String {
                    imageCandidates.append(tiny)
                }
                for imgURLStr in imageCandidates {
                    guard let imgURL = URL(string: imgURLStr) else { continue }
                    if let imgData = await fetchImageData(from: imgURL) {
                        return imgData
                    }
                }
            }
        }

        return nil
    }

    private static func fetchImageData(from url: URL) async -> Data? {
        guard !Task.isCancelled else { return nil }
        var req = URLRequest(url: url, timeoutInterval: 6)
        req.setValue("PocketRealm-iOS", forHTTPHeaderField: "User-Agent")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, http.statusCode == 200,
              (http.mimeType?.hasPrefix("image/") ?? true),
              data.count > 1024 else {
            return nil
        }
        return data
    }

    private static func candidateTitles(from title: String, romFilename: String?) -> [String] {
        var results: [String] = []
        let strippedTitle = stripRomExtension(title)
        let inputs = [strippedTitle, (romFilename as NSString?)?.deletingPathExtension ?? ""].filter { !$0.isEmpty }
        for raw in inputs {
            let trimmedRaw = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedRaw.isEmpty && !results.contains(trimmedRaw) {
                results.append(trimmedRaw)
            }
            let cleaned = cleanGameTitle(raw)
            if !cleaned.isEmpty && !results.contains(cleaned) {
                results.append(cleaned)
            }
            let hyphenFixed = cleaned.replacingOccurrences(of: " - ", with: " _ ")
            if !hyphenFixed.isEmpty && !results.contains(hyphenFixed) {
                results.append(hyphenFixed)
            }
            if cleaned.localizedCaseInsensitiveContains("Pokemon ") && !cleaned.contains(" - ") {
                let parts = cleaned.split(separator: " ", maxSplits: 1).map(String.init)
                if parts.count == 2 {
                    let dashed = "\(parts[0]) - \(parts[1]) Version"
                    if !results.contains(dashed) { results.append(dashed) }
                    let dashedPlain = "\(parts[0]) - \(parts[1])"
                    if !results.contains(dashedPlain) { results.append(dashedPlain) }
                }
            }
        }
        return results
    }

    private static func candidateSystems(for engine: GameEngine, romFilename: String?) -> [String] {
        if engine == .psx {
            return ["Sony - PlayStation"]
        }
        if engine == .arcade {
            return ["FBNeo - Arcade Games"]
        }
        if engine == .dos {
            return ["DOS"]
        }
        if engine == .pce {
            return ["NEC - PC Engine - TurboGrafx 16"]
        }
        let ext = (romFilename as NSString?)?.pathExtension.lowercased() ?? ""
        switch ext {
        case "gba": return ["Nintendo - Game Boy Advance"]
        case "gbc": return ["Nintendo - Game Boy Color"]
        case "gb": return ["Nintendo - Game Boy"]
        case "sfc", "smc": return ["Nintendo - Super Nintendo Entertainment System"]
        case "nes": return ["Nintendo - Nintendo Entertainment System"]
        case "nds": return ["Nintendo - Nintendo DS"]
        case "md", "gen", "smd": return ["Sega - Mega Drive - Genesis"]
        case "sms": return ["Sega - Master System - Mark III"]
        case "gg": return ["Sega - Game Gear"]
        default:
            if engine == .retro {
                return [
                    "Nintendo - Game Boy Advance",
                    "Nintendo - Super Nintendo Entertainment System",
                    "Nintendo - Nintendo Entertainment System"
                ]
            }
            return []
        }
    }

    private static func stripRomExtension(_ raw: String) -> String {
        let exts = [".nkit.iso", ".nkit.gcz", ".nkit", ".rvz", ".gcm", ".ciso", ".gcz", ".wbfs", ".iso", ".chd", ".pbp", ".m3u", ".cue", ".zip", ".7z", ".dosz", ".swf", ".nes", ".sfc", ".smc", ".gba", ".gbc", ".gb", ".nds", ".n64", ".z64", ".v64", ".md", ".gen", ".smd", ".sms", ".gg", ".pce"]
        let lower = raw.lowercased()
        for ext in exts where lower.hasSuffix(ext) {
            return String(raw.dropLast(ext.count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return raw
    }

    private static let tagStripRegexes: [NSRegularExpression] = [
        #"\s*\([^)]*\)"#,
        #"\s*\[[^\]]*\]"#
    ].compactMap { try? NSRegularExpression(pattern: $0) }

    private static let whitespaceCollapseRegex = try? NSRegularExpression(pattern: #"\s+"#)

    private static func cleanGameTitle(_ raw: String) -> String {
        var s = raw.replacingOccurrences(of: "_", with: " ")
        // Strip parenthetical / bracket tags like (USA), (Disc 1), [!], [Rev A]
        for regex in tagStripRegexes {
            let range = NSRange(s.startIndex..<s.endIndex, in: s)
            s = regex.stringByReplacingMatches(in: s, range: range, withTemplate: "")
        }
        if let wsRegex = whitespaceCollapseRegex {
            let range = NSRange(s.startIndex..<s.endIndex, in: s)
            s = wsRegex.stringByReplacingMatches(in: s, range: range, withTemplate: " ")
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
