import SwiftUI

struct SmokeTestItem: Identifiable, Sendable {
    let id: String
    let title: String
    let detail: String
    let category: String
}

struct SmokeTestGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("zrpg.smokeTest.checked.v1") private var checkedRaw: String = ""
    @State private var copiedReport = false

    private static let items: [SmokeTestItem] = [
        SmokeTestItem(id: "mv_encrypt", title: "Encrypted RPG Maker MV/MZ Game", detail: "Confirm title screen loads, no 'Header is wrong' error, and .rpgmvo/.rpgmvm audio plays cleanly.", category: "Core Engines"),
        SmokeTestItem(id: "automap", title: "Auto-Detected Key Mapping", detail: "Check launch toast shows 'Keys: …' and A = OK / B = ESC / X = RUN / Y = SKIP work in menus.", category: "Controls"),
        SmokeTestItem(id: "layouts", title: "Controller Layouts & Analog Stick", detail: "Switch layouts in Pause Menu & verify D-Pad / Analog Stick works in every layout.", category: "Controls"),
        SmokeTestItem(id: "quicksave", title: "Quick Save & Quick Load", detail: "Use Quick Save & Quick Load in Pause Menu and confirm Slot 1 restores cleanly.", category: "Saves"),
        SmokeTestItem(id: "autobackup", title: "Auto-Backup Saves on Exit", detail: "Exit a game with saves and verify a timestamped .zip appears under Files → On My iPhone → PocketRealm → Backups.", category: "Saves"),
        SmokeTestItem(id: "mkxpz", title: "RPG Maker XP / VX / VX Ace (mkxp-z)", detail: "Launch an XP/VX/VXA game, confirm mkxp.json generates, and test virtual pad + direct touch.", category: "Native Engines"),
        SmokeTestItem(id: "cheats", title: "Cheat Studio (Items, Party & Switches)", detail: "Open Cheats in-game, pin items, edit party stats/levels, toggle named switches, and verify God Mode.", category: "Gameplay"),
        SmokeTestItem(id: "trackpad", title: "Trackpad Mode & Hold-Lock Keys", detail: "In mkxp-z, switch mouse mode to Trackpad for drag cursor + tap-to-click, and toggle SHIFT/CTRL hold locks.", category: "Controls"),
        SmokeTestItem(id: "orientation", title: "Portrait ↔ Landscape Orientation Switch", detail: "Rotate device between portrait and landscape while playing mkxp-z and confirm smooth resize without crash.", category: "Native Engines"),
        SmokeTestItem(id: "diag", title: "Diagnostic Report Export", detail: "Open Debug Log inside a game and tap 'Report' to copy/share a Discord-ready diagnostic log.", category: "Support")
    ]

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "3.0.0"
    }

    private var checkedSet: Set<String> {
        Set(checkedRaw.split(separator: ",").map(String.init))
    }

    private var checkedCount: Int {
        Self.items.filter { checkedSet.contains($0.id) }.count
    }

    private func toggle(_ id: String) {
        var set = checkedSet
        if set.contains(id) { set.remove(id) } else { set.insert(id) }
        checkedRaw = set.sorted().joined(separator: ",")
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Progress")
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .accessibilityAddTraits(.isHeader)
                                .foregroundStyle(.secondary)
                            Text("\(checkedCount) / \(Self.items.count) verified on device")
                                .font(.headline.weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        Spacer()
                        ProgressView(value: Double(checkedCount), total: Double(Self.items.count))
                            .frame(width: 90)
                            .tint(.cyan)
                            .accessibilityLabel("Checklist completion")
                            .accessibilityValue("\(checkedCount) of \(Self.items.count) verified")
                    }
                    .padding(.vertical, 4)
                }

                Section("Real-Device Checklist (v\(appVersion))") {
                    ForEach(Self.items) { item in
                        let isDone = checkedSet.contains(item.id)
                        Button {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.8)) {
                                toggle(item.id)
                            }
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(isDone ? .green : .secondary)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(2)
                                        .minimumScaleFactor(0.85)
                                        .foregroundStyle(.primary)
                                    Text(item.detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(item.category)
                                        .font(.caption2.weight(.bold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .foregroundStyle(.cyan)
                                        .padding(.top, 2)
                                }
                            }
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.96))
                        .accessibilityAddTraits(isDone ? .isSelected : [])
                        .accessibilityHint(isDone ? "Double tap to mark unverified" : "Double tap to mark verified")
                    }
                }

                Section {
                    Button("Reset Checklist", role: .destructive) {
                        checkedRaw = ""
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .accessibilityHint("Unchecks all smoke-test checklist items")
                }
            }
            .navigationTitle("Smoke-Test Guide")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(copiedReport ? "Copied!" : "Copy Report") {
                        let lines = Self.items.map { item in
                            let mark = checkedSet.contains(item.id) ? "✓" : " "
                            return "[\(mark)] \(item.title)"
                        }
                        let header = "PocketRealm v\(appVersion) (\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)) Smoke Test: \(checkedCount)/\(Self.items.count)"
                        UIPasteboard.general.string = ([header] + lines).joined(separator: "\n")
                        copiedReport = true
                    }
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .task(id: copiedReport) {
                        guard copiedReport else { return }
                        try? await Task.sleep(nanoseconds: 2_000_000_000)
                        copiedReport = false
                    }
                    .accessibilityLabel("Copy smoke-test report")
                    .accessibilityHint("Copies the device smoke-test checklist results to clipboard")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .buttonStyle(TactilePressStyle(scale: 0.94))
                        .accessibilityHint("Closes Smoke-Test Guide")
                }
            }
        }
    }
}
