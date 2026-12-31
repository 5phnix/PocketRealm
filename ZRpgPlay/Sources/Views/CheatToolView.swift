import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct SavedCheat: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String
    var script: String
    var gameId: UUID? = nil
    var gameTitle: String? = nil
}

struct CheatCatalogItem: Codable, Identifiable {
    let id: Int
    let name: String
}

enum CheatSectionTab: String, CaseIterable, Identifiable {
    case items = "Items"
    case quick = "Quick"
    case gold = "Gold/Var"
    case saved = "Saved"

    var id: String { rawValue }
}

enum ItemCategory: String, CaseIterable, Identifiable {
    case items = "Items"
    case weapons = "Weapons"
    case armors = "Armors"

    var id: String { rawValue }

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

@MainActor
final class MKXPZCheatSession: ObservableObject {
    static let shared = MKXPZCheatSession()
    @Published var godModeEnabled = false
    private var godTimer: Timer?
    private var cachedGameId: UUID?
    private var catalogCache: [ItemCategory: [CheatCatalogItem]] = [:]

    private init() {}

    func catalog(for category: ItemCategory, gameId: UUID?) -> [CheatCatalogItem]? {
        guard cachedGameId == gameId else { return nil }
        return catalogCache[category]
    }

    func storeCatalog(_ map: [ItemCategory: [CheatCatalogItem]], gameId: UUID?) {
        cachedGameId = gameId
        catalogCache = map
    }

    func setGodMode(_ on: Bool) {
        godModeEnabled = on
        godTimer?.invalidate()
        godTimer = nil
        if on {
            godTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
                NativeEngineBridge.evalMKXPZRuby("$game_party.members.each { |a| a.hp = a.mhp; a.mp = a.mmp } if $game_party") { _, _ in }
            }
        }
    }
}

struct CheatToolView: View {
    @ObservedObject var webController: GameWebController
    var gameId: UUID? = nil
    var gameTitle: String? = nil
    var isMKXPZ: Bool = false
    var onClose: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    @State private var noClipEnabled = false
    @State private var noEncountersEnabled = false
    @State private var godModeEnabled = false
    @ObservedObject private var mkxpzCheats = MKXPZCheatSession.shared
    @State private var statusMessage: String = "Ready"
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

    // Visual Item / Weapon / Armor Giver state
    @State private var selectedCategory: ItemCategory = .items
    @State private var activeTab: CheatSectionTab = .items
    @State private var catalogItems: [CheatCatalogItem] = []
    @State private var itemSearch: String = ""
    @State private var itemQty: Int = 1
    @State private var isLoadingCatalog = false
    @State private var loadRequestID = UUID()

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

    private var filteredItems: [CheatCatalogItem] {
        let q = itemSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        return q.isEmpty ? catalogItems : catalogItems.filter {
            $0.name.localizedCaseInsensitiveContains(q) || String($0.id) == q
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Sticky status pill + section tabs
                Text(statusMessage)
                    .font(.caption.monospaced().weight(.semibold))
                    .foregroundStyle(statusMessage.hasPrefix("ERR") ? Color.red : Color.green)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Color.white.opacity(0.06))

                Picker("Section", selection: $activeTab) {
                    ForEach(CheatSectionTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color(red: 0.055, green: 0.055, blue: 0.075))

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {

                    // Tab 4: Saved Favorite Cheats
                    if activeTab == .saved && !savedCheats.isEmpty {
                        card(title: "Saved Favorite Cheats") {
                            HStack {
                                if gameId != nil {
                                    Picker("Scope", selection: $showAllGameCheats) {
                                        Text("This Game").tag(false)
                                        Text("All Games").tag(true)
                                    }
                                    .pickerStyle(.segmented)
                                }
                                if let favURL = exportFavoritesURL() {
                                    ShareLink(item: favURL) {
                                        Image(systemName: "square.and.arrow.up")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.cyan)
                                            .padding(7)
                                            .background(Color.cyan.opacity(0.16), in: Circle())
                                    }
                                }
                                Button {
                                    showFavoritesImporter = true
                                } label: {
                                    Image(systemName: "square.and.arrow.down")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.green)
                                        .padding(7)
                                        .background(Color.green.opacity(0.16), in: Circle())
                                }
                            }
                            if savedCheats.count > 2 {
                                TextField("Search favorite cheats…", text: $savedSearch)
                                    .font(.caption)
                                    .padding(8)
                                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                                    .foregroundStyle(.white)
                            }
                            ForEach(filteredSavedCheats) { cheat in
                                HStack(spacing: 8) {
                                    Button {
                                        run(cheat.script)
                                    } label: {
                                        HStack {
                                            Image(systemName: "star.fill").foregroundStyle(.yellow)
                                            Text(cheat.name)
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Spacer()
                                            Text("RUN")
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(.black)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color.yellow, in: Capsule())
                                        }
                                        .padding(10)
                                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                                    }
                                    .buttonStyle(TactilePressStyle(scale: 0.95))

                                    Button {
                                        savedCheats.removeAll { $0.id == cheat.id }
                                        persistSavedCheats()
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.caption)
                                            .foregroundStyle(.red.opacity(0.85))
                                            .padding(8)
                                    }
                                }
                            }
                        }
                    }

                    // Tab 2: Quick One-Tap Cheats & Toggles
                    if activeTab == .quick {
                    card(title: "Quick Cheats") {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            cheatButton("Full Heal", icon: "heart.fill", color: .pink) {
                                runAction(
                                    js: "$gameParty && $gameParty.members().forEach(a => a.recoverAll()); return 'Party fully healed';",
                                    ruby: "raise 'Not ready' unless $game_party; $game_party.members.each { |a| a.recover_all }; 'Party fully healed'"
                                )
                            }
                            cheatButton("Level 99", icon: "arrow.up.circle.fill", color: .orange) {
                                runAction(
                                    js: "$gameParty && $gameParty.members().forEach(a => { a.changeLevel(99, false); a.recoverAll(); }); return 'Party set to Lv 99';",
                                    ruby: "raise 'Not ready' unless $game_party; $game_party.members.each { |a| a.change_level(99, false) if a.respond_to?(:change_level); a.recover_all }; 'Party set to Lv 99'"
                                )
                            }
                            cheatButton("+100 Stats", icon: "flame.fill", color: .red) {
                                runAction(
                                    js: "$gameParty && $gameParty.members().forEach(a => { for (let p = 0; p < 8; p++) a.addParam(p, 100); a.recoverAll(); }); return 'Party stats +100';",
                                    ruby: "raise 'Not ready' unless $game_party; $game_party.members.each { |a| (0..7).each { |p| a.add_param(p, 100) if a.respond_to?(:add_param) }; a.recover_all }; 'Party stats +100'"
                                )
                            }
                            cheatButton("TP Max", icon: "bolt.circle.fill", color: .cyan) {
                                runAction(
                                    js: "$gameParty && $gameParty.members().forEach(a => a.setTp(100)); return 'All party members TP set to 100';",
                                    ruby: "raise 'Not ready' unless $game_party; $game_party.members.each { |a| a.tp = 100 if a.respond_to?(:tp=) }; 'All party members TP set to 100'"
                                )
                            }
                            cheatButton("All Switches ON", icon: "switch.2", color: .purple) {
                                runAction(
                                    js: "if ($dataSystem && $gameSwitches) { for (let i = 1; i < $dataSystem.switches.length; i++) $gameSwitches.setValue(i, true); return 'Enabled ' + ($dataSystem.switches.length - 1) + ' switches'; } return 'ERR: Not loaded';",
                                    ruby: "raise 'Not loaded' unless $data_system && $game_switches; (1...$data_system.switches.size).each { |i| $game_switches[i] = true }; \"Enabled #{$data_system.switches.size - 1} switches\""
                                )
                            }
                            cheatButton("Save Menu", icon: "square.and.arrow.down.fill", color: .cyan) {
                                runAction(
                                    js: "if (window.SceneManager && window.Scene_Save) { SceneManager.push(Scene_Save); return 'Opened Save menu'; } return 'ERR: Load a save first';",
                                    ruby: "raise 'Unavailable' unless defined?(SceneManager) && defined?(Scene_Save); SceneManager.call(Scene_Save); 'Opened Save menu'"
                                )
                                if let onClose { onClose() } else { dismiss() }
                            }
                            cheatButton("Load Menu", icon: "folder.fill", color: .indigo) {
                                runAction(
                                    js: "if (window.SceneManager && window.Scene_Load) { SceneManager.push(Scene_Load); return 'Opened Load menu'; } return 'ERR: Unavailable';",
                                    ruby: "raise 'Unavailable' unless defined?(SceneManager) && defined?(Scene_Load); SceneManager.call(Scene_Load); 'Opened Load menu'"
                                )
                                if let onClose { onClose() } else { dismiss() }
                            }
                            if isMKXPZ {
                                cheatButton("Title Screen", icon: "arrow.counterclockwise", color: .yellow) {
                                    run("raise 'Unavailable' unless defined?(SceneManager) && defined?(Scene_Title); SceneManager.goto(Scene_Title); 'Returned to Title'")
                                    onClose?()
                                }
                                cheatButton("Give All \(selectedCategory.rawValue) +\(itemQty)", icon: "bag.fill.badge.plus", color: .green) {
                                    let rArr = selectedCategory.rubyArrayName
                                    run("raise 'Not ready' unless $game_party && \(rArr); count = 0; \(rArr).compact.each { |x| next unless x.respond_to?(:name) && x.name && !x.name.strip.empty?; $game_party.gain_item(x, \(itemQty)); count += 1 }; \"Gave \(itemQty)x of \\#{count} \(selectedCategory.rawValue.lowercased())\"")
                                }
                            }
                        }

                        Toggle("Walk Through Walls (No-Clip)", isOn: $noClipEnabled)
                            .onChange(of: noClipEnabled) { on in
                                runAction(
                                    js: "if (window.$gamePlayer) { $gamePlayer.setThrough(\(on)); return 'No-Clip: \(on ? "ON" : "OFF")'; } return 'ERR: Not on map';",
                                    ruby: "raise 'Not on map' unless $game_player; $game_player.through = \(on ? "true" : "false"); 'No-Clip: \(on ? "ON" : "OFF")'"
                                )
                            }

                        Toggle("Disable Random Encounters", isOn: $noEncountersEnabled)
                            .onChange(of: noEncountersEnabled) { on in
                                runAction(
                                    js: """
                                    if (window.$gamePlayer) {
                                      if (\(on)) {
                                        $gamePlayer._zrpgOrigMakeEnc = $gamePlayer._zrpgOrigMakeEnc || $gamePlayer.makeEncounterCount;
                                        $gamePlayer.makeEncounterCount = function(){ this._encounterCount = 9999999; };
                                        $gamePlayer._encounterCount = 9999999;
                                      } else if ($gamePlayer._zrpgOrigMakeEnc) {
                                        $gamePlayer.makeEncounterCount = $gamePlayer._zrpgOrigMakeEnc;
                                        $gamePlayer.makeEncounterCount();
                                      }
                                      return 'Encounters: \(on ? "DISABLED" : "ON")';
                                    }
                                    return 'ERR: Not on map';
                                    """,
                                    ruby: "raise 'Not on map' unless $game_system; $game_system.encounter_disabled = \(on ? "true" : "false") if $game_system.respond_to?(:encounter_disabled=); 'Encounters: \(on ? "DISABLED" : "ON")'"
                                )
                            }

                        Toggle("God Mode (Auto-Refill HP/MP)", isOn: Binding(
                            get: { isMKXPZ ? mkxpzCheats.godModeEnabled : godModeEnabled },
                            set: { on in
                                if isMKXPZ {
                                    mkxpzCheats.setGodMode(on)
                                    statusMessage = "God Mode: \(on ? "ON" : "OFF")"
                                } else {
                                    godModeEnabled = on
                                    run("""
                                    if (window.__zrpgGodTimer) { clearInterval(window.__zrpgGodTimer); window.__zrpgGodTimer = null; }
                                    if (\(on)) {
                                      window.__zrpgGodTimer = setInterval(function(){
                                        if (window.$gameParty) { $gameParty.members().forEach(function(a){ a.setHp(a.mhp); a.setMp(a.mmp); }); }
                                      }, 400);
                                    }
                                    return 'God Mode: \(on ? "ON" : "OFF")';
                                    """)
                                }
                            }
                        ))
                    }
                    }

                    // Tab 1: Visual Item / Weapon / Armor Giver (Front & Center)
                    if activeTab == .items {
                    card(title: "Item / Weapon / Armor Giver") {
                        Picker("Category", selection: $selectedCategory) {
                            ForEach(ItemCategory.allCases) { cat in
                                let cachedCount = mkxpzCheats.catalog(for: cat, gameId: gameId)?.count
                                Text(cachedCount.map { "\(cat.rawValue) (\($0))" } ?? cat.rawValue).tag(cat)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: selectedCategory) { _ in loadCatalog() }

                        HStack(spacing: 8) {
                            HStack(spacing: 6) {
                                TextField("Search name or #id...", text: $itemSearch)
                                    .autocorrectionDisabled()
                                if !itemSearch.isEmpty {
                                    Button {
                                        itemSearch = ""
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.caption)
                                            .foregroundStyle(.white.opacity(0.5))
                                    }
                                }
                            }
                            .padding(9)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                            Button {
                                loadCatalog(forceRefresh: true)
                            } label: {
                                if isLoadingCatalog {
                                    ProgressView()
                                        .tint(.black)
                                        .scaleEffect(0.75)
                                        .frame(width: 36, height: 16)
                                } else {
                                    Text("Load")
                                        .font(.caption.weight(.bold))
                                }
                            }
                            .disabled(isLoadingCatalog)
                            .padding(.horizontal, 12).padding(.vertical, 9)
                            .background(Color.cyan.opacity(0.8), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.black)
                        }

                        HStack(spacing: 8) {
                            Text("Qty:")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.75))
                            ForEach([1, 5, 10, 99], id: \.self) { q in
                                Button {
                                    itemQty = q
                                } label: {
                                    Text("+\(q)")
                                        .font(.caption.weight(.bold))
                                        .padding(.horizontal, 10).padding(.vertical, 5)
                                        .background(itemQty == q ? Color.white : Color.white.opacity(0.12), in: Capsule())
                                        .foregroundStyle(itemQty == q ? Color.black : Color.white)
                                }
                            }
                        }

                        if filteredItems.isEmpty {
                            Text(catalogItems.isEmpty
                                 ? "Tap Load while in-game to list \(selectedCategory.rawValue.lowercased()). (\(statusMessage))"
                                 : "No \(selectedCategory.rawValue.lowercased()) match \"\(itemSearch)\".")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.6))
                        } else {
                            HStack {
                                Text("\(filteredItems.count) of \(catalogItems.count) \(selectedCategory.rawValue.lowercased())")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.white.opacity(0.55))
                                Spacer()
                                Text("Scroll to browse")
                                    .font(.caption2)
                                    .foregroundStyle(.cyan.opacity(0.8))
                            }
                            ScrollView {
                                LazyVStack(spacing: 6) {
                                    ForEach(filteredItems) { item in
                                        HStack {
                                            Text("#\(item.id) \(item.name)")
                                                .font(.caption.weight(.medium))
                                                .foregroundStyle(.white)
                                                .lineLimit(1)
                                            Spacer()
                                            Button("Give +\(itemQty)") {
                                                let arr = selectedCategory.dataArrayName
                                                let rArr = selectedCategory.rubyArrayName
                                                let safeName = item.name.replacingOccurrences(of: "'", with: "")
                                                runAction(
                                                    js: "if (window.$gameParty && window.\(arr) && \(arr)[\(item.id)]) { $gameParty.gainItem(\(arr)[\(item.id)], \(itemQty)); return 'Added \(itemQty)x \(safeName)'; } return 'ERR: Load a save first';",
                                                    ruby: "raise 'Load a save first' unless $game_party && \(rArr) && \(rArr)[\(item.id)]; $game_party.gain_item(\(rArr)[\(item.id)], \(itemQty)); 'Added \(itemQty)x \(safeName)'"
                                                )
                                            }
                                            .font(.caption2.weight(.bold))
                                            .padding(.horizontal, 10).padding(.vertical, 5)
                                            .background(Color.green.opacity(0.75), in: Capsule())
                                            .foregroundStyle(.white)
                                        }
                                        .padding(.vertical, 3)
                                        .padding(.horizontal, 8)
                                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                                    }
                                }
                            }
                            .frame(height: 320)
                        }
                    }
                    }

                    // Tab 3: Gold, Speed, Switches & Variables
                    if activeTab == .gold {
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
                                        .foregroundStyle(.black)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(Color.yellow, in: RoundedRectangle(cornerRadius: 10))
                                }
                            }
                        }

                        HStack(spacing: 8) {
                            TextField("Exact gold amount", text: $goldInput)
                                .keyboardType(.numberPad)
                                .padding(10)
                                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                            Button("Set") {
                                if let val = Int(goldInput) {
                                    runAction(
                                        js: "if (window.$gameParty) { $gameParty._gold = \(val); return 'Gold set to \(val)'; } return 'ERR: Start a game first';",
                                        ruby: "raise 'Start a game first' unless $game_party; $game_party.gain_gold(\(val) - $game_party.gold); \"Gold set to #{$game_party.gold}\""
                                    )
                                }
                            }
                            .font(.subheadline.weight(.bold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.black)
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
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                        .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                                }
                            }
                        }
                    }

                    // Switches & Variables
                    card(title: "Switches & Variables") {
                        HStack(spacing: 8) {
                            TextField("Switch #", text: $switchIDInput)
                                .keyboardType(.numberPad)
                                .frame(width: 90)
                                .padding(9)
                                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                            Button("ON") {
                                if let id = Int(switchIDInput) {
                                    runAction(
                                        js: "if (window.$gameSwitches) { $gameSwitches.setValue(\(id), true); return 'Switch \(id) = ON'; } return 'ERR: Not ready';",
                                        ruby: "raise 'Not ready' unless $game_switches; $game_switches[\(id)] = true; 'Switch \(id) = ON'"
                                    )
                                }
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(Color.green.opacity(0.7), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.white)

                            Button("OFF") {
                                if let id = Int(switchIDInput) {
                                    runAction(
                                        js: "if (window.$gameSwitches) { $gameSwitches.setValue(\(id), false); return 'Switch \(id) = OFF'; } return 'ERR: Not ready';",
                                        ruby: "raise 'Not ready' unless $game_switches; $game_switches[\(id)] = false; 'Switch \(id) = OFF'"
                                    )
                                }
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(Color.red.opacity(0.7), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.white)
                        }

                        HStack(spacing: 8) {
                            TextField("Var #", text: $variableIDInput)
                                .keyboardType(.numberPad)
                                .frame(width: 80)
                                .padding(9)
                                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                            TextField("Value", text: $variableValueInput)
                                .keyboardType(.numbersAndPunctuation)
                                .padding(9)
                                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                            Button("Set") {
                                if let id = Int(variableIDInput), let val = Int(variableValueInput) {
                                    runAction(
                                        js: "if (window.$gameVariables) { $gameVariables.setValue(\(id), \(val)); return 'Var \(id) = \(val)'; } return 'ERR: Not ready';",
                                        ruby: "raise 'Not ready' unless $game_variables; $game_variables[\(id)] = \(val); 'Var \(id) = \(val)'"
                                    )
                                }
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(Color.cyan.opacity(0.8), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.black)
                        }
                    }

                    // Custom JS / Ruby Command + Save to Favorites
                    }
                    if activeTab == .saved {
                    card(title: isMKXPZ ? "Custom Ruby Command" : "Custom JS Command") {
                        TextField("Favorite label (e.g. Max Potions)", text: $customNameInput)
                            .font(.caption)
                            .padding(10)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        TextField(isMKXPZ ? "$game_party.gain_item($data_items[1], 5)" : "$gameParty.gainItem($dataItems[1], 5);", text: $customJSInput)
                            .font(.caption.monospaced())
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .padding(10)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        HStack(spacing: 10) {
                            Button {
                                let cmd = customJSInput.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !cmd.isEmpty else { return }
                                if isMKXPZ {
                                    run(cmd)
                                } else {
                                    run("return (\(cmd));")
                                }
                            } label: {
                                Text("Run")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(Color.purple.opacity(0.75), in: RoundedRectangle(cornerRadius: 12))
                            }

                            Button {
                                let cmd = customJSInput.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !cmd.isEmpty else { return }
                                let title = customNameInput.trimmingCharacters(in: .whitespacesAndNewlines)
                                savedCheats.append(SavedCheat(name: title.isEmpty ? "Custom Cheat" : title, script: cmd, gameId: gameId, gameTitle: gameTitle))
                                persistSavedCheats()
                                customNameInput = ""
                                statusMessage = "Saved to Favorites!"
                            } label: {
                                Label("Pin", systemImage: "star.fill")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 10)
                                    .background(Color.yellow, in: RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                    }
                }
                .padding(16)
                }
            }
            .background(Color(red: 0.055, green: 0.055, blue: 0.075).ignoresSafeArea())
            .navigationTitle("Cheats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if let onClose { onClose() } else { dismiss() }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showFavoritesImporter) {
            JSONFileDocumentPicker { url in
                guard let data = try? Data(contentsOf: url),
                      let imported = try? JSONDecoder().decode([SavedCheat].self, from: data),
                      !imported.isEmpty else {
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

    private func loadCatalog(forceRefresh: Bool = false) {
        if isMKXPZ {
            if !forceRefresh, let cached = mkxpzCheats.catalog(for: selectedCategory, gameId: gameId) {
                catalogItems = cached
                isLoadingCatalog = false
                statusMessage = cached.isEmpty
                    ? "No \(selectedCategory.rawValue.lowercased()) found"
                    : "Loaded \(cached.count) \(selectedCategory.rawValue.lowercased()) (cached)"
                return
            }
            let reqID = UUID()
            loadRequestID = reqID
            isLoadingCatalog = true
            let catLabel = selectedCategory.rawValue.lowercased()
            statusMessage = "Loading items, weapons & armors..."
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                if self.loadRequestID == reqID && self.isLoadingCatalog {
                    self.isLoadingCatalog = false
                    self.statusMessage = "ERR: Ruby timeout (open Cheats while in-game and tap Load)"
                }
            }
            let rb = """
            raise 'Not loaded yet' unless $data_items || $data_weapons || $data_armors
            out = []
            [['I', $data_items], ['W', $data_weapons], ['A', $data_armors]].each do |tag, arr|
              next unless arr
              arr.each do |x|
                next unless x && x.respond_to?(:id) && x.respond_to?(:name) && x.name
                n = x.name.to_s
                n = n.encode('UTF-8', invalid: :replace, undef: :replace, replace: '?') unless n.valid_encoding?
                n = n.tr("\\r\\n\\t", " ").strip
                out << "#{tag}\\t#{x.id}\\t#{n}" unless n.empty?
              end
            end
            out.join("\\n")
            """
            NativeEngineBridge.evalMKXPZRuby(rb) { result, isErr in
                guard self.loadRequestID == reqID else { return }
                self.isLoadingCatalog = false
                if isErr {
                    self.catalogItems = []
                    self.statusMessage = "ERR: \(result)"
                    return
                }
                var grouped: [ItemCategory: [CheatCatalogItem]] = [.items: [], .weapons: [], .armors: []]
                for line in result.split(separator: "\n") {
                    let parts = line.split(separator: "\t", maxSplits: 2)
                    guard parts.count == 3, let id = Int(parts[1]) else { continue }
                    let item = CheatCatalogItem(id: id, name: String(parts[2]))
                    switch parts[0] {
                    case "I": grouped[.items, default: []].append(item)
                    case "W": grouped[.weapons, default: []].append(item)
                    case "A": grouped[.armors, default: []].append(item)
                    default: break
                    }
                }
                self.mkxpzCheats.storeCatalog(grouped, gameId: self.gameId)
                let active = grouped[self.selectedCategory] ?? []
                self.catalogItems = active
                self.statusMessage = active.isEmpty ? "No \(catLabel) found" : "Loaded \(active.count) \(catLabel)"
            }
            return
        }
        let arr = selectedCategory.dataArrayName
        let js = """
        if (!window.\(arr)) return "[]";
        var out = [];
        for (var i = 1; i < \(arr).length; i++) {
          var obj = \(arr)[i];
          if (obj && obj.name && String(obj.name).trim().length > 0) {
            out.push({ id: i, name: String(obj.name) });
          }
        }
        return JSON.stringify(out);
        """
        webController.evalCheat(js) { result in
            guard let data = result.data(using: .utf8),
                  let decoded = try? JSONDecoder().decode([CheatCatalogItem].self, from: data) else {
                catalogItems = []
                return
            }
            catalogItems = decoded
            statusMessage = "Loaded \(decoded.count) \(selectedCategory.rawValue.lowercased())"
        }
    }

    private func runAction(js: String, ruby: String) {
        run(isMKXPZ ? ruby : js)
    }

    private func run(_ script: String) {
        if isMKXPZ {
            NativeEngineBridge.evalMKXPZRuby(script) { result, isErr in
                statusMessage = isErr ? "ERR: \(result)" : (result.isEmpty ? "OK" : result)
            }
            return
        }
        webController.evalCheat(script) { result in
            statusMessage = result
        }
    }

    private func loadSavedCheats() {
        guard let data = UserDefaults.standard.data(forKey: savedCheatsKey),
              let decoded = try? JSONDecoder().decode([SavedCheat].self, from: data) else { return }
        savedCheats = decoded
    }

    private func persistSavedCheats() {
        if let data = try? JSONEncoder().encode(savedCheats) {
            UserDefaults.standard.set(data, forKey: savedCheatsKey)
        }
    }

    private func exportFavoritesURL() -> URL? {
        guard let data = try? JSONEncoder().encode(savedCheats) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PocketRealm-Cheats.json")
        try? data.write(to: url, options: .atomic)
        return url
    }

    private func card<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white.opacity(0.55))
                .textCase(.uppercase)
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.08), lineWidth: 0.8))
    }

    private func cheatButton(_ title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(color)
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.35), lineWidth: 0.8))
        }
    }
}
