import SwiftUI

struct CheatToolView: View {
    @ObservedObject var webController: GameWebController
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

                    // Quick One-Tap Cheats
                    card(title: "Quick Cheats") {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            cheatButton("Full Heal", icon: "heart.fill", color: .pink) {
                                run("$gameParty && $gameParty.members().forEach(a => a.recoverAll()); return 'Party fully healed';")
                            }
                            cheatButton("Level 99", icon: "arrow.up.circle.fill", color: .orange) {
                                run("$gameParty && $gameParty.members().forEach(a => { a.changeLevel(99, false); a.recoverAll(); }); return 'Party set to Lv 99';")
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

                    // Custom JS Command
                    card(title: "Custom JS Command") {
                        TextField("$gameParty.gainItem($dataItems[1], 5);", text: $customJSInput)
                            .font(.caption.monospaced())
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .padding(10)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                        Button {
                            let cmd = customJSInput.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !cmd.isEmpty else { return }
                            run("return (\(cmd));")
                        } label: {
                            Text("Run Command")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.purple.opacity(0.75), in: RoundedRectangle(cornerRadius: 12))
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
    }

    private func run(_ js: String) {
        webController.evalCheat(js) { result in
            statusMessage = result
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
