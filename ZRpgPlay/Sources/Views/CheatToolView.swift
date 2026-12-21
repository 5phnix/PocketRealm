import SwiftUI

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
}

struct CheatToolView: View {
    @ObservedObject var webController: GameWebController
    var gameId: UUID? = nil
    var gameTitle: String? = nil
    @Environment(\.dismiss) private var dismiss

    @State private var noClipEnabled = false
    @State private var noEncountersEnabled = false
    @State private var godModeEnabled = false
    @State private var statusMessage: String = "Ready (RPG Maker MV / MZ)"
    @State private var goldInput: String = ""
    @State private var switchIDInput: String = "1"
    @State private var variableIDInput: String = "1"
    @State private var variableValueInput: String = "0"
    @State private var customJSInput: String = ""
    @State private var customNameInput: String = ""
    @State private var savedCheats: [SavedCheat] = []
    @State private var savedSearch: String = ""
    @State private var showAllGameCheats: Bool = false

    // Visual Item / Weapon / Armor Giver state
    @State private var selectedCategory: ItemCategory = .items
    @State private var catalogItems: [CheatCatalogItem] = []
    @State private var itemSearch: String = ""
    @State private var itemQty: Int = 1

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
        let list = q.isEmpty ? catalogItems : catalogItems.filter { $0.name.localizedCaseInsensitiveContains(q) }
        return Array(list.prefix(30))
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    // Status pill
                    Text(statusMessage)
                        .font(.caption.monospaced().weight(.semibold))
                        .foregroundStyle(statusMessage.hasPrefix("ERR") ? Color.red : Color.green)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))

                    // Saved Favorite Cheats
                    if !savedCheats.isEmpty {
                        card(title: "Saved Favorite Cheats") {
                            if gameId != nil {
                                Picker("Scope", selection: $showAllGameCheats) {
                                    Text("This Game").tag(false)
                                    Text("All Games").tag(true)
                                }
                                .pickerStyle(.segmented)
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

                    // Quick One-Tap Cheats
                    card(title: "Quick Cheats") {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            cheatButton("Full Heal", icon: "heart.fill", color: .pink) {
                                run("$gameParty && $gameParty.members().forEach(a => a.recoverAll()); return 'Party fully healed';")
                            }
                            cheatButton("Level 99", icon: "arrow.up.circle.fill", color: .orange) {
                                run("$gameParty && $gameParty.members().forEach(a => { a.changeLevel(99, false); a.recoverAll(); }); return 'Party set to Lv 99';")
                            }
                            cheatButton("TP Max", icon: "bolt.circle.fill", color: .cyan) {
                                run("$gameParty && $gameParty.members().forEach(a => a.setTp(100)); return 'All party members TP set to 100';")
                            }
                            cheatButton("All Switches ON", icon: "switch.2", color: .purple) {
                                run("if ($dataSystem && $gameSwitches) { for (let i = 1; i < $dataSystem.switches.length; i++) $gameSwitches.setValue(i, true); return 'Enabled ' + ($dataSystem.switches.length - 1) + ' switches'; } return 'ERR: Not loaded';")
                            }
                            cheatButton("Save Menu", icon: "square.and.arrow.down.fill", color: .cyan) {
                                run("if (window.SceneManager && window.Scene_Save) { SceneManager.push(Scene_Save); return 'Opened Save menu'; } return 'ERR: Load a save first';")
                                dismiss()
                            }
                            cheatButton("Load Menu", icon: "folder.fill", color: .indigo) {
                                run("if (window.SceneManager && window.Scene_Load) { SceneManager.push(Scene_Load); return 'Opened Load menu'; } return 'ERR: Unavailable';")
                                dismiss()
                            }
                        }

                        Toggle("Walk Through Walls (No-Clip)", isOn: $noClipEnabled)
                            .onChange(of: noClipEnabled) { on in
                                run("if (window.$gamePlayer) { $gamePlayer.setThrough(\(on)); return 'No-Clip: \(on ? "ON" : "OFF")'; } return 'ERR: Not on map';")
                            }

                        Toggle("Disable Random Encounters", isOn: $noEncountersEnabled)
                            .onChange(of: noEncountersEnabled) { on in
                                run("""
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
                                """)
                            }

                        Toggle("God Mode (Auto-Refill HP/MP)", isOn: $godModeEnabled)
                            .onChange(of: godModeEnabled) { on in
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

                    // Visual Item / Weapon / Armor Giver
                    card(title: "Item / Weapon / Armor Giver") {
                        Picker("Category", selection: $selectedCategory) {
                            ForEach(ItemCategory.allCases) { cat in
                                Text(cat.rawValue).tag(cat)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: selectedCategory) { _ in loadCatalog() }

                        HStack(spacing: 8) {
                            TextField("Search name...", text: $itemSearch)
                                .autocorrectionDisabled()
                                .padding(9)
                                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                            Button("Load") { loadCatalog() }
                                .font(.caption.weight(.bold))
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
                            Text("Tap Load while in-game to list \(selectedCategory.rawValue.lowercased()).")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.55))
                        } else {
                            VStack(spacing: 6) {
                                ForEach(filteredItems) { item in
                                    HStack {
                                        Text("#\(item.id) \(item.name)")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(.white)
                                            .lineLimit(1)
                                        Spacer()
                                        Button("Give +\(itemQty)") {
                                            let arr = selectedCategory.dataArrayName
                                            run("if (window.$gameParty && window.\(arr) && \(arr)[\(item.id)]) { $gameParty.gainItem(\(arr)[\(item.id)], \(itemQty)); return 'Added \(itemQty)x \(item.name.replacingOccurrences(of: "'", with: ""))'; } return 'ERR: Load a save first';")
                                        }
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 10).padding(.vertical, 5)
                                        .background(Color.green.opacity(0.75), in: Capsule())
                                        .foregroundStyle(.white)
                                    }
                                    .padding(.vertical, 2)
                                }
                            }
                        }
                    }

                    // Gold Editor
                    card(title: "Gold") {
                        HStack(spacing: 8) {
                            ForEach([1000, 10000, 100000], id: \.self) { amt in
                                Button {
                                    run("if (window.$gameParty) { $gameParty.gainGold(\(amt)); return 'Gold: ' + $gameParty.gold(); } return 'ERR: Start a game first';")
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
                                    run("if (window.$gameParty) { $gameParty._gold = \(val); return 'Gold set to \(val)'; } return 'ERR: Start a game first';")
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
                                    run("if (window.$gamePlayer) { $gamePlayer.setMoveSpeed(\(speed)); return 'Move speed: \(title)'; } return 'ERR: Not on map';")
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
                                    run("if (window.$gameSwitches) { $gameSwitches.setValue(\(id), true); return 'Switch \(id) = ON'; } return 'ERR: Not ready';")
                                }
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(Color.green.opacity(0.7), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.white)

                            Button("OFF") {
                                if let id = Int(switchIDInput) {
                                    run("if (window.$gameSwitches) { $gameSwitches.setValue(\(id), false); return 'Switch \(id) = OFF'; } return 'ERR: Not ready';")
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
                                    run("if (window.$gameVariables) { $gameVariables.setValue(\(id), \(val)); return 'Var \(id) = \(val)'; } return 'ERR: Not ready';")
                                }
                            }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(Color.cyan.opacity(0.8), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(.black)
                        }
                    }

                    // Custom JS Command + Save to Favorites
                    card(title: "Custom JS Command") {
                        TextField("Favorite label (e.g. Max Potions)", text: $customNameInput)
                            .font(.caption)
                            .padding(10)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        TextField("$gameParty.gainItem($dataItems[1], 5);", text: $customJSInput)
                            .font(.caption.monospaced())
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .padding(10)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        HStack(spacing: 10) {
                            Button {
                                let cmd = customJSInput.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !cmd.isEmpty else { return }
                                run("return (\(cmd));")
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
                .padding(16)
            }
            .background(Color(red: 0.055, green: 0.055, blue: 0.075).ignoresSafeArea())
            .navigationTitle("Cheats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            loadSavedCheats()
            loadCatalog()
        }
    }

    private func loadCatalog() {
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

    private func run(_ js: String) {
        webController.evalCheat(js) { result in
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
