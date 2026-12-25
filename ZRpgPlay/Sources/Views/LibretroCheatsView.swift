import SwiftUI

struct LibretroCheatCode: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String
    var code: String
    var enabled: Bool = true
}

struct LibretroCheatsView: View {
    let gameId: UUID
    let gameTitle: String
    @Environment(\.dismiss) private var dismiss

    @State private var cheats: [LibretroCheatCode] = []
    @State private var newName: String = ""
    @State private var newCode: String = ""

    private var storageKey: String { "zrpg.libretroCheats.\(gameId.uuidString)" }

    var body: some View {
        NavigationStack {
            Form {
                Section("Add Cheat Code") {
                    TextField("Cheat Name (e.g. Infinite Health)", text: $newName)
                    TextField("Code (GameShark / Action Replay / CWCheat)", text: $newCode)
                        .font(.system(.body, design: .monospaced))
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.characters)
                    Button("Add & Enable Cheat") {
                        let trimmedCode = newCode.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmedCode.isEmpty else { return }
                        let title = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                        cheats.append(LibretroCheatCode(
                            name: title.isEmpty ? "Cheat #\(cheats.count + 1)" : title,
                            code: trimmedCode,
                            enabled: true
                        ))
                        newName = ""
                        newCode = ""
                        saveAndApply()
                    }
                    .disabled(newCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                Section("Active Cheats (\(cheats.filter(\.enabled).count)/\(cheats.count))") {
                    if cheats.isEmpty {
                        Text("No cheat codes saved for \(gameTitle).")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach($cheats) { $cheat in
                            Toggle(isOn: $cheat.enabled) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(cheat.name)
                                        .font(.subheadline.weight(.semibold))
                                    Text(cheat.code)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                            .onChange(of: cheat.enabled) { _ in
                                saveAndApply()
                            }
                        }
                        .onDelete { offsets in
                            cheats.remove(atOffsets: offsets)
                            saveAndApply()
                        }
                    }
                }
            }
            .navigationTitle("Cheats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .onAppear {
                load()
            }
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([LibretroCheatCode].self, from: data) else {
            return
        }
        cheats = decoded
    }

    private func saveAndApply() {
        if let data = try? JSONEncoder().encode(cheats) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
        NativeEngineBridge.resetLibretroCheats()
        for (idx, cheat) in cheats.enumerated() {
            NativeEngineBridge.setLibretroCheat(index: UInt32(idx), enabled: cheat.enabled, code: cheat.code)
        }
    }
}
