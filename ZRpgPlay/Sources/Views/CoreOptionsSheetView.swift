import SwiftUI

struct CoreOptionsSheetView: View {
    let gameTitle: String
    @Environment(\.dismiss) private var dismiss
    @State private var options: [CoreOptionItem] = []
    @State private var searchText: String = ""
    @State private var statusMessage: String?

    private var filteredOptions: [CoreOptionItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return options }
        return options.filter {
            $0.desc.localizedCaseInsensitiveContains(q) || $0.key.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if options.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 36))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text("No Core Options Available")
                            .font(.headline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.9)
                            .accessibilityAddTraits(.isHeader)
                        Text("Launch the game first so the active libretro core registers its graphics, resolution, and audio options.")
                            .font(.caption)
                            .lineLimit(4)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        Section {
                            if let statusMessage {
                                Text(statusMessage)
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(2)
                                    .foregroundStyle(.green)
                                    .accessibilityAddTraits(.updatesFrequently)
                            }
                            ForEach(filteredOptions) { option in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(option.desc)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(2)
                                    Text(option.key)
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                    if !option.values.isEmpty {
                                        Picker(option.desc, selection: Binding(
                                            get: { option.value },
                                            set: { newVal in
                                                NativeEngineBridge.setLibretroOption(key: option.key, value: newVal)
                                                if let idx = options.firstIndex(where: { $0.key == option.key }) {
                                                    options[idx].value = newVal
                                                }
                                                statusMessage = "\(option.desc) → \(newVal)"
                                            }
                                        )) {
                                            ForEach(option.values, id: \.self) { val in
                                                Text(val).tag(val)
                                            }
                                        }
                                        .pickerStyle(.menu)
                                        .labelsHidden()
                                        .accessibilityValue(option.value)
                                        .accessibilityHint("Double tap to choose a value for \(option.desc)")
                                    }
                                }
                                .padding(.vertical, 4)
                                .accessibilityElement(children: .combine)
                            }
                        } header: {
                            Text(gameTitle)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                    }
                    .searchable(text: $searchText, prompt: "Filter resolution, widescreen, audio…")
                }
            }
            .navigationTitle(options.isEmpty ? "Core Options" : "Core Options (\(options.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button {
                        options = NativeEngineBridge.getLibretroOptions()
                        statusMessage = options.isEmpty ? nil : "Refreshed \(options.count) options"
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.92))
                    .accessibilityLabel("Refresh Core Options")
                    .accessibilityHint("Reloads options from the active libretro core")
                    if !options.isEmpty {
                        Button {
                            let dump = options.map { "\($0.key)=\($0.value)" }.joined(separator: "\n")
                            UIPasteboard.general.string = dump
                            statusMessage = "Copied \(options.count) options ✓"
                        } label: {
                            Image(systemName: "doc.on.doc")
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.92))
                        .accessibilityLabel("Copy All Core Options")
                        .accessibilityHint("Copies all current core option key-value pairs to clipboard")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .buttonStyle(TactilePressStyle(scale: 0.94))
                        .accessibilityHint("Closes core options")
                }
            }
            .task(id: statusMessage) {
                guard let current = statusMessage else { return }
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                if statusMessage == current {
                    statusMessage = nil
                }
            }
            .onAppear {
                options = NativeEngineBridge.getLibretroOptions()
            }
        }
    }
}
