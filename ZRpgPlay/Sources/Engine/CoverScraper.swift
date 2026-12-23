import Foundation

enum CoverScraper {
    /// Attempts to fetch matching boxart from Libretro Thumbnails for PS1 / GBA / SNES / NES games.
    static func fetchBoxart(title: String, engine: GameEngine, romFilename: String? = nil) async -> Data? {
        let cleaned = cleanGameTitle(title)
        guard !cleaned.isEmpty else { return nil }

        let systems = candidateSystems(for: engine, romFilename: romFilename)
        guard !systems.isEmpty else { return nil }

        let regions = ["", " (USA)", " (Europe)", " (Japan)", " (World)"]
        let encodedTitle = cleaned
            .replacingOccurrences(of: "&", with: "_")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")

        for sys in systems {
            for region in regions {
                let name = "\(encodedTitle)\(region).png"
                guard let escSys = sys.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
                      let escName = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
                      let url = URL(string: "https://thumbnails.libretro.com/\(escSys)/Named_Boxarts/\(escName)") else {
                    continue
                }
                if let (data, resp) = try? await URLSession.shared.data(from: url),
                   let http = resp as? HTTPURLResponse, http.statusCode == 200,
                   data.count > 1024 {
                    return data
                }
            }
        }
        return nil
    }

    private static func candidateSystems(for engine: GameEngine, romFilename: String?) -> [String] {
        if engine == .psx {
            return ["Sony - PlayStation"]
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

    private static func cleanGameTitle(_ raw: String) -> String {
        var s = raw
        // Strip parenthetical / bracket tags like (USA), (Disc 1), [!], [Rev A]
        let patterns = [#"\s*\([^)]*\)"#, #"\s*\[[^\]]*\]"#]
        for p in patterns {
            s = s.replacingOccurrences(of: p, with: "", options: .regularExpression)
        }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
