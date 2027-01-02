import SwiftUI
import UniformTypeIdentifiers

struct GamepadMappingView: View {
    @Binding var mappings: [GamepadMapping]
    var selectedStyle: Binding<ControlStyle>? = nil
    var directionalStyle: Binding<DirectionalStyle>? = nil
    var opacity: Binding<Double>? = nil
    var scale: Binding<Double>? = nil
    var autoDetectAction: (() -> DetectedKeyProfile)? = nil
    var onClose: (() -> Void)? = nil
    @State private var detectedBanner: String?
    @State private var showImportProfile = false
    @Environment(\.dismiss) private var dismiss

    private var missingSlots: [GamepadSlot] {
        let used = Set(mappings.map { $0.slot })
        return GamepadSlot.allCases.filter { !used.contains($0) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Text("Tap a mapped key to change it, pick a preset, or add/remove buttons below.")
                    .font(.subheadline)
                    .lineLimit(2)
                    .foregroundStyle(.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    .padding(.bottom, 10)

                // Live Controller Skin + D-Pad/Stick Switcher (when opened in-game)
                if let selectedStyle {
                    VStack(spacing: 8) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(ControlStyle.allCases) { style in
                                    Button {
                                        selectedStyle.wrappedValue = style
                                    } label: {
                                        Text(style.shortTitle)
                                            .font(.caption2.weight(.bold))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                            .foregroundStyle(selectedStyle.wrappedValue == style ? .black : .white)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(selectedStyle.wrappedValue == style ? Color.cyan : Color.white.opacity(0.1), in: Capsule())
                                            .contentShape(Capsule())
                                    }
                                    .buttonStyle(TactilePressStyle(scale: 0.94))
                                    .accessibilityAddTraits(selectedStyle.wrappedValue == style ? .isSelected : [])
                                    .accessibilityHint("Applies \(style.rawValue) controller layout")
                                }
                            }
                            .padding(.horizontal, 16)
                        }

                        if let directionalStyle {
                            Picker("Directional", selection: directionalStyle) {
                                ForEach(DirectionalStyle.allCases) { dir in
                                    Text(dir.shortTitle).tag(dir)
                                }
                            }
                            .pickerStyle(.segmented)
                            .accessibilityLabel("Directional control style")
                            .accessibilityHint("Switches between D-Pad and Analog Stick")
                            .padding(.horizontal, 16)
                        }

                        if let opacity, let scale {
                            HStack(spacing: 14) {
                                HStack(spacing: 6) {
                                    Text("Alpha \(Int(opacity.wrappedValue * 100))%")
                                        .font(.caption2.weight(.semibold).monospacedDigit())
                                        .lineLimit(1)
                                        .foregroundStyle(.white.opacity(0.65))
                                        .accessibilityHidden(true)
                                    Slider(value: opacity, in: 0.2...1.0)
                                        .tint(.cyan)
                                        .accessibilityLabel("Controls opacity")
                                        .accessibilityValue("\(Int(opacity.wrappedValue * 100)) percent")
                                }
                                HStack(spacing: 6) {
                                    Text("Size \(Int(scale.wrappedValue * 100))%")
                                        .font(.caption2.weight(.semibold).monospacedDigit())
                                        .lineLimit(1)
                                        .foregroundStyle(.white.opacity(0.65))
                                        .accessibilityHidden(true)
                                    Slider(value: scale, in: 0.7...1.35)
                                        .tint(.cyan)
                                        .accessibilityLabel("Controls scale")
                                        .accessibilityValue("\(Int(scale.wrappedValue * 100)) percent")
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                    .padding(.bottom, 8)
                }

                // Quick Layout Presets (Auto-Detect / RPG Maker / Action / Visual Novel)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if let autoDetectAction {
                            Button {
                                let profile = autoDetectAction()
                                mappings = profile.mappings
                                detectedBanner = "Auto-mapped: \(profile.profileName) — \(profile.reason)"
                            } label: {
                                Label("Auto-Detect", systemImage: "wand.and.stars")
                                    .font(.caption.weight(.bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Color.cyan, in: Capsule())
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityHint("Automatically detects best key bindings for this game")
                        }
                        ForEach(MappingPreset.allCases) { preset in
                            Button {
                                mappings = preset.mappings
                                detectedBanner = "Applied \(preset.rawValue) preset"
                            } label: {
                                Text(preset.rawValue)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Color.white.opacity(0.14), in: Capsule())
                                    .overlay(Capsule().stroke(Color.white.opacity(0.22), lineWidth: 0.7))
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityHint("Applies \(preset.rawValue) button mapping preset")
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 8)

                if let detectedBanner {
                    Text(detectedBanner)
                        .font(.caption2.weight(.semibold))
                        .lineLimit(2)
                        .foregroundStyle(.cyan)
                        .accessibilityAddTraits(.updatesFrequently)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 6)
                        .task(id: detectedBanner) {
                            let current = detectedBanner
                            try? await Task.sleep(nanoseconds: 2_500_000_000)
                            if self.detectedBanner == current {
                                self.detectedBanner = nil
                            }
                        }
                }

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 10) {
                        ForEach(mappings) { item in
                            HStack(spacing: 12) {
                                Text(item.slot.displayName)
                                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .foregroundStyle(.white.opacity(0.88))
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                Menu {
                                    ForEach(KeyBinding.allKeys) { keyOption in
                                        Button {
                                            updateBinding(for: item.slot, to: keyOption)
                                        } label: {
                                            HStack {
                                                Text(keyOption.label)
                                                if keyOption.label == item.binding.label {
                                                    Image(systemName: "checkmark")
                                                }
                                            }
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(item.binding.label)
                                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                        Image(systemName: "chevron.down")
                                            .font(.system(size: 9, weight: .bold))
                                            .accessibilityHidden(true)
                                    }
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                                    .contentShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .accessibilityLabel("Select key for \(item.slot.displayName), currently \(item.binding.label)")
                                .accessibilityHint("Double tap to choose a key for \(item.slot.displayName)")

                                Button {
                                    removeSlot(item.slot)
                                } label: {
                                    Text("REMOVE")
                                        .font(.system(size: 11, weight: .bold))
                                        .lineLimit(1)
                                        .foregroundStyle(.red.opacity(0.95))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 7)
                                        .background(Color.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                                        .contentShape(RoundedRectangle(cornerRadius: 8))
                                        .fixedSize()
                                }
                                .accessibilityLabel("Remove \(item.slot.displayName) mapping")
                                .accessibilityHint("Removes this button from the active mapping list")
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.08), lineWidth: 0.7))
                        }

                        if !missingSlots.isEmpty {
                            Menu {
                                ForEach(missingSlots) { slot in
                                    Button("Add \(slot.displayName)") {
                                        mappings.append(GamepadMapping(slot: slot, binding: .enter))
                                    }
                                }
                            } label: {
                                Label("Add Missing Button", systemImage: "plus.circle.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .foregroundStyle(.cyan)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(Color.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.cyan.opacity(0.35), lineWidth: 0.8))
                                    .contentShape(RoundedRectangle(cornerRadius: 14))
                            }
                            .accessibilityHint("Adds an unmapped gamepad slot")
                            .padding(.top, 4)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }

                // Bottom Action Bar
                HStack(spacing: 10) {
                    if let exportURL = exportProfileURL() {
                        ShareLink(item: exportURL) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.cyan)
                                .frame(width: 44, height: 42)
                                .background(Color.cyan.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                                .contentShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .accessibilityLabel("Export controller mapping profile")
                        .accessibilityHint("Shares current mappings as a JSON file")
                    }

                    Button {
                        showImportProfile = true
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.cyan)
                            .frame(width: 44, height: 42)
                            .background(Color.cyan.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                            .contentShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.92))
                    .accessibilityLabel("Import controller mapping profile")
                    .accessibilityHint("Loads button mappings from a JSON file")

                    Button {
                        mappings = GamepadMapping.defaultMappings
                        detectedBanner = "Reset to default mappings ✓"
                    } label: {
                        Text("RESET")
                            .font(.subheadline.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                            .contentShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.96))
                    .accessibilityHint("Restores default controller key mappings")

                    Button {
                        if let onClose { onClose() } else { dismiss() }
                    } label: {
                        Text("CLOSE")
                            .font(.subheadline.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
                            .contentShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.96))
                    .accessibilityHint("Saves and closes button mapping editor")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(Color(red: 0.08, green: 0.08, blue: 0.11))
            }
            .background(Color(red: 0.055, green: 0.055, blue: 0.075).ignoresSafeArea())
            .navigationTitle("Gamepad Mapping")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        mappings = GamepadMapping.defaultMappings
                        detectedBanner = "Reset to default mappings ✓"
                    } label: {
                        Text("Reset")
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.orange)
                            .contentShape(Rectangle())
                            .buttonStyle(TactilePressStyle(scale: 0.96))
                    .accessibilityHint("Restores default controller key mappings")
                    }
                }
                if let onClose {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: onClose) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.white.opacity(0.7))
                                .contentShape(Circle())
                        }
                        .accessibilityLabel("Close Gamepad Mapping")
                        .accessibilityHint("Saves and dismisses the mapping editor")
                    }
                }
            }
            .sheet(isPresented: $showImportProfile) {
                JSONFileDocumentPicker { url in
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let data = try Data(contentsOf: url)
                        if let unique = GamepadMapping.decodeUniqueMappings(from: data) {
                            mappings = unique
                            detectedBanner = "Imported \(unique.count) button mappings from \(url.lastPathComponent)"
                        } else {
                            detectedBanner = "Invalid mapping profile JSON."
                        }
                    } catch {
                        EngineLogger.shared.log("[Mapping] Failed reading profile JSON: \(error.localizedDescription)")
                        detectedBanner = "Failed to read \(url.lastPathComponent)."
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func exportProfileURL() -> URL? {
        guard let data = try? JSONEncoder().encode(mappings) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PocketRealm-Controls.json")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            EngineLogger.shared.log("[Mapping] Export failed: \(error.localizedDescription)")
            return nil
        }
    }

    private func updateBinding(for slot: GamepadSlot, to newBinding: KeyBinding) {
        if let idx = mappings.firstIndex(where: { $0.slot == slot }) {
            mappings[idx].binding = newBinding
        }
    }

    private func removeSlot(_ slot: GamepadSlot) {
        mappings.removeAll { $0.slot == slot }
    }
}

struct JSONFileDocumentPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let types: [UTType] = [.json, .item, .data]
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL) -> Void
        init(onPick: @escaping (URL) -> Void) { self.onPick = onPick }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let url = urls.first {
                onPick(url)
            }
        }
    }
}
