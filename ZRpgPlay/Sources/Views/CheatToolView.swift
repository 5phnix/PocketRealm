import SwiftUI

struct SavedCheat: Codable, Identifiable, Equatable, Sendable {
    var id: UUID = UUID()
    var name: String
    var script: String
    var gameId: UUID? = nil
    var gameTitle: String? = nil
}

struct CheatCatalogItem: Codable, Identifiable, Sendable {
    let id: Int
    let name: String
    var category: ItemCategory = .items

    var uid: String { "\(category.rawValue)-\(id)" }

    enum CodingKeys: String, CodingKey {
        case id, name
    }
}

struct CheatActorInfo: Identifiable, Sendable {
    let id: Int
    let name: String
    let level: Int
    let hp: Int
    let mhp: Int
    let mp: Int
    let mmp: Int
}

struct CheatSystemEntry: Identifiable, Sendable {
    let id: Int
    let name: String
    let isSwitch: Bool
    var boolValue: Bool = false
    var intValue: Int = 0
    var uid: String { "\(isSwitch ? "sw" : "var")-\(id)" }
}

enum ItemCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case items = "Items"
    case weapons = "Weapons"
    case armors = "Armors"

    var id: String { rawValue }

    var singularTag: String {
        switch self {
        case .items: return "Item"
        case .weapons: return "Weapon"
        case .armors: return "Armor"
        }
    }

    var dataArrayName: String {
        switch self {
        case .items: return "$dataItems"
        case .weapons: return "$dataWeapons"
        case .armors: return "$dataArmors"
        }
    }

    var rubyArrayName: String {
        switch self {
        case .items: return "$data_items"
        case .weapons: return "$data_weapons"
        case .armors: return "$data_armors"
        }
    }
}

enum ItemFilter: String, CaseIterable, Identifiable, Sendable {
    case all = "All"
    case items = "Items"
    case weapons = "Weapons"
    case armors = "Armors"

    var id: String { rawValue }

    var category: ItemCategory? {
        switch self {
        case .all: return nil
        case .items: return .items
        case .weapons: return .weapons
        case .armors: return .armors
        }
    }
}

@MainActor
final class MKXPZCheatSession: ObservableObject {
    static let shared = MKXPZCheatSession()
    @Published var godModeEnabled = false
    @Published var catalogItems: [CheatCatalogItem] = []
    @Published var isLoadingCatalog = false
    @Published var catalogStatusMessage: String? = nil
    private var godTimer: Timer?
    private var cachedGameId: UUID?
    private var catalogCache: [ItemCategory: [CheatCatalogItem]] = [:]
    private var loadRequestID = UUID()

    private init() {}

    func catalog(for category: ItemCategory, gameId: UUID?) -> [CheatCatalogItem]? {
        guard cachedGameId == gameId else { return nil }
        return catalogCache[category]
    }

    func allCachedItems(gameId: UUID?) -> [CheatCatalogItem]? {
        guard cachedGameId == gameId, !catalogCache.isEmpty else { return nil }
        let all = (catalogCache[.items] ?? [])
            + (catalogCache[.weapons] ?? [])
            + (catalogCache[.armors] ?? [])
        return all.isEmpty ? nil : all
    }

    func storeCatalog(_ map: [ItemCategory: [CheatCatalogItem]], gameId: UUID?) {
        let total = (map[.items]?.count ?? 0) + (map[.weapons]?.count ?? 0) + (map[.armors]?.count ?? 0)
        guard total > 0 else { return }
        cachedGameId = gameId
        catalogCache = map
        catalogItems = (map[.items] ?? []) + (map[.weapons] ?? []) + (map[.armors] ?? [])
    }

    func loadCatalog(gameId: UUID?, gameTitle: String?, gameRootURL: URL?, forceRefresh: Bool = false) {
        if !forceRefresh, let cached = allCachedItems(gameId: gameId) {
            catalogItems = cached
            isLoadingCatalog = false
            catalogStatusMessage = "\(cached.count) items ready"
            return
        }
        let reqID = UUID()
        loadRequestID = reqID
        isLoadingCatalog = true
        catalogStatusMessage = "Loading items..."

        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            guard let self, self.loadRequestID == reqID, self.isLoadingCatalog else { return }
            self.isLoadingCatalog = false
            self.catalogStatusMessage = "ERR: Timed out reading game data"
        }

        if let root = gameRootURL {
            EngineLogger.shared.log("[Cheats] Loading catalog for \(gameTitle ?? "game") from \(root.lastPathComponent)")
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let parsed = RPGMakerDataParser.loadCatalog(from: root)
                let all = (parsed[.items] ?? []) + (parsed[.weapons] ?? []) + (parsed[.armors] ?? [])
                EngineLogger.shared.log("[Cheats] Offline parser found \(all.count) items (I:\(parsed[.items]?.count ?? 0) W:\(parsed[.weapons]?.count ?? 0) A:\(parsed[.armors]?.count ?? 0))")
                DispatchQueue.main.async {
                    guard let self, self.loadRequestID == reqID else { return }
                    if !all.isEmpty {
                        self.storeCatalog(parsed, gameId: gameId)
                        self.isLoadingCatalog = false
                        self.catalogStatusMessage = "\(all.count) items ready"
                    } else {
                        self.loadViaRuby(gameId: gameId, reqID: reqID)
                    }
                }
            }
            return
        }
        EngineLogger.shared.log("[Cheats] gameRootURL is nil; using Ruby catalog fallback")
        loadViaRuby(gameId: gameId, reqID: reqID)
    }

    private func loadViaRuby(gameId: UUID?, reqID: UUID) {
        let rb = """
        di = defined?($data_items) ? $data_items : nil
        dw = defined?($data_weapons) ? $data_weapons : nil
        da = defined?($data_armors) ? $data_armors : nil
        raise 'Game data not loaded yet — start or load a save first' unless di || dw || da
        out = []
        [['I', di], ['W', dw], ['A', da]].each do |tag, arr|
          next unless arr && arr.respond_to?(:each_with_index)
          arr.each_with_index do |x, idx|
            next if idx == 0 || !x || !x.respond_to?(:name) || !x.name
            n = x.name.to_s.dup
            n = n.force_encoding('UTF-8').scrub('?') if n.respond_to?(:scrub)
            n = n.tr("\\r\\n\\t", " ").strip
            next if n.empty?
            item_id = (x.respond_to?(:id) && x.id) ? x.id : idx
            out << "#{tag}\\t#{item_id}\\t#{n}"
          end
        end
        out.join("\\n")
        """
        NativeEngineBridge.evalMKXPZRuby(rb) { [weak self] result, isErr in
            DispatchQueue.main.async {
                guard let self, self.loadRequestID == reqID else { return }
                self.isLoadingCatalog = false
                if isErr {
                    self.catalogItems = []
                    self.catalogStatusMessage = "ERR: \(result)"
                    return
                }
                var grouped: [ItemCategory: [CheatCatalogItem]] = [.items: [], .weapons: [], .armors: []]
                for line in result.split(separator: "\n") {
                    let parts = line.split(separator: "\t", maxSplits: 2)
                    guard parts.count == 3, let id = Int(parts[1]) else { continue }
                    let cat: ItemCategory
                    switch parts[0] {
                    case "I": cat = .items
                    case "W": cat = .weapons
                    case "A": cat = .armors
                    default: continue
                    }
                    grouped[cat, default: []].append(CheatCatalogItem(id: id, name: String(parts[2]), category: cat))
                }
                self.storeCatalog(grouped, gameId: gameId)
                let all = (grouped[.items] ?? []) + (grouped[.weapons] ?? []) + (grouped[.armors] ?? [])
                self.catalogItems = all
                self.catalogStatusMessage = all.isEmpty ? "No items found (open after loading save)" : "\(all.count) items ready"
            }
        }
    }

    func clearCache() {
        cachedGameId = nil
        catalogCache.removeAll()
    }

    func setGodMode(_ on: Bool) {
        godModeEnabled = on
        godTimer?.invalidate()
        godTimer = nil
        if on {
            let timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
                NativeEngineBridge.evalMKXPZRuby("$game_party.members.each { |a| a.hp = a.mhp; a.mp = a.mmp } if $game_party") { _, _ in }
            }
            timer.tolerance = 0.1
            godTimer = timer
        }
    }
}

struct CheatToolView: View {
    @ObservedObject var webController: GameWebController
    var gameId: UUID? = nil
    var gameTitle: String? = nil
    var gameRootURL: URL? = nil
    var isMKXPZ: Bool = false
    var onClose: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var noClipEnabled = false
    @State private var godModeEnabled = false
    @ObservedObject private var mkxpzCheats = MKXPZCheatSession.shared
    @State private var statusMessage = "Ready"
    @State private var goldInput: String = ""
    @State private var switchIDInput: String = "1"
    @State private var variableIDInput: String = "1"
    @State private var variableValueInput: String = "0"
    @State private var customJSInput: String = ""
    @State private var customNameInput: String = ""
    @State private var savedCheats: [SavedCheat] = []
    @State private var savedSearch: String = ""
    @State private var showAllGameCheats: Bool = false
    @State private var showFavoritesImporter: Bool = false
    @State private var showMoreTools: Bool = false

    // Spotlight Item / Weapon / Armor Giver state
    @State private var selectedFilter: ItemFilter = .all
    @State private var catalogItems: [CheatCatalogItem] = []
    @State private var itemSearch: String = ""
    @State private var itemQty: Int = 1
    @State private var isLoadingCatalog = false
    @State private var loadRequestID = UUID()
    @State private var partyActors: [CheatActorInfo] = []
    @State private var systemEntries: [CheatSystemEntry] = []
    @State private var systemSearch: String = ""
    @State private var sortItemsAlphabetically = false

    private static let successFeedback = UINotificationFeedbackGenerator()

    private let savedCheatsKey = "zrpg.savedCheats.v1"

    private var filteredSavedCheats: [SavedCheat] {
        let scoped = (showAllGameCheats || gameId == nil)
            ? savedCheats
            : savedCheats.filter { $0.gameId == nil || $0.gameId == gameId }
        let q = savedSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return scoped }
        return scoped.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.script.localizedCaseInsensitiveContains(q)
        }
    }

    private var activeCatalogItems: [CheatCatalogItem] {
        isMKXPZ ? mkxpzCheats.catalogItems : catalogItems
    }

    private var activeIsLoadingCatalog: Bool {
        isMKXPZ ? mkxpzCheats.isLoadingCatalog : isLoadingCatalog
    }

    private var activeStatusMessage: String {
        if isMKXPZ, let s = mkxpzCheats.catalogStatusMessage, statusMessage == "Ready" || statusMessage == "Loading items..." {
            return s
        }
        return statusMessage
    }

    private var filteredItems: [CheatCatalogItem] {
        let source = activeCatalogItems
        let catFiltered = selectedFilter.category.map { cat in
            source.filter { $0.category == cat }
        } ?? source
        let q = itemSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        let matched = q.isEmpty ? catFiltered : catFiltered.filter {
            $0.name.localizedCaseInsensitiveContains(q) || String($0.id) == q
        }
        if sortItemsAlphabetically {
            return matched.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        return matched
    }

    private var activeGiveAllCategory: ItemCategory {
        selectedFilter.category ?? .items
    }

    private var trimmedCustomScript: String {
        customJSInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Header: Search Bar + Quick Cheat Chips
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.5))
                                .accessibilityHidden(true)
                            TextField("Search items, weapons, armors or #id...", text: $itemSearch)
                                .accessibilityLabel("Search items, weapons, or armors")
                                .accessibilityHint("Filters catalog items by name or numeric ID")
                                .font(.subheadline)
                                .autocorrectionDisabled()
                                .submitLabel(.search)
                            if !itemSearch.isEmpty {
                                Button {
                                    itemSearch = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.caption)
                                        .foregroundStyle(.white.opacity(0.5))
                                        .contentShape(Circle())
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.92))
                                .accessibilityLabel("Clear item search")
                                .accessibilityHint("Clears the item search query")
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))

                        Button {
                            loadCatalog(forceRefresh: true)
                        } label: {
                            if activeIsLoadingCatalog {
                                ProgressView()
                                    .tint(.black)
                                    .scaleEffect(0.75)
                                    .frame(width: 24, height: 18)
                                    .accessibilityHidden(true)
                            } else {
                                Image(systemName: "arrow.clockwise")
                                    .font(.subheadline.weight(.bold))
                                    .frame(width: 24, height: 18)
                            }
                        }
                        .disabled(activeIsLoadingCatalog)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .background(Color.cyan, in: RoundedRectangle(cornerRadius: 12))
                        .contentShape(RoundedRectangle(cornerRadius: 12))
                        .foregroundStyle(.black)
                        .buttonStyle(TactilePressStyle(scale: 0.92))
                        .accessibilityLabel(activeIsLoadingCatalog ? "Loading catalog" : "Reload item catalog")
                        .accessibilityHint("Refreshes items, weapons, and armors from the running game")
                    }

                    // Horizontal Quick-Cheat Chips
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            quickChip("Full Heal", icon: "heart.fill", tint: .pink) {
                                runAction(
                                    js: "$gameParty && $gameParty.members().forEach(a => a.recoverAll()); return 'Party fully healed';",
                                    ruby: "raise 'Not ready' unless $game_party; $game_party.members.each { |a| a.recover_all }; 'Party fully healed'"
                                )
                            }

                            let godOn = isMKXPZ ? mkxpzCheats.godModeEnabled : godModeEnabled
                            quickChip(godOn ? "God: ON" : "God: OFF", icon: "shield.fill", tint: godOn ? .green : .gray, active: godOn, hint: "Keeps party HP and MP full continuously") {
                                let next = !godOn
                                if isMKXPZ {
                                    mkxpzCheats.setGodMode(next)
                                    statusMessage = "God Mode: \(next ? "ON" : "OFF")"
                                } else {
                                    godModeEnabled = next
                                    run("""
                                    if (window.__zrpgGodTimer) { clearInterval(window.__zrpgGodTimer); window.__zrpgGodTimer = null; }
                                    if (\(next)) {
                                      window.__zrpgGodTimer = setInterval(function(){
                                        if (window.$gameParty) { $gameParty.members().forEach(function(a){ a.setHp(a.mhp); a.setMp(a.mmp); }); }
                                      }, 400);
                                    }
                                    return 'God Mode: \(next ? "ON" : "OFF")';
                                    """)
                                }
                            }

                            quickChip(noClipEnabled ? "No-Clip: ON" : "No-Clip", icon: "figure.walk", tint: noClipEnabled ? .cyan : .gray, active: noClipEnabled, hint: "Lets the player walk through walls and obstacles") {
                                noClipEnabled.toggle()
                                let on = noClipEnabled
                                runAction(
                                    js: "if (window.$gamePlayer) { $gamePlayer.setThrough(\(on)); return 'No-Clip: \(on ? "ON" : "OFF")'; } return 'ERR: Not on map';",
                                    ruby: "raise 'Not on map' unless $game_player; $game_player.through = \(on ? "true" : "false"); 'No-Clip: \(on ? "ON" : "OFF")'"
                                )
                            }

                            quickChip("+100K Gold", icon: "dollarsign.circle.fill", tint: .yellow) {
                                runAction(
                                    js: "if (window.$gameParty) { $gameParty.gainGold(100000); return 'Gold: ' + $gameParty.gold(); } return 'ERR: Start a game first';",
                                    ruby: "raise 'Start a game first' unless $game_party; $game_party.gain_gold(100000); \"Gold: #{$game_party.gold}\""
                                )
                            }

                            quickChip("Lv 99", icon: "arrow.up.circle.fill", tint: .orange) {
                                runAction(
                                    js: "$gameParty && $gameParty.members().forEach(a => { a.changeLevel(99, false); a.recoverAll(); }); return 'Party set to Lv 99';",
                                    ruby: "raise 'Not ready' unless $game_party; $game_party.members.each { |a| a.change_level(99, false) if a.respond_to?(:change_level); a.recover_all }; 'Party set to Lv 99'"
                                )
                            }

                            quickChip("+100 Stats", icon: "flame.fill", tint: .red) {
                                runAction(
                                    js: "$gameParty && $gameParty.members().forEach(a => { for (let p = 0; p < 8; p++) a.addParam(p, 100); a.recoverAll(); }); return 'Party stats +100';",
                                    ruby: "raise 'Not ready' unless $game_party; $game_party.members.each { |a| (0..7).each { |p| a.add_param(p, 100) if a.respond_to?(:add_param) }; a.recover_all }; 'Party stats +100'"
                                )
                            }

                            quickChip("TP Max", icon: "bolt.circle.fill", tint: .cyan) {
                                runAction(
                                    js: "$gameParty && $gameParty.members().forEach(a => a.setTp(100)); return 'All party members TP set to 100';",
                                    ruby: "raise 'Not ready' unless $game_party; $game_party.members.each { |a| a.tp = 100 if a.respond_to?(:tp=) }; 'All party members TP set to 100'"
                                )
                            }

                            if isMKXPZ {
                                quickChip("Give All \(activeGiveAllCategory.rawValue) +\(itemQty)", icon: "bag.fill.badge.plus", tint: .green) {
                                    let cat = activeGiveAllCategory
                                    let rArr = cat.rubyArrayName
                                    run("raise 'Not ready' unless $game_party && \(rArr); count = 0; \(rArr).compact.each { |x| next unless x.respond_to?(:name) && x.name && !x.name.strip.empty?; $game_party.gain_item(x, \(itemQty)); count += 1 }; \"Gave \(itemQty)x of \\#{count} \(cat.rawValue.lowercased())\"")
                                }
                            }

                            quickChip("All Switches", icon: "switch.2", tint: .purple, hint: "Turns ON every game switch") {
                                runAction(
                                    js: "if ($dataSystem && $gameSwitches) { for (let i = 1; i < $dataSystem.switches.length; i++) $gameSwitches.setValue(i, true); return 'Enabled ' + ($dataSystem.switches.length - 1) + ' switches'; } return 'ERR: Not loaded';",
                                    ruby: "raise 'Not loaded' unless $data_system && $game_switches; (1...$data_system.switches.size).each { |i| $game_switches[i] = true }; \"Enabled #{$data_system.switches.size - 1} switches\""
                                )
                            }

                            quickChip("Save Menu", icon: "square.and.arrow.down.fill", tint: .cyan, hint: "Opens the in-game save screen") {
                                runAction(
                                    js: "if (window.SceneManager && window.Scene_Save) { SceneManager.push(Scene_Save); return 'Opened Save menu'; } return 'ERR: Load a save first';",
                                    ruby: "raise 'Unavailable' unless defined?(SceneManager) && defined?(Scene_Save); SceneManager.call(Scene_Save); 'Opened Save menu'"
                                )
                                if let onClose { onClose() } else { dismiss() }
                            }

                            quickChip("Load Menu", icon: "folder.fill", tint: .indigo, hint: "Opens the in-game load screen") {
                                runAction(
                                    js: "if (window.SceneManager && window.Scene_Load) { SceneManager.push(Scene_Load); return 'Opened Load menu'; } return 'ERR: Unavailable';",
                                    ruby: "raise 'Unavailable' unless defined?(SceneManager) && defined?(Scene_Load); SceneManager.call(Scene_Load); 'Opened Load menu'"
                                )
                                if let onClose { onClose() } else { dismiss() }
                            }

                            if isMKXPZ {
                                quickChip("Title Screen", icon: "arrow.counterclockwise", tint: .yellow, hint: "Returns immediately to the game's title screen") {
                                    run("raise 'Unavailable' unless defined?(SceneManager) && defined?(Scene_Title); SceneManager.goto(Scene_Title); 'Returned to Title'")
                                    if let onClose { onClose() } else { dismiss() }
                                }
                            }
                        }
                    }

                    // Filter & Quantity Bar
                    HStack(spacing: 6) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(ItemFilter.allCases) { filter in
                                    let active = selectedFilter == filter
                                    let count: Int? = {
                                        guard !activeCatalogItems.isEmpty else { return nil }
                                        if let cat = filter.category {
                                            return activeCatalogItems.filter { $0.category == cat }.count
                                        }
                                        return activeCatalogItems.count
                                    }()
                                    Button {
                                        selectedFilter = filter
                                    } label: {
                                        Text(count.map { "\(filter.rawValue) (\($0))" } ?? filter.rawValue)
                                            .font(.caption.weight(.bold))
                                            .lineLimit(1)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(active ? Color.cyan : Color.white.opacity(0.08), in: Capsule())
                                            .contentShape(Capsule())
                                            .foregroundStyle(active ? .black : .white.opacity(0.75))
                                    }
                                    .buttonStyle(TactilePressStyle(scale: 0.94))
                                    .accessibilityAddTraits(active ? .isSelected : [])
                                    .accessibilityHint("Filters catalog to \(filter.rawValue)")
                                }
                            }
                        }

                        HStack(spacing: 4) {
                            ForEach([1, 5, 10, 99], id: \.self) { q in
                                Button {
                                    itemQty = q
                                } label: {
                                    Text("×\(q)")
                                        .font(.caption2.weight(.bold))
                                        .lineLimit(1)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 5)
                                        .background(itemQty == q ? Color.white : Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
                                        .contentShape(RoundedRectangle(cornerRadius: 8))
                                        .foregroundStyle(itemQty == q ? .black : .white)
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.92))
                                .accessibilityLabel("Quantity \(q)")
                                .accessibilityAddTraits(itemQty == q ? .isSelected : [])
                                .accessibilityHint("Sets item grant quantity to \(q)")
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 10)
                .background(Color(red: 0.08, green: 0.08, blue: 0.11))

                // Main Scrollable Content: Full-Width Readable Items + Collapsible More Tools
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 10) {
                        if filteredItems.isEmpty {
                            VStack(spacing: 8) {
                                Text(activeCatalogItems.isEmpty
                                     ? "Tap Reload while in-game to list all items, weapons & armors."
                                     : "No items match \"\(itemSearch)\".")
                                    .font(.subheadline)
                                    .lineLimit(3)
                                    .foregroundStyle(.white.opacity(0.65))
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 16)
                                if activeCatalogItems.isEmpty {
                                    Button("Load All Items") {
                                        loadCatalog(forceRefresh: true)
                                    }
                                    .font(.caption.weight(.bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(Color.cyan, in: Capsule())
                                    .contentShape(Capsule())
                                    .foregroundStyle(.black)
                                    .buttonStyle(TactilePressStyle(scale: 0.95))
                                    .accessibilityHint("Loads items, weapons, and armors from the active game")
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                            .padding(.horizontal, 16)
                            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16))
                        } else {
                            HStack {
                                Text("\(filteredItems.count) \(selectedFilter == .all ? "total items" : selectedFilter.rawValue.lowercased())")
                                    .font(.caption2.weight(.semibold))
                                    .lineLimit(1)
                                    .foregroundStyle(.white.opacity(0.55))
                                Spacer()
                                Button {
                                    sortItemsAlphabetically.toggle()
                                } label: {
                                    Label(sortItemsAlphabetically ? "A–Z" : "#ID", systemImage: "arrow.up.arrow.down")
                                        .font(.caption2.weight(.bold))
                                        .lineLimit(1)
                                        .foregroundStyle(sortItemsAlphabetically ? .cyan : .white.opacity(0.75))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.white.opacity(0.08), in: Capsule())
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.92))
                                .accessibilityLabel(sortItemsAlphabetically ? "Sort items by ID" : "Sort items alphabetically")
                                .accessibilityHint("Toggles catalog sorting between numeric ID and A to Z")
                            }
                            .padding(.horizontal, 4)

                            LazyVStack(spacing: 8) {
                                ForEach(filteredItems, id: \.uid) { item in
                                    HStack(spacing: 12) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.name)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(.white)
                                                .fixedSize(horizontal: false, vertical: true)
                                            Text("\(item.category.singularTag) • #\(item.id)")
                                                .font(.caption2.monospaced())
                                                .lineLimit(1)
                                                .foregroundStyle(.white.opacity(0.5))
                                        }
                                        Spacer(minLength: 8)
                                        Button {
                                            let scripts = itemGrantScripts(for: item, qty: itemQty)
                                            let script = isMKXPZ ? scripts.ruby : scripts.js
                                            if savedCheats.contains(where: { $0.script == script && $0.gameId == gameId }) {
                                                statusMessage = "Already pinned: +\(itemQty) \(item.name)"
                                            } else {
                                                savedCheats.append(SavedCheat(name: "+\(itemQty) \(item.name)", script: script, gameId: gameId, gameTitle: gameTitle))
                                                persistSavedCheats()
                                                notifySuccess()
                                                statusMessage = "Pinned +\(itemQty) \(item.name)"
                                            }
                                        } label: {
                                            Image(systemName: "star")
                                                .font(.caption.weight(.bold))
                                                .padding(7)
                                                .background(Color.yellow.opacity(0.16), in: RoundedRectangle(cornerRadius: 9))
                                                .contentShape(RoundedRectangle(cornerRadius: 9))
                                                .foregroundStyle(.yellow)
                                        }
                                        .buttonStyle(TactilePressStyle(scale: 0.92))
                                        .accessibilityLabel("Pin \(item.name) to favorites")
                                        .accessibilityHint("Saves +\(itemQty) \(item.name) to your favorite cheats")
                                        Button("+\(itemQty)") {
                                            let scripts = itemGrantScripts(for: item, qty: itemQty)
                                            runAction(js: scripts.js, ruby: scripts.ruby)
                                        }
                                        .font(.caption.weight(.bold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 7)
                                        .background(Color.green.opacity(0.85), in: RoundedRectangle(cornerRadius: 10))
                                        .contentShape(RoundedRectangle(cornerRadius: 10))
                                        .foregroundStyle(.white)
                                        .buttonStyle(TactilePressStyle(scale: 0.94))
                                        .accessibilityLabel("Add \(itemQty) \(item.name)")
                                        .accessibilityHint("Grants \(itemQty) of \(item.name) to your party")
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 14))
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 0.7))
                                }
                            }
                        }

                        // Collapsible More Tools Drawer (Gold, Speed, Switches, Saved & Custom)
                        VStack(spacing: 12) {
                            Button {
                                withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.82)) {
                                    showMoreTools.toggle()
                                }
                            } label: {
                                HStack {
                                    Label("More Tools (Gold, Party, Switches, Saved)", systemImage: "wrench.and.screwdriver.fill")
                                        .font(.caption.weight(.bold))
                                        .lineLimit(1)
                                        .foregroundStyle(.white.opacity(0.85))
                                    Spacer()
                                    Image(systemName: showMoreTools ? "chevron.up" : "chevron.down")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.white.opacity(0.6))
                                        .accessibilityHidden(true)
                                }
                                .padding(14)
                                .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 0.8))
                                .contentShape(RoundedRectangle(cornerRadius: 14))
                            }
                            .buttonStyle(TactilePressStyle(scale: 0.96))
                            .accessibilityValue(showMoreTools ? "Expanded" : "Collapsed")
                            .accessibilityHint(showMoreTools ? "Double tap to collapse extra cheat tools" : "Double tap to expand gold, party, switches, and saved cheats")

                            if showMoreTools {
                                moreToolsSection
                            }
                        }
                        .padding(.top, 6)
                    }
                    .padding(14)
                }
            }
            .background(Color(red: 0.055, green: 0.055, blue: 0.075).ignoresSafeArea())
            .navigationTitle("Cheats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text(activeStatusMessage)
                        .font(.caption2.monospaced().weight(.semibold))
                        .foregroundStyle(activeStatusMessage.hasPrefix("ERR") ? Color.red : Color.green)
                        .lineLimit(1)
                        .accessibilityAddTraits(.updatesFrequently)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if let onClose { onClose() } else { dismiss() }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.white.opacity(0.7))
                            .contentShape(Circle())
                    }
                    .accessibilityLabel("Close Cheats")
                    .accessibilityHint("Closes Cheat Studio and returns to the game")
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showFavoritesImporter) {
            JSONFileDocumentPicker { url in
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                let imported: [SavedCheat]
                do {
                    let data = try Data(contentsOf: url)
                    imported = try JSONDecoder().decode([SavedCheat].self, from: data)
                } catch {
                    EngineLogger.shared.log("[Cheats] Failed importing favorites: \(error.localizedDescription)")
                    statusMessage = "ERR: Invalid cheats JSON"
                    return
                }
                guard !imported.isEmpty else {
                    statusMessage = "ERR: Invalid cheats JSON"
                    return
                }
                let existingIds = Set(savedCheats.map(\.id))
                let fresh = imported.filter { !existingIds.contains($0.id) }
                savedCheats.append(contentsOf: fresh)
                persistSavedCheats()
                statusMessage = "Imported \(fresh.count) favorite cheat\(fresh.count == 1 ? "" : "s")"
            }
        }
        .onAppear {
            loadSavedCheats()
            loadCatalog()
        }
    }

    private func setSwitchButton(
        title: String,
        targetState: Bool,
        color: Color,
        label: String,
        hint: String
    ) -> some View {
        Button(title) {
            if let id = Int(switchIDInput.trimmingCharacters(in: .whitespacesAndNewlines)), id > 0 {
                runAction(
                    js: "if (window.$gameSwitches) { $gameSwitches.setValue(\(id), \(targetState)); return 'Switch \(id) = \(title)'; } return 'ERR: Not ready';",
                    ruby: "raise 'Not ready' unless $game_switches; $game_switches[\(id)] = \(targetState); 'Switch \(id) = \(title)'"
                )
            } else {
                statusMessage = "ERR: Enter a valid switch ID"
            }
        }
        .font(.caption.weight(.bold))
        .lineLimit(1)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(color.opacity(0.7), in: RoundedRectangle(cornerRadius: 10))
        .contentShape(RoundedRectangle(cornerRadius: 10))
        .foregroundStyle(.white)
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }

    private func actorActionPill(
        _ title: String,
        color: Color,
        label: String,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(title, action: action)
            .font(.caption2.weight(.bold))
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(color.opacity(0.25), in: Capsule())
            .contentShape(Capsule())
            .foregroundStyle(color)
            .accessibilityLabel(label)
            .accessibilityHint(hint)
    }

    @ViewBuilder
    private var moreToolsSection: some View {
        // Gold Editor
        card(title: "Gold") {
            HStack(spacing: 8) {
                ForEach([1000, 10000, 100000], id: \.self) { amt in
                    Button {
                        runAction(
                            js: "if (window.$gameParty) { $gameParty.gainGold(\(amt)); return 'Gold: ' + $gameParty.gold(); } return 'ERR: Start a game first';",
                            ruby: "raise 'Start a game first' unless $game_party; $game_party.gain_gold(\(amt)); \"Gold: #{$game_party.gold}\""
                        )
                    } label: {
                        Text("+\(amt / 1000)K")
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color.yellow, in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.95))
                    .accessibilityLabel("Add \(amt) gold")
                    .accessibilityHint("Grants \(amt) gold to your party")
                }
            }

            HStack(spacing: 8) {
                TextField("Exact gold amount", text: $goldInput)
                    .accessibilityLabel("Exact gold amount")
                    .accessibilityHint("Enter the exact gold amount to set")
                    .keyboardType(.numberPad)
                    .submitLabel(.done)
                    .padding(10)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                Button("Set") {
                    if let raw = Int(goldInput.trimmingCharacters(in: .whitespacesAndNewlines)) {
                        let val = max(0, raw)
                        runAction(
                            js: "if (window.$gameParty) { $gameParty._gold = \(val); return 'Gold set to \(val)'; } return 'ERR: Start a game first';",
                            ruby: "raise 'Start a game first' unless $game_party; $game_party.gain_gold(\(val) - $game_party.gold); \"Gold set to #{$game_party.gold}\""
                        )
                    } else {
                        statusMessage = "ERR: Enter a valid gold amount"
                    }
                }
                .font(.subheadline.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
                .contentShape(RoundedRectangle(cornerRadius: 10))
                .foregroundStyle(.black)
                .accessibilityLabel("Set exact gold amount")
                .accessibilityHint("Sets party gold to the entered amount")
            }
        }

        // Move Speed
        card(title: "Player Move Speed") {
            HStack(spacing: 10) {
                ForEach([(4, "Normal"), (5, "Fast"), (6, "Turbo")], id: \.0) { speed, title in
                    Button {
                        runAction(
                            js: "if (window.$gamePlayer) { $gamePlayer.setMoveSpeed(\(speed)); return 'Move speed: \(title)'; } return 'ERR: Not on map';",
                            ruby: "raise 'Not on map' unless $game_player; $game_player.move_speed = \(speed) if $game_player.respond_to?(:move_speed=); 'Move speed: \(title)'"
                        )
                    } label: {
                        Text(title)
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .accessibilityLabel("Set move speed to \(title)")
                    .accessibilityHint("Changes player walking speed to \(title)")
                }
            }
            HStack(spacing: 10) {
                Button {
                    runAction(
                        js: "if (window.$gameSystem) { $gameSystem.enableSave(); $gameSystem.enableMenu(); return 'Save & Menu unlocked!'; } return 'ERR: Load a save first';",
                        ruby: "raise 'Load a save first' unless $game_system; $game_system.save_disabled = false if $game_system.respond_to?(:save_disabled=); $game_system.menu_disabled = false if $game_system.respond_to?(:menu_disabled=); 'Save & Menu unlocked!'"
                    )
                } label: {
                    Text("Unlock Save & Menu")
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundStyle(.cyan)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(Color.cyan.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))
                        .contentShape(RoundedRectangle(cornerRadius: 10))
                }
                .accessibilityHint("Re-enables saving and opening the game menu")
                Button {
                    runAction(
                        js: "if (window.$gameSystem) { $gameSystem.disableEncounter(); return 'Random encounters disabled'; } return 'ERR: Load a save first';",
                        ruby: "raise 'Load a save first' unless $game_system; $game_system.encounter_disabled = true if $game_system.respond_to?(:encounter_disabled=); 'Random encounters disabled'"
                    )
                } label: {
                    Text("No Encounters")
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(Color.orange.opacity(0.16), in: RoundedRectangle(cornerRadius: 10))
                        .contentShape(RoundedRectangle(cornerRadius: 10))
                }
                .accessibilityHint("Disables random enemy encounters")
            }
        }

        // Party Member / Actor Editor
        card(title: "Party Members") {
            HStack {
                Text(partyActors.isEmpty ? "Load active party to edit individual actors" : "\(partyActors.count) party member\(partyActors.count == 1 ? "" : "s")")
                    .font(.caption2)
                    .lineLimit(1)
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                if !partyActors.isEmpty {
                    Button("Heal All") {
                        runAction(
                            js: "if (window.$gameParty) { $gameParty.members().forEach(function(a){ a.recoverAll(); }); return 'Healed entire party!'; } return 'ERR: Unavailable';",
                            ruby: "raise 'Unavailable' unless $game_party; $game_party.members.each(&:recover_all); 'Healed entire party!'"
                        )
                    }
                    .font(.caption2.weight(.bold))
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.green.opacity(0.25), in: Capsule())
                    .contentShape(Capsule())
                    .foregroundStyle(.green)
                    .accessibilityHint("Recovers HP and MP for every party member")
                }
                Button("Load Party") { loadPartyActors() }
                    .font(.caption2.weight(.bold))
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.cyan, in: Capsule())
                    .contentShape(Capsule())
                    .foregroundStyle(.black)
                    .buttonStyle(TactilePressStyle(scale: 0.94))
                    .accessibilityHint("Reads active party members from the running game")
            }
            ForEach(partyActors) { actor in
                let safeActorName = sanitizeScriptLabel(actor.name)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(actor.name)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer()
                        Text("Lv \(actor.level) • HP \(actor.hp)/\(actor.mhp)")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .accessibilityElement(children: .combine)
                    HStack(spacing: 8) {
                        actorActionPill("Heal", color: .pink, label: "Heal \(actor.name)", hint: "Restores full HP and MP for \(actor.name)") {
                            runAction(
                                js: "var a = $gameActors && $gameActors.actor(\(actor.id)); if (a) { a.recoverAll(); return 'Healed \(safeActorName)'; } return 'ERR: Unavailable';",
                                ruby: "a = $game_actors && $game_actors[\(actor.id)]; raise 'Unavailable' unless a; a.recover_all; 'Healed \(safeActorName)'"
                            )
                        }

                        actorActionPill("+10 Lv", color: .orange, label: "Increase \(actor.name) level by 10", hint: "Adds 10 levels to \(actor.name)") {
                            runAction(
                                js: "var a = $gameActors && $gameActors.actor(\(actor.id)); if (a) { a.changeLevel(a.level + 10, false); a.recoverAll(); return '\(safeActorName) Lv ' + a.level; } return 'ERR: Unavailable';",
                                ruby: "a = $game_actors && $game_actors[\(actor.id)]; raise 'Unavailable' unless a; a.change_level(a.level + 10, false) if a.respond_to?(:change_level); a.recover_all; \"\(safeActorName) Lv #{a.level}\""
                            )
                        }

                        actorActionPill("+50 Stats", color: .red, label: "Increase \(actor.name) stats by 50", hint: "Adds 50 to all base stats of \(actor.name)") {
                            runAction(
                                js: "var a = $gameActors && $gameActors.actor(\(actor.id)); if (a) { for (var p = 0; p < 8; p++) a.addParam(p, 50); a.recoverAll(); return '\(safeActorName) stats +50'; } return 'ERR: Unavailable';",
                                ruby: "a = $game_actors && $game_actors[\(actor.id)]; raise 'Unavailable' unless a; (0..7).each { |p| a.add_param(p, 50) if a.respond_to?(:add_param) }; a.recover_all; '\(safeActorName) stats +50'"
                            )
                        }
                    }
                }
                .padding(10)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
            }
        }

        // Switches & Variables
        card(title: "Switches & Variables") {
            HStack {
                Text(systemEntries.isEmpty ? "Load named switches & variables" : "\(systemEntries.count) named entries")
                    .font(.caption2)
                    .lineLimit(1)
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                Button("Load Names") { loadSystemEntries() }
                    .font(.caption2.weight(.bold))
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.cyan, in: Capsule())
                    .contentShape(Capsule())
                    .foregroundStyle(.black)
                    .accessibilityHint("Loads named switches and variables from the active game")
            }
            if !systemEntries.isEmpty {
                TextField("Filter switch or variable name...", text: $systemSearch)
                    .accessibilityLabel("Filter switch or variable name")
                    .accessibilityHint("Filters loaded switches and variables by name or ID")
                    .font(.caption)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .padding(8)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
                let matchedSys = systemEntries.filter {
                    let q = systemSearch.trimmingCharacters(in: .whitespacesAndNewlines)
                    return q.isEmpty || $0.name.localizedCaseInsensitiveContains(q) || String($0.id) == q
                }
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(matchedSys.prefix(80), id: \.uid) { entry in
                            HStack(spacing: 8) {
                                Text("\(entry.isSwitch ? "SW" : "VAR") #\(entry.id) \(entry.name)")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                Spacer()
                                if entry.isSwitch {
                                    Button(entry.boolValue ? "ON" : "OFF") {
                                        let next = !entry.boolValue
                                        runAction(
                                            js: "if (window.$gameSwitches) { $gameSwitches.setValue(\(entry.id), \(next)); return 'Switch \(entry.id) = \(next ? "ON" : "OFF")'; } return 'ERR: Not ready';",
                                            ruby: "raise 'Not ready' unless $game_switches; $game_switches[\(entry.id)] = \(next ? "true" : "false"); 'Switch \(entry.id) = \(next ? "ON" : "OFF")'"
                                        )
                                        if let idx = systemEntries.firstIndex(where: { $0.id == entry.id && $0.isSwitch }) {
                                            systemEntries[idx].boolValue = next
                                        }
                                    }
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, 10).padding(.vertical, 4)
                                    .background(entry.boolValue ? Color.green.opacity(0.75) : Color.red.opacity(0.55), in: Capsule())
                                    .contentShape(Capsule())
                                    .foregroundStyle(.white)
                                    .accessibilityLabel("Switch \(entry.id) \(entry.name) is \(entry.boolValue ? "ON" : "OFF")")
                                    .accessibilityHint("Toggles this game switch between ON and OFF")
                                } else {
                                    Text("\(entry.intValue)")
                                        .font(.caption2.monospaced())
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .foregroundStyle(.cyan)
                                    variableIncrementPill(entry, delta: 10, filled: true)
                                    variableIncrementPill(entry, delta: 100, filled: false)
                                }
                            }
                            .padding(.horizontal, 8).padding(.vertical, 5)
                            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
                .frame(height: 170)
            }
            HStack(spacing: 8) {
                TextField("Switch #", text: $switchIDInput)
                    .accessibilityLabel("Switch ID number")
                    .accessibilityHint("Enter the numeric game switch ID")
                    .keyboardType(.numberPad)
                    .submitLabel(.done)
                    .frame(width: 90)
                    .padding(9)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                setSwitchButton(title: "ON", targetState: true, color: .green, label: "Turn switch ON", hint: "Sets the entered switch ID to ON")
                setSwitchButton(title: "OFF", targetState: false, color: .red, label: "Turn switch OFF", hint: "Sets the entered switch ID to OFF")
            }

            HStack(spacing: 8) {
                TextField("Var #", text: $variableIDInput)
                    .accessibilityLabel("Variable ID number")
                    .accessibilityHint("Enter the numeric game variable ID")
                    .keyboardType(.numberPad)
                    .submitLabel(.next)
                    .frame(width: 80)
                    .padding(9)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                TextField("Value", text: $variableValueInput)
                    .accessibilityLabel("Variable value")
                    .accessibilityHint("Enter the integer value to assign")
                    .keyboardType(.numbersAndPunctuation)
                    .submitLabel(.done)
                    .padding(9)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                Button("Set") {
                    if let id = Int(variableIDInput.trimmingCharacters(in: .whitespacesAndNewlines)), id > 0,
                       let val = Int(variableValueInput.trimmingCharacters(in: .whitespacesAndNewlines)) {
                        runAction(
                            js: "if (window.$gameVariables) { $gameVariables.setValue(\(id), \(val)); return 'Var \(id) = \(val)'; } return 'ERR: Not ready';",
                            ruby: "raise 'Not ready' unless $game_variables; $game_variables[\(id)] = \(val); 'Var \(id) = \(val)'"
                        )
                    } else {
                        statusMessage = "ERR: Enter a valid variable ID and integer"
                    }
                }
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(Color.cyan.opacity(0.8), in: RoundedRectangle(cornerRadius: 10))
                .contentShape(RoundedRectangle(cornerRadius: 10))
                .foregroundStyle(.black)
                .accessibilityLabel("Set variable value")
                .accessibilityHint("Assigns the entered value to the entered variable ID")
            }
        }

        // Saved Favorite Cheats
        if !savedCheats.isEmpty {
            card(title: "Saved Favorite Cheats") {
                HStack {
                    if gameId != nil {
                        Picker("Scope", selection: $showAllGameCheats) {
                            Text("This Game").tag(false)
                            Text("All Games").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel("Favorite cheats scope")
                        .accessibilityHint("Filters saved cheats to this game or all games")
                    }
                    if let favURL = exportFavoritesURL() {
                        ShareLink(item: favURL) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.cyan)
                                .padding(7)
                                .background(Color.cyan.opacity(0.16), in: Circle())
                                .contentShape(Circle())
                        }
                        .accessibilityLabel("Export favorite cheats")
                        .accessibilityHint("Exports saved cheat favorites to JSON")
                    }
                    Button {
                        showFavoritesImporter = true
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.green)
                            .padding(7)
                            .background(Color.green.opacity(0.16), in: Circle())
                            .contentShape(Circle())
                    }
                    .accessibilityLabel("Import favorite cheats")
                    .accessibilityHint("Imports saved cheat favorites from JSON")
                }
                if savedCheats.count > 2 {
                    TextField("Search favorites...", text: $savedSearch)
                        .accessibilityLabel("Search saved favorite cheats")
                        .accessibilityHint("Filters saved favorite cheats by name or script")
                        .font(.caption)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .padding(8)
                        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 9))
                        .foregroundStyle(.white)
                }
                ForEach(filteredSavedCheats) { cheat in
                    HStack(spacing: 8) {
                        Button {
                            run(cheat.script)
                        } label: {
                            HStack {
                                Image(systemName: "star.fill").foregroundStyle(.yellow).accessibilityHidden(true)
                                Text(cheat.name)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Spacer()
                                Text("RUN")
                                    .font(.system(size: 10, weight: .bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.yellow, in: Capsule())
                            }
                            .padding(10)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.95))
                        .accessibilityHint("Runs saved cheat \(cheat.name)")

                        Button {
                            savedCheats.removeAll { $0.id == cheat.id }
                            persistSavedCheats()
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundStyle(.red.opacity(0.85))
                                .padding(8)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.92))
                        .accessibilityLabel("Delete \(cheat.name)")
                        .accessibilityHint("Removes \(cheat.name) from saved favorite cheats")
                    }
                }
            }
        }

        // Custom JS / Ruby Command + Save to Favorites
        card(title: isMKXPZ ? "Custom Ruby Command" : "Custom JS Command") {
            TextField("Favorite label (e.g. Max Potions)", text: $customNameInput)
                .font(.caption)
                .submitLabel(.next)
                .accessibilityLabel("Custom cheat name")
                .accessibilityHint("Enter a name when pinning this custom script")
                .padding(10)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            TextField(isMKXPZ ? "$game_party.gain_item($data_items[1], 5)" : "$gameParty.gainItem($dataItems[1], 5);", text: $customJSInput)
                .accessibilityLabel(isMKXPZ ? "Custom Ruby command" : "Custom JavaScript command")
                .accessibilityHint("Enter a script snippet to run in the active game")
                .font(.caption.monospaced())
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
                .padding(10)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            HStack(spacing: 10) {
                Button {
                    let cmd = trimmedCustomScript
                    guard !cmd.isEmpty else { return }
                    if isMKXPZ {
                        run(cmd)
                    } else if cmd.contains(";") || cmd.contains("\n") || cmd.hasPrefix("return ") {
                        run(cmd)
                    } else {
                        run("return (\(cmd));")
                    }
                } label: {
                    Text("Run")
                        .font(.subheadline.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.purple.opacity(0.75), in: RoundedRectangle(cornerRadius: 12))
                        .contentShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(trimmedCustomScript.isEmpty)
                .opacity(trimmedCustomScript.isEmpty ? 0.5 : 1.0)
                .accessibilityHint("Executes the custom script in the running game")

                Button {
                    let cmd = trimmedCustomScript
                    guard !cmd.isEmpty else { return }
                    let title = customNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
                    savedCheats.append(SavedCheat(name: title.isEmpty ? "Custom Cheat" : title, script: cmd, gameId: gameId, gameTitle: gameTitle))
                    persistSavedCheats()
                    customNameInput = ""
                    statusMessage = "Saved to Favorites!"
                } label: {
                    Label("Pin", systemImage: "star.fill")
                        .font(.subheadline.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundStyle(.black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Color.yellow, in: RoundedRectangle(cornerRadius: 12))
                        .contentShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(trimmedCustomScript.isEmpty)
                .opacity(trimmedCustomScript.isEmpty ? 0.5 : 1.0)
                .accessibilityHint("Saves this custom script to favorites")
            }
        }
    }

    private func loadCatalog(forceRefresh: Bool = false) {
        if isMKXPZ {
            mkxpzCheats.loadCatalog(
                gameId: gameId,
                gameTitle: gameTitle,
                gameRootURL: gameRootURL,
                forceRefresh: forceRefresh
            )
            return
        }
        loadWebAllCatalog()
    }

    private func beginCatalogLoad(timeoutMessage: String) -> UUID {
        let reqID = UUID()
        loadRequestID = reqID
        isLoadingCatalog = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            if self.loadRequestID == reqID && self.isLoadingCatalog {
                self.isLoadingCatalog = false
                self.statusMessage = timeoutMessage
            }
        }
        return reqID
    }

    private func loadWebAllCatalog() {
        let js = """
        var di = (typeof $dataItems !== 'undefined' && $dataItems) ? $dataItems : window.$dataItems;
        var dw = (typeof $dataWeapons !== 'undefined' && $dataWeapons) ? $dataWeapons : window.$dataWeapons;
        var da = (typeof $dataArmors !== 'undefined' && $dataArmors) ? $dataArmors : window.$dataArmors;
        if (!di && !dw && !da) return "ERR: Game data not loaded yet";
        var sets = [['Items', di], ['Weapons', dw], ['Armors', da]];
        var out = [];
        for (var s = 0; s < sets.length; s++) {
          var tag = sets[s][0], arr = sets[s][1];
          if (!arr) continue;
          for (var i = 1; i < arr.length; i++) {
            var obj = arr[i];
            if (obj && obj.name && String(obj.name).trim().length > 0) {
              out.push({ id: i, name: String(obj.name).trim(), cat: tag });
            }
          }
        }
        return JSON.stringify(out);
        """
        let reqID = beginCatalogLoad(timeoutMessage: "ERR: WebView timeout (open Cheats while in-game)")
        webController.evalCheat(js) { result in
            DispatchQueue.main.async {
                guard self.loadRequestID == reqID else { return }
                self.isLoadingCatalog = false
                if result.hasPrefix("ERR:") {
                    self.catalogItems = []
                    self.statusMessage = result
                    return
                }
                struct WebItem: Codable { let id: Int; let name: String; let cat: String }
                guard let data = result.data(using: .utf8),
                      let decoded = try? JSONDecoder().decode([WebItem].self, from: data) else {
                    self.catalogItems = []
                    self.statusMessage = "ERR: Could not parse game items"
                    return
                }
                self.catalogItems = decoded.compactMap { row in
                    guard let cat = ItemCategory(rawValue: row.cat) else { return nil }
                    return CheatCatalogItem(id: row.id, name: row.name, category: cat)
                }
                self.statusMessage = self.catalogItems.isEmpty ? "No items found" : "\(self.catalogItems.count) items ready"
            }
        }
    }

    private func loadPartyActors() {
        if isMKXPZ {
            let rb = """
            raise 'Not in-game' unless $game_party
            $game_party.members.map do |a|
              n = a.name.to_s.dup
              n = n.force_encoding('UTF-8').scrub('?') if n.respond_to?(:scrub)
              n = n.tr("\\r\\n\\t", " ").strip
              "#{a.id}\\t#{n}\\t#{a.level}\\t#{a.hp}\\t#{a.mhp}\\t#{a.mp}\\t#{a.mmp}"
            end.join("\\n")
            """
            NativeEngineBridge.evalMKXPZRuby(rb) { result, isErr in
                DispatchQueue.main.async {
                    if isErr { self.statusMessage = "ERR: \(result)"; return }
                    self.partyActors = result.split(separator: "\n").compactMap { line in
                        let p = line.split(separator: "\t")
                        guard p.count >= 7, let id = Int(p[0]), let lv = Int(p[2]),
                              let hp = Int(p[3]), let mhp = Int(p[4]),
                              let mp = Int(p[5]), let mmp = Int(p[6]) else { return nil }
                        return CheatActorInfo(id: id, name: String(p[1]), level: lv, hp: hp, mhp: mhp, mp: mp, mmp: mmp)
                    }
                    self.statusMessage = "Loaded \(self.partyActors.count) party members"
                }
            }
            return
        }
        let js = """
        if (!window.$gameParty) return "[]";
        return JSON.stringify($gameParty.members().map(function(a) {
          return { id: a.actorId(), name: String(a.name()), lv: a.level, hp: a.hp, mhp: a.mhp, mp: a.mp, mmp: a.mmp };
        }));
        """
        webController.evalCheat(js) { result in
            DispatchQueue.main.async {
                if result.hasPrefix("ERR:") {
                    self.statusMessage = result
                    return
                }
                struct WebActor: Codable { let id: Int; let name: String; let lv: Int; let hp: Int; let mhp: Int; let mp: Int; let mmp: Int }
                guard let data = result.data(using: .utf8),
                      let decoded = try? JSONDecoder().decode([WebActor].self, from: data) else {
                    self.statusMessage = "ERR: Could not parse party members"
                    return
                }
                self.partyActors = decoded.map { CheatActorInfo(id: $0.id, name: $0.name, level: $0.lv, hp: $0.hp, mhp: $0.mhp, mp: $0.mp, mmp: $0.mmp) }
                self.statusMessage = "Loaded \(self.partyActors.count) party members"
            }
        }
    }

    private func loadSystemEntries() {
        if isMKXPZ {
            let rb = """
            raise 'Not ready' unless $data_system && $game_switches && $game_variables
            out = []
            ($data_system.switches || []).each_with_index do |n, i|
              next if i == 0 || !n
              s = n.to_s.dup
              s = s.force_encoding('UTF-8').scrub('?') if s.respond_to?(:scrub)
              s = s.tr("\\r\\n\\t", " ").strip
              out << "S\\t#{i}\\t#{$game_switches[i] ? 1 : 0}\\t#{s}" unless s.empty?
            end
            ($data_system.variables || []).each_with_index do |n, i|
              next if i == 0 || !n
              s = n.to_s.dup
              s = s.force_encoding('UTF-8').scrub('?') if s.respond_to?(:scrub)
              s = s.tr("\\r\\n\\t", " ").strip
              out << "V\\t#{i}\\t#{$game_variables[i].to_i}\\t#{s}" unless s.empty?
            end
            out.join("\\n")
            """
            NativeEngineBridge.evalMKXPZRuby(rb) { result, isErr in
                DispatchQueue.main.async {
                    if isErr { self.statusMessage = "ERR: \(result)"; return }
                    self.systemEntries = result.split(separator: "\n").compactMap { line in
                        let p = line.split(separator: "\t", maxSplits: 3)
                        guard p.count == 4, let id = Int(p[1]), let val = Int(p[2]) else { return nil }
                        let isSw = p[0] == "S"
                        return CheatSystemEntry(id: id, name: String(p[3]), isSwitch: isSw, boolValue: val != 0, intValue: val)
                    }
                    self.statusMessage = "Loaded \(self.systemEntries.count) switches & vars"
                }
            }
            return
        }
        let js = """
        if (!window.$dataSystem || !window.$gameSwitches || !window.$gameVariables) return "[]";
        var out = [];
        for (var i = 1; i < $dataSystem.switches.length; i++) {
          var sn = $dataSystem.switches[i];
          if (sn && String(sn).trim()) out.push({ id: i, n: String(sn).trim(), sw: true, v: $gameSwitches.value(i) ? 1 : 0 });
        }
        for (var j = 1; j < $dataSystem.variables.length; j++) {
          var vn = $dataSystem.variables[j];
          if (vn && String(vn).trim()) out.push({ id: j, n: String(vn).trim(), sw: false, v: Number($gameVariables.value(j)) || 0 });
        }
        return JSON.stringify(out);
        """
        webController.evalCheat(js) { result in
            DispatchQueue.main.async {
                if result.hasPrefix("ERR:") {
                    self.statusMessage = result
                    return
                }
                struct WebSys: Codable { let id: Int; let n: String; let sw: Bool; let v: Int }
                guard let data = result.data(using: .utf8),
                      let decoded = try? JSONDecoder().decode([WebSys].self, from: data) else {
                    self.statusMessage = "ERR: Could not parse switches & vars"
                    return
                }
                self.systemEntries = decoded.map { CheatSystemEntry(id: $0.id, name: $0.n, isSwitch: $0.sw, boolValue: $0.v != 0, intValue: $0.v) }
                self.statusMessage = "Loaded \(self.systemEntries.count) switches & vars"
            }
        }
    }

    private func sanitizeScriptLabel(_ raw: String) -> String {
        raw.replacingOccurrences(of: "\\", with: "")
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "\"", with: "")
            .replacingOccurrences(of: "#", with: "")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
    }

    private func itemGrantScripts(for item: CheatCatalogItem, qty: Int) -> (js: String, ruby: String) {
        let arr = item.category.dataArrayName
        let rArr = item.category.rubyArrayName
        let safeName = sanitizeScriptLabel(item.name)
        let js = "if (window.$gameParty && window.\(arr) && \(arr)[\(item.id)]) { $gameParty.gainItem(\(arr)[\(item.id)], \(qty)); return 'Added \(qty)x \(safeName)'; } return 'ERR: Load a save first';"
        let ruby = "raise 'Load a save first' unless $game_party && \(rArr) && \(rArr)[\(item.id)]; $game_party.gain_item(\(rArr)[\(item.id)], \(qty)); 'Added \(qty)x \(safeName)'"
        return (js, ruby)
    }

    private func runAction(js: String, ruby: String) {
        run(isMKXPZ ? ruby : js)
    }

    private func notifySuccess() {
        Self.successFeedback.prepare()
        Self.successFeedback.notificationOccurred(.success)
    }

    private func variableIncrementPill(_ entry: CheatSystemEntry, delta: Int, filled: Bool) -> some View {
        Button("+\(delta)") {
            incrementVariable(entry, by: delta)
        }
        .font(.caption2.weight(.bold))
        .lineLimit(1)
        .minimumScaleFactor(0.85)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(filled ? Color.cyan.opacity(0.8) : Color.white.opacity(0.16), in: Capsule())
        .contentShape(Capsule())
        .foregroundStyle(filled ? Color.black : Color.cyan)
        .accessibilityLabel("Add \(delta) to variable \(entry.id)")
        .accessibilityHint("Increments variable \(entry.id) by \(delta)")
    }

    private func incrementVariable(_ entry: CheatSystemEntry, by delta: Int) {
        let next = entry.intValue + delta
        runAction(
            js: "if (window.$gameVariables) { $gameVariables.setValue(\(entry.id), \(next)); return 'Var \(entry.id) = \(next)'; } return 'ERR: Not ready';",
            ruby: "raise 'Not ready' unless $game_variables; $game_variables[\(entry.id)] = \(next); 'Var \(entry.id) = \(next)'"
        )
        if let idx = systemEntries.firstIndex(where: { $0.id == entry.id && !$0.isSwitch }) {
            systemEntries[idx].intValue = next
        }
    }

    private func run(_ script: String) {
        if isMKXPZ {
            NativeEngineBridge.evalMKXPZRuby(script) { result, isErr in
                DispatchQueue.main.async {
                    if !isErr { self.notifySuccess() }
                    self.statusMessage = isErr ? "ERR: \(result)" : (result.isEmpty ? "OK" : result)
                }
            }
            return
        }
        webController.evalCheat(script) { result in
            DispatchQueue.main.async {
                if !result.hasPrefix("ERR") { self.notifySuccess() }
                self.statusMessage = result
            }
        }
    }

    private func loadSavedCheats() {
        guard let data = UserDefaults.standard.data(forKey: savedCheatsKey) else { return }
        do {
            savedCheats = try JSONDecoder().decode([SavedCheat].self, from: data)
        } catch {
            EngineLogger.shared.log("[Cheats] Failed decoding saved cheats: \(error.localizedDescription)")
        }
    }

    private func persistSavedCheats() {
        do {
            let data = try JSONEncoder().encode(savedCheats)
            UserDefaults.standard.set(data, forKey: savedCheatsKey)
        } catch {
            EngineLogger.shared.log("[Cheats] Failed encoding saved cheats: \(error.localizedDescription)")
        }
    }

    private func exportFavoritesURL() -> URL? {
        guard let data = try? JSONEncoder().encode(savedCheats) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PocketRealm-Cheats.json")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            EngineLogger.shared.log("[Cheats] Export favorites failed: \(error.localizedDescription)")
            return nil
        }
    }

    private func quickChip(_ title: String, icon: String, tint: Color, active: Bool = false, hint: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(active ? .black : .white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(active ? tint : tint.opacity(0.18), in: Capsule())
                .overlay(Capsule().stroke(tint.opacity(0.4), lineWidth: 0.8))
                .contentShape(Capsule())
        }
        .buttonStyle(TactilePressStyle(scale: 0.94))
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityHint(hint ?? "Applies \(title) cheat")
    }

    private func card<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .foregroundStyle(.white.opacity(0.55))
                .textCase(.uppercase)
                .accessibilityAddTraits(.isHeader)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.08), lineWidth: 0.8))
    }
}
