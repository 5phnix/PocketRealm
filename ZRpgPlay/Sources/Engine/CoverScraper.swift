import Foundation

enum CoverScraper {
    /// Attempts to fetch matching boxart (with title-screen & Steam Store fallback).
    static func fetchBoxart(title: String, engine: GameEngine, romFilename: String? = nil) async -> Data? {
        let candidates = candidateTitles(from: title, romFilename: romFilename)
        guard !candidates.isEmpty else { return nil }

        let systems = candidateSystems(for: engine, romFilename: romFilename)
        if !systems.isEmpty {
            let regions = ["", " (USA)", " (USA) (En,Fr,Es)", " (Europe)", " (Europe) (En,Fr,De,Es,It)", " (USA, Europe)", " (Japan)", " (World)"]
            let folders = ["Named_Boxarts", "Named_Titles"]

            for sys in systems {
                guard let escSys = sys.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { continue }
                for folder in folders {
                    for rawCandidate in candidates {
                        let encodedTitle = rawCandidate
                            .replacingOccurrences(of: "&", with: "_")
                            .replacingOccurrences(of: "/", with: "_")
                            .replacingOccurrences(of: ":", with: "_")
                        for region in regions {
                            let name = "\(encodedTitle)\(region).png"
                            guard let escName = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
                                  let url = URL(string: "https://thumbnails.libretro.com/\(escSys)/\(folder)/\(escName)") else {
                                continue
                            }
                            if let (data, resp) = try? await URLSession.shared.data(from: url),
                               let http = resp as? HTTPURLResponse, http.statusCode == 200,
                               data.count > 1024 {
                                return data
                            }
                        }
                    }
                }
            }
        }

        // Fallback for PC / RPG Maker / Ren'Py / indie / console games via Steam Store Search
        for rawCandidate in candidates {
            let clean = cleanGameTitle(rawCandidate)
                .replacingOccurrences(of: " - ", with: " ")
                .replacingOccurrences(of: ":", with: " ")
                .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty,
                  let escTerm = clean.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
                  let searchURL = URL(string: "https://store.steampowered.com/api/storesearch/?term=\(escTerm)&l=english&cc=us") else {
                continue
            }
            if let (jsonData, resp) = try? await URLSession.shared.data(from: searchURL),
               let http = resp as? HTTPURLResponse, http.statusCode == 200,
               let root = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
               let items = root["items"] as? [[String: Any]],
               let first = items.first {
                var imageCandidates: [String] = []
                if let appId = first["id"] as? Int {
                    imageCandidates.append("https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/\(appId)/library_600x900.jpg")
                }
                if let tiny = first["tiny_image"] as? String {
                    imageCandidates.append(tiny)
                }
                for imgURLStr in imageCandidates {
                    if let imgURL = URL(string: imgURLStr),
                       let (imgData, imgResp) = try? await URLSession.shared.data(from: imgURL),
                       let imgHttp = imgResp as? HTTPURLResponse, imgHttp.statusCode == 200,
                       imgData.count > 1024 {
                        return imgData
                    }
                }
            }
        }

        return nil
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
        if engine == .gamecube {
            return ["Nintendo - GameCube"]
        }
        if engine == .wii {
            return ["Nintendo - Wii"]
        }
        if engine == .n64 {
            return ["Nintendo - Nintendo 64"]
        }
        if engine == .psp {
            return ["Sony - PlayStation Portable"]
        }
        if engine == .ps2 {
            return ["Sony - PlayStation 2"]
        }
        if engine == .dreamcast {
            return ["Sega - Dreamcast"]
        }
        if engine == .n3ds {
            return ["Nintendo - Nintendo 3DS"]
        }
        if engine == .saturn {
            return ["Sega - Saturn"]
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
        if engine == .vita {
            return ["Sony - PlayStation Vita"]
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
        case "rvz", "gcm", "ciso", "gcz": return ["Nintendo - GameCube"]
        case "n64", "z64", "v64": return ["Nintendo - Nintendo 64"]
        case "cso": return ["Sony - PlayStation Portable"]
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
        let exts = [".nkit.iso", ".nkit.gcz", ".nkit", ".rvz", ".gcm", ".ciso", ".gcz", ".wbfs", ".iso", ".chd", ".pbp", ".zip", ".7z", ".nes", ".sfc", ".smc", ".gba", ".gbc", ".gb", ".nds", ".n64", ".z64", ".v64"]
        let lower = raw.lowercased()
        for ext in exts where lower.hasSuffix(ext) {
            return String(raw.dropLast(ext.count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return raw
    }

    private static func cleanGameTitle(_ raw: String) -> String {
        var s = raw.replacingOccurrences(of: "_", with: " ")
        // Strip parenthetical / bracket tags like (USA), (Disc 1), [!], [Rev A]
        let patterns = [#"\s*\([^)]*\)"#, #"\s*\[[^\]]*\]"#]
        for p in patterns {
            s = s.replacingOccurrences(of: p, with: "", options: .regularExpression)
        }
        return s
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
