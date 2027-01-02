import SwiftUI
import UniformTypeIdentifiers

struct AssignSkinView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedEngine: GameEngine = .rpgMakerMV
    @State private var isLandscapePreview = false
    @State private var previewingStyle: ControlStyle?
    @State private var showSkinImporter = false
    @State private var importStatus: String?

    private var assignedStyle: ControlStyle {
        store.controlConfig.engineSkins[selectedEngine.rawValue] ?? ControlStyle.recommended(for: selectedEngine)
    }

    private static let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                // Header: Engine dropdown picker + Subtitle + Close X
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Menu {
                            ForEach(GameEngine.allCases) { eng in
                                let hasCustom = store.controlConfig.engineSkins[eng.rawValue] != nil
                                Button {
                                    withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.8)) {
                                        selectedEngine = eng
                                    }
                                } label: {
                                    Label(
                                        hasCustom ? "\(eng.displayName) (Custom)" : eng.displayName,
                                        systemImage: selectedEngine == eng ? "checkmark" : (hasCustom ? "star.fill" : "gamecontroller")
                                    )
                                }
                            }
                            Divider()
                            Button {
                                let styleToApply = assignedStyle
                                for eng in GameEngine.allCases {
                                    store.controlConfig.engineSkins[eng.rawValue] = styleToApply
                                }
                                importStatus = "Applied \(styleToApply.shortTitle) skin to all engines ✓"
                            } label: {
                                Label("Apply \(assignedStyle.shortTitle) to All Engines", systemImage: "square.stack.3d.up.fill")
                            }
                            if !store.controlConfig.engineSkins.isEmpty {
                                Button(role: .destructive) {
                                    store.controlConfig.engineSkins.removeAll()
                                    importStatus = "Reset all engine skins to recommended defaults."
                                } label: {
                                    Label("Reset All Engine Skins", systemImage: "arrow.counterclockwise")
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text(selectedEngine.rawValue)
                                    .font(.title3.weight(.bold))
                                    .lineLimit(1)
                                    .foregroundStyle(.white)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white.opacity(0.75))
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityHint("Selects which game engine to assign a skin for")
                        Text("Assign a controller skin for \(selectedEngine.displayName)")
                            .font(.caption)
                            .lineLimit(1)
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    Spacer()

                    if store.controlConfig.engineSkins[selectedEngine.rawValue] != nil {
                        Button {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.8)) {
                                store.controlConfig.engineSkins.removeValue(forKey: selectedEngine.rawValue)
                                importStatus = "Reset \(selectedEngine.rawValue) skin to recommended default."
                            }
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.85))
                                .frame(width: 34, height: 34)
                                .background(Color.white.opacity(0.1), in: Circle())
                                .contentShape(Circle())
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.92))
                        .accessibilityLabel("Reset \(selectedEngine.rawValue) skin")
                        .accessibilityHint("Restores the recommended default skin for this engine")
                    }

                    Button {
                        showSkinImporter = true
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .frame(width: 34, height: 34)
                            .background(Color.white.opacity(0.1), in: Circle())
                            .contentShape(Circle())
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.92))
                    .accessibilityLabel("Import Custom Skin")
                    .accessibilityHint("Imports a custom controller skin JSON file")

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Color.white.opacity(0.12), in: Circle())
                            .contentShape(Circle())
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.92))
                    .accessibilityLabel("Close skin picker")
                    .accessibilityHint("Closes the Assign Skin sheet")
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                // Portrait / Landscape segmented capsule
                HStack(spacing: 0) {
                    orientationTab(title: "Portrait", active: !isLandscapePreview) {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.8)) { isLandscapePreview = false }
                    }
                    orientationTab(title: "Landscape", active: isLandscapePreview) {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.8)) { isLandscapePreview = true }
                    }
                }
                .padding(3)
                .background(Color.white.opacity(0.08), in: Capsule())
                .padding(.horizontal, 16)

                if let importStatus {
                    Text(importStatus)
                        .font(.caption.weight(.semibold))
                        .lineLimit(2)
                        .foregroundStyle(.cyan)
                        .accessibilityAddTraits(.updatesFrequently)
                        .padding(.horizontal, 16)
                }

                // 2-Column Skin Cards Grid (Manic EMU style)
                ScrollView(showsIndicators: false) {
                    LazyVGrid(columns: Self.columns, spacing: 12) {
                        ForEach(ControlStyle.allCases) { style in
                            let isSelected = assignedStyle == style
                            skinCard(style: style, isSelected: isSelected)
                        }

                        // "+ New Skin" card (import custom mapping JSON)
                        Button {
                            showSkinImporter = true
                        } label: {
                            VStack(spacing: 10) {
                                Image(systemName: "plus.circle.fill")
                                    .font(.title)
                                    .foregroundStyle(.white.opacity(0.65))
                                    .accessibilityHidden(true)
                                Text("New Skin")
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                    .foregroundStyle(.white.opacity(0.7))
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: isLandscapePreview ? 126 : 210)
                            .background(Color(red: 0.08, green: 0.08, blue: 0.1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.96))
                        .accessibilityHint("Imports a custom controller mapping JSON file")
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
                }
            }
            .background(Color(red: 0.055, green: 0.055, blue: 0.075).ignoresSafeArea())
            .sheet(item: $previewingStyle) { style in
                SkinFullscreenPreview(
                    style: style,
                    engine: selectedEngine,
                    isLandscape: isLandscapePreview,
                    isAssigned: assignedStyle == style,
                    onAssign: {
                        store.controlConfig.engineSkins[selectedEngine.rawValue] = style
                        previewingStyle = nil
                    }
                )
            }
            .sheet(isPresented: $showSkinImporter) {
                JSONFileDocumentPicker { url in
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let data = try Data(contentsOf: url)
                        if let unique = GamepadMapping.decodeUniqueMappings(from: data) {
                            store.controlConfig.buttonMappings = unique
                            importStatus = "Imported \(unique.count) bindings from \(url.lastPathComponent)"
                        } else {
                            importStatus = "Drop a valid PocketRealm controller .json file."
                        }
                    } catch {
                        EngineLogger.shared.log("[AssignSkin] Failed reading skin JSON: \(error.localizedDescription)")
                        importStatus = "Failed to read \(url.lastPathComponent)."
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func orientationTab(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(active ? .white : .white.opacity(0.55))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(active ? Color(red: 0.24, green: 0.24, blue: 0.28) : Color.clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(TactilePressStyle(scale: 0.96))
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityHint("Previews skins in \(title.lowercased()) orientation")
    }

    private func skinCard(style: ControlStyle, isSelected: Bool) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.78)) {
                store.controlConfig.engineSkins[selectedEngine.rawValue] = style
            }
        } label: {
            ZStack {
                VStack(spacing: 8) {
                    // Black screen area mockup
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.black)
                        .frame(height: isLandscapePreview ? 50 : 74)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.6)
                        )
                        .padding(.horizontal, 10)
                        .padding(.top, 10)

                    // Mini controller graphic
                    HStack {
                        if store.controlConfig.directionalStyle == .joystick {
                            Circle()
                                .strokeBorder(isSelected ? store.themeConfig.accent.startColor : Color.white.opacity(0.45), lineWidth: 1.5)
                                .frame(width: 34, height: 34)
                                .overlay(Circle().fill(Color.white.opacity(0.22)).frame(width: 14, height: 14))
                                .accessibilityHidden(true)
                        } else {
                            Image(systemName: "dpad.fill")
                                .font(.system(size: 32))
                                .foregroundStyle(isSelected ? store.themeConfig.accent.startColor : .white.opacity(0.55))
                                .accessibilityHidden(true)
                        }
                        Spacer()
                        VStack(spacing: 3) {
                            Circle().strokeBorder(Color.white.opacity(0.55), lineWidth: 1).frame(width: 12, height: 12)
                            HStack(spacing: 8) {
                                Circle().strokeBorder(Color.white.opacity(0.55), lineWidth: 1).frame(width: 12, height: 12)
                                Circle().strokeBorder(Color.white.opacity(0.55), lineWidth: 1).frame(width: 12, height: 12)
                            }
                            Circle().strokeBorder(Color.white.opacity(0.55), lineWidth: 1).frame(width: 12, height: 12)
                        }
                    }
                    .padding(.horizontal, 14)

                    Spacer(minLength: 4)

                    // Footer name + active check
                    HStack(spacing: 4) {
                        Text(style.shortTitle)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption2)
                                .foregroundStyle(store.themeConfig.accent.startColor)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.bottom, 10)
                }
                .accessibilityHidden(true)

                // Centered frosted "Preview" pill (Manic EMU style)
                Button {
                    previewingStyle = style
                } label: {
                    Label("Preview", systemImage: "arrow.up.left.and.arrow.down.right")
                        .font(.caption2.weight(.bold))
                        .lineLimit(1)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 0.7))
                        .contentShape(Capsule())
                }
                .buttonStyle(TactilePressStyle(scale: 0.92))
                .accessibilityLabel("Preview \(style.shortTitle) skin")
                .accessibilityHint("Opens a full-screen preview of this controller layout")
            }
            .frame(maxWidth: .infinity)
            .frame(height: isLandscapePreview ? 126 : 210)
            .background(
                style == .dockedDeck || style == .crystalEdge
                    ? Color(red: 0.14, green: 0.14, blue: 0.18)
                    : Color(red: 0.08, green: 0.08, blue: 0.11),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isSelected ? store.themeConfig.accent.startColor : Color.white.opacity(0.1), lineWidth: isSelected ? 2 : 0.8)
            )
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(TactilePressStyle(scale: 0.96))
        .accessibilityLabel("\(style.rawValue) skin\(isSelected ? ", selected" : "")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint("Assigns \(style.rawValue) controller skin to \(selectedEngine.displayName)")
    }
}

private struct SkinFullscreenPreview: View {
    let style: ControlStyle
    let engine: GameEngine
    let isLandscape: Bool
    let isAssigned: Bool
    let onAssign: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                LayoutPreviewCard(style: style, directional: .dpad, accent: .purple)
                    .scaleEffect(1.08)
                    .padding(.top, 20)

                Text(style.rawValue)
                    .font(.title3.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .accessibilityAddTraits(.isHeader)
                    .foregroundStyle(.white)
                Text("Recommended for \(engine.displayName) in \(isLandscape ? "Landscape" : "Portrait").")
                    .font(.caption)
                    .lineLimit(2)
                    .foregroundStyle(.white.opacity(0.65))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                Button(isAssigned ? "Assigned to \(engine.rawValue)" : "Assign to \(engine.rawValue)") {
                    onAssign()
                }
                .font(.subheadline.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(isAssigned ? Color.green.opacity(0.75) : Color.cyan, in: RoundedRectangle(cornerRadius: 14))
                .contentShape(RoundedRectangle(cornerRadius: 14))
                .buttonStyle(TactilePressStyle(scale: 0.96))
                .accessibilityHint("Applies this skin to \(engine.displayName)")
                .padding(.horizontal, 24)

                Spacer()
            }
            .background(Color(red: 0.055, green: 0.055, blue: 0.075).ignoresSafeArea())
            .navigationTitle("Skin Preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .accessibilityHint("Closes skin preview")
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
