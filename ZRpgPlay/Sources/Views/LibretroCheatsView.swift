import SwiftUI

struct LibretroCheatCode: Codable, Identifiable, Equatable, Sendable {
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
    @State private var searchText: String = ""
    @State private var onlineStatus: String?
    @State private var isFetchingOnline = false
    @State private var showClearAllConfirm = false
    @State private var copiedAll = false

    private static let feedback = UIImpactFeedbackGenerator(style: .light)

    private var filteredIndices: [Int] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return Array(cheats.indices) }
        return cheats.indices.filter {
            cheats[$0].name.localizedCaseInsensitiveContains(q)
                || cheats[$0].code.localizedCaseInsensitiveContains(q)
        }
    }

    private var storageKey: String { "zrpg.libretroCheats.\(gameId.uuidString)" }
    private var trimmedNewCode: String { newCode.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Add Cheat Code") {
                    TextField("Cheat Name (e.g. Infinite Health)", text: $newName)
                        .accessibilityLabel("Cheat name")
                        .accessibilityHint("Enter a descriptive name for the cheat code")
                        .submitLabel(.next)
                    HStack {
                        TextField("Code (GameShark / Action Replay / CWCheat)", text: $newCode)
                            .accessibilityLabel("Cheat code")
                            .accessibilityHint("Enter or paste the cheat code")
                            .font(.system(.body, design: .monospaced))
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.characters)
                            .submitLabel(.done)
                        if UIPasteboard.general.hasStrings {
                            Button("Paste") {
                                if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines) {
                                    newCode = clip
                                }
                            }
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .accessibilityLabel("Paste cheat code from clipboard")
                            .accessibilityHint("Pastes clipboard text into the cheat code field")
                        }
                    }
                    Button("Add & Enable Cheat") {
                        let trimmedCode = trimmedNewCode
                        guard !trimmedCode.isEmpty else { return }
                        let title = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                        cheats.append(LibretroCheatCode(
                            name: title.isEmpty ? "Cheat #\(cheats.count + 1)" : title,
                            code: trimmedCode,
                            enabled: true
                        ))
                        newName = ""
                        newCode = ""
                        Self.feedback.prepare()
                        Self.feedback.impactOccurred()
                        saveAndApply()
                    }
                    .disabled(trimmedNewCode.isEmpty)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .buttonStyle(TactilePressStyle(scale: 0.94))
                    .accessibilityHint("Saves and activates the new cheat code")
                }

                Section("Online Cheat Database (libretro-database)") {
                    Button(isFetchingOnline ? "Searching…" : "Fetch Cheats for \(gameTitle)") {
                        Task { await fetchOnlineCheats() }
                    }
                    .disabled(isFetchingOnline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .accessibilityHint("Searches libretro-database on GitHub for cheat files")
                    if let onlineStatus {
                        Text(onlineStatus)
                            .font(.caption)
                            .lineLimit(2)
                            .foregroundStyle(.secondary)
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                }

                Section {
                    if cheats.isEmpty {
                        Text("No cheat codes saved for \(gameTitle).")
                            .lineLimit(2)
                            .foregroundStyle(.secondary)
                    } else {
                        if cheats.count > 5 {
                            TextField("Search cheats...", text: $searchText)
                                .accessibilityLabel("Search saved cheats")
                                .accessibilityHint("Filters saved cheats by name or code")
                                .autocorrectionDisabled()
                                .submitLabel(.search)
                        }
                        ForEach(filteredIndices, id: \.self) { idx in
                            Toggle(isOn: $cheats[idx].enabled) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(cheats[idx].name)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                    Text(cheats[idx].code)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                            .accessibilityHint("Toggles this cheat code")
                            .onChange(of: cheats[idx].enabled) { _ in
                                Self.feedback.prepare()
                                Self.feedback.impactOccurred()
                                saveAndApply()
                            }
                        }
                        .onDelete { offsets in
                            let toRemove = IndexSet(offsets.map { filteredIndices[$0] })
                            cheats.remove(atOffsets: toRemove)
                            Self.feedback.prepare()
                            Self.feedback.impactOccurred()
                            saveAndApply()
                        }
                    }
                } header: {
                    HStack {
                        Text("Active Cheats (\(cheats.filter(\.enabled).count)/\(cheats.count))")
                            .lineLimit(1)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        if !cheats.isEmpty {
                            let anyEnabled = cheats.contains(where: \.enabled)
                            Button(anyEnabled ? "Disable All" : "Enable All") {
                                let target = !anyEnabled
                                for i in cheats.indices {
                                    cheats[i].enabled = target
                                }
                                saveAndApply()
                            }
                            .font(.caption2.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityHint("Toggles all saved cheat codes at once")
                        }
                    }
                }
            }
            .navigationTitle("Cheats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !cheats.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        HStack(spacing: 12) {
                            Button("Clear All", role: .destructive) {
                                showClearAllConfirm = true
                            }
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.red)
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityLabel("Clear all saved cheats")
                            .accessibilityHint("Prompts to remove all saved cheat codes for this game")

                            Button(copiedAll ? "Copied!" : "Copy All") {
                                let combined = cheats.map { "\($0.name): \($0.code)" }.joined(separator: "\n")
                                UIPasteboard.general.string = combined
                                Self.feedback.prepare()
                                Self.feedback.impactOccurred()
                                copiedAll = true
                            }
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityLabel("Copy all saved cheats")
                            .accessibilityHint("Copies all saved cheat names and codes to clipboard")
                            .task(id: copiedAll) {
                                guard copiedAll else { return }
                                try? await Task.sleep(nanoseconds: 1_500_000_000)
                                copiedAll = false
                            }
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .buttonStyle(TactilePressStyle(scale: 0.94))
                        .accessibilityHint("Closes the cheats sheet")
                }
            }
            .alert("Clear All Cheats?", isPresented: $showClearAllConfirm) {
                Button("Clear All", role: .destructive) {
                    cheats.removeAll()
                    saveAndApply()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will remove all \(cheats.count) saved cheat codes for \(gameTitle).")
            }
            .onAppear {
                load()
            }
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else { return }
        do {
            cheats = try JSONDecoder().decode([LibretroCheatCode].self, from: data)
        } catch {
            EngineLogger.shared.log("[Cheats] Failed decoding libretro cheats: \(error.localizedDescription)")
        }
    }

    private func saveAndApply() {
        do {
            let data = try JSONEncoder().encode(cheats)
            UserDefaults.standard.set(data, forKey: storageKey)
        } catch {
            EngineLogger.shared.log("[Cheats] Failed encoding libretro cheats: \(error.localizedDescription)")
        }
        NativeEngineBridge.resetLibretroCheats()
        for (idx, cheat) in cheats.enumerated() {
            NativeEngineBridge.setLibretroCheat(index: UInt32(idx), enabled: cheat.enabled, code: cheat.code)
        }
    }

    private func fetchOnlineCheats() async {
        let alreadyFetching = await MainActor.run { isFetchingOnline }
        guard !alreadyFetching else { return }
        var comps = URLComponents(string: "https://api.github.com/search/code")
        comps?.queryItems = [
            URLQueryItem(name: "q", value: "\(gameTitle) repo:libretro/libretro-database extension:cht"),
            URLQueryItem(name: "per_page", value: "1")
        ]
        guard let searchURL = comps?.url else { return }
        await MainActor.run {
            isFetchingOnline = true
            onlineStatus = "Searching libretro-database…"
        }
        do {
            var req = URLRequest(url: searchURL, timeoutInterval: 10)
            req.setValue("PocketRealm-iOS", forHTTPHeaderField: "User-Agent")
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
                let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
                await finishOnlineFetch(status: (status == 401 || status == 403)
                    ? "GitHub search rate-limited — paste codes manually above."
                    : "GitHub search unavailable (HTTP \(status)).")
                return
            }
            struct SearchResp: Codable { struct Item: Codable { let path: String }; let items: [Item] }
            let decoded = try JSONDecoder().decode(SearchResp.self, from: data)
            guard let path = decoded.items.first?.path,
                  let encodedPath = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
                  let rawURL = URL(string: "https://raw.githubusercontent.com/libretro/libretro-database/master/\(encodedPath)") else {
                await finishOnlineFetch(status: "No .cht file found for \"\(gameTitle)\".")
                return
            }
            var rawReq = URLRequest(url: rawURL, timeoutInterval: 10)
            rawReq.setValue("PocketRealm-iOS", forHTTPHeaderField: "User-Agent")
            let (chtData, chtResp) = try await URLSession.shared.data(for: rawReq)
            guard (chtResp as? HTTPURLResponse)?.statusCode == 200 else {
                let code = (chtResp as? HTTPURLResponse)?.statusCode ?? 0
                await finishOnlineFetch(status: "Failed to download cheat file (HTTP \(code)).")
                return
            }
            let text = String(data: chtData, encoding: .utf8) ?? String(data: chtData, encoding: .isoLatin1) ?? ""
            var parsed: [Int: (desc: String, code: String)] = [:]
            for line in text.components(separatedBy: .newlines) {
                let t = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if t.hasPrefix("cheat"), let eq = t.firstIndex(of: "=") {
                    let lhs = String(t[..<eq]).trimmingCharacters(in: .whitespaces)
                    let rawRhs = String(t[t.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                    let rhs = rawRhs
                        .trimmingCharacters(in: CharacterSet(charactersIn: "\""))
                        .replacingOccurrences(of: "\\\"", with: "\"")
                        .trimmingCharacters(in: .whitespaces)
                    let numStr = lhs.components(separatedBy: "_").first?.replacingOccurrences(of: "cheat", with: "") ?? ""
                    if let idx = Int(numStr) {
                        var cur = parsed[idx] ?? ("Cheat #\(idx)", "")
                        if lhs.hasSuffix("_desc") { cur.desc = rhs }
                        if lhs.hasSuffix("_code") { cur.code = rhs }
                        parsed[idx] = cur
                    }
                }
            }
            let imported = parsed.keys.sorted().compactMap { k -> LibretroCheatCode? in
                guard let v = parsed[k], !v.code.isEmpty else { return nil }
                return LibretroCheatCode(name: v.desc.isEmpty ? "Cheat #\(k)" : v.desc, code: v.code, enabled: false)
            }
            await MainActor.run {
                isFetchingOnline = false
                let existingCodes = Set(cheats.map(\.code))
                let allFresh = imported.filter { !existingCodes.contains($0.code) }
                let fresh = allFresh.prefix(40)
                if imported.isEmpty {
                    onlineStatus = "Found \(path), but 0 valid codes."
                } else if fresh.isEmpty {
                    onlineStatus = "Cheats from \(path) are already added."
                } else {
                    cheats.append(contentsOf: fresh)
                    saveAndApply()
                    let moreNote = allFresh.count > 40 ? " (first 40 of \(allFresh.count))" : ""
                    onlineStatus = "Imported \(fresh.count) cheats\(moreNote) from \(path)!"
                }
            }
        } catch {
            EngineLogger.shared.log("[Cheats] Online search failed: \(error.localizedDescription)")
            await finishOnlineFetch(status: "Search failed: \(error.localizedDescription)")
        }
    }

    @MainActor
    private func finishOnlineFetch(status: String) {
        isFetchingOnline = false
        onlineStatus = status
    }
}
