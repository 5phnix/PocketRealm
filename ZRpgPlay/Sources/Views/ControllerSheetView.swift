import SwiftUI
import GameController

struct ControllerSheetView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showMappingSheet = false
    @State private var connectedControllers: [GCController] = GCController.controllers()
    @State private var resetFeedback: String?

    private static let physicalButtons: [(name: String, defaultSlot: GamepadSlot)] = [
        ("A", .a), ("B", .b), ("X", .x), ("Y", .y),
        ("L1", .l1), ("R1", .r1), ("L2", .l2), ("R2", .r2),
        ("Start", .start), ("Select", .select)
    ]
    private static let visibilityColumns = [GridItem(.adaptive(minimum: 80))]
    private static let visibilitySlots: [GamepadSlot] = [.l1, .r1, .l2, .r2, .x, .y, .a, .b, .select, .start]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // Connected Hardware Controllers
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(store.themeConfig.accent.previewGradient.opacity(0.22))
                                .frame(width: 72, height: 72)
                            Image(systemName: "gamecontroller.fill")
                                .font(.system(size: 32))
                                .foregroundStyle(.white)
                        }
                        .accessibilityHidden(true)

                        if let controller = connectedControllers.first {
                            Text(controller.vendorName ?? "Controller Connected")
                                .font(.headline.weight(.bold))
                                .lineLimit(1)
                                .foregroundStyle(.white)
                            if connectedControllers.count > 1 {
                                VStack(spacing: 4) {
                                    ForEach(Array(connectedControllers.enumerated()), id: \.offset) { idx, pad in
                                        let bat = pad.battery.map { " • \(Int($0.batteryLevel * 100))%" } ?? ""
                                        Text("P\(idx + 1): \(pad.vendorName ?? "Controller")\(bat)")
                                            .font(.caption2.weight(.semibold))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                            .foregroundStyle(.white.opacity(0.75))
                                    }
                                }
                            } else if let battery = controller.battery {
                                Text("Ready • Battery \(Int(battery.batteryLevel * 100))%")
                                    .font(.caption)
                                    .foregroundStyle(.green)
                            } else {
                                Text("Ready for gameplay")
                                    .font(.caption)
                                    .lineLimit(1)
                                    .foregroundStyle(.green)
                            }
                        } else {
                            Text("Touch Controls Active")
                                .font(.headline.weight(.bold))
                                .lineLimit(1)
                                .foregroundStyle(.white)
                            Text("Pair any Xbox, PlayStation, Backbone, or MFi Bluetooth controller to play physically.")
                                .font(.caption)
                                .lineLimit(2)
                                .foregroundStyle(.white.opacity(0.6))
                                .multilineTextAlignment(.center)
                            Button("Scan for Controllers") {
                                GCController.startWirelessControllerDiscovery {
                                    connectedControllers = GCController.controllers()
                                }
                            }
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Color.white.opacity(0.12), in: Capsule())
                            .contentShape(Capsule())
                            .foregroundStyle(.white)
                            .buttonStyle(TactilePressStyle(scale: 0.95))
                            .accessibilityHint("Starts Bluetooth wireless controller discovery")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(20)
                    .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                    // Quick Control Options
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Touch Controls")
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .foregroundStyle(.white.opacity(0.55))
                            .textCase(.uppercase)
                            .accessibilityAddTraits(.isHeader)

                        LayoutPreviewCard(
                            style: store.controlConfig.style,
                            directional: store.controlConfig.directionalStyle,
                            accent: store.themeConfig.accent.startColor
                        )

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(ControlStyle.allCases) { style in
                                    Button {
                                        withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.74)) {
                                            store.controlConfig.autoLayoutByEngine = false
                                            store.controlConfig.style = style
                                        }
                                    } label: {
                                        Text(style.shortTitle)
                                            .font(.caption.weight(.semibold))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 7)
                                            .background(
                                                store.controlConfig.style == style
                                                    ? store.themeConfig.accent.startColor.opacity(0.35)
                                                    : Color.white.opacity(0.08),
                                                in: Capsule()
                                            )
                                            .overlay(
                                                Capsule().strokeBorder(
                                                    store.controlConfig.style == style
                                                        ? store.themeConfig.accent.startColor
                                                        : Color.white.opacity(0.18),
                                                    lineWidth: 1
                                                )
                                            )
                                            .foregroundStyle(.white)
                                            .contentShape(Capsule())
                                    }
                                    .buttonStyle(TactilePressStyle(scale: 0.92))
                                    .accessibilityAddTraits(store.controlConfig.style == style ? .isSelected : [])
                                    .accessibilityHint("Applies \(style.rawValue) controller layout")
                                }
                            }
                        }

                        Picker("Direction", selection: $store.controlConfig.directionalStyle) {
                            ForEach(DirectionalStyle.allCases) { dir in
                                Text(dir.shortTitle).tag(dir)
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel("Directional control style")
                        .accessibilityHint("Switches between D-Pad and Analog Stick")

                        Picker("Rotation", selection: $store.controlConfig.orientationMode) {
                            ForEach(OrientationMode.allCases) { mode in
                                Text(mode.shortTitle).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel("Screen orientation mode")
                        .accessibilityHint("Sets Auto, Portrait, or Landscape orientation lock")

                        Toggle("Hide Pad on Bluetooth Controller", isOn: $store.controlConfig.hideOnController)
                            .accessibilityHint("Hides virtual buttons when a physical controller is connected")
                        Toggle("Show Action Labels (OK / ESC / RUN)", isOn: $store.controlConfig.showActionLabels)
                            .accessibilityHint("Shows RPG action names instead of raw key labels")
                        Toggle("Auto-Detect Key Mappings", isOn: $store.controlConfig.autoDetectMappings)
                            .accessibilityHint("Automatically detects best key bindings from game files")
                        Toggle("Swap Physical A↔B / X↔Y", isOn: $store.controlConfig.swapPhysicalABXY)
                            .accessibilityHint("Swaps Nintendo and Xbox face button layout for physical controllers")
                        Toggle("Compact Portrait Grip", isOn: $store.controlConfig.compactPortraitGrip)
                            .accessibilityHint("Pulls virtual buttons closer together for one-handed portrait play")
                        Toggle("Macro Combo Buttons (L1+R1 / A+B)", isOn: $store.controlConfig.macroButtonsEnabled)
                            .accessibilityHint("Adds two-button combo macro pills to the overlay")
                        Toggle("Auto-Load Last Save State", isOn: $store.controlConfig.autoLoadLastState)
                            .accessibilityHint("Automatically loads slot 0 auto-save when launching a game")

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Stick Deadzone: \(Int(store.controlConfig.stickDeadzone * 100))%")
                                .font(.caption)
                                .accessibilityHidden(true)
                            Slider(value: $store.controlConfig.stickDeadzone, in: 0.0...0.40, step: 0.02)
                                .accessibilityLabel("Stick deadzone")
                                .accessibilityValue("\(Int(store.controlConfig.stickDeadzone * 100)) percent")
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Stick Sensitivity: \(String(format: "%.1fx", store.controlConfig.stickSensitivity))")
                                .font(.caption)
                                .accessibilityHidden(true)
                            Slider(value: $store.controlConfig.stickSensitivity, in: 0.5...1.8, step: 0.1)
                                .accessibilityLabel("Stick sensitivity")
                                .accessibilityValue(String(format: "%.1fx", store.controlConfig.stickSensitivity))
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Button Size: \(String(format: "%.1fx", store.controlConfig.buttonScale))")
                                .font(.caption)
                                .accessibilityHidden(true)
                            Slider(value: $store.controlConfig.buttonScale, in: 0.7...1.5, step: 0.1)
                                .accessibilityLabel("Button size")
                                .accessibilityValue(String(format: "%.1fx", store.controlConfig.buttonScale))
                        }

                        Divider().padding(.vertical, 4)

                        HStack {
                            Text("Physical Controller Button Remapper")
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(.secondary)
                                .accessibilityAddTraits(.isHeader)
                            Spacer()
                            if !store.controlConfig.physicalRemap.isEmpty {
                                Button("Reset") {
                                    store.controlConfig.physicalRemap.removeAll()
                                }
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                                .foregroundStyle(.cyan)
                                .accessibilityLabel("Reset physical button remapping")
                                .accessibilityHint("Restores default physical controller button mappings")
                            }
                        }

                        ForEach(Self.physicalButtons, id: \.name) { entry in
                            HStack {
                                Text("Physical \(entry.name)")
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                Spacer()
                                Picker(entry.name, selection: Binding(
                                    get: { store.controlConfig.physicalRemap[entry.name] ?? entry.defaultSlot },
                                    set: { store.controlConfig.physicalRemap[entry.name] = $0 }
                                )) {
                                    ForEach(GamepadSlot.allCases) { slot in
                                        Text(slot.displayName).tag(slot)
                                    }
                                }
                                .pickerStyle(.menu)
                                .accessibilityLabel("Physical \(entry.name) remapping")
                                .accessibilityHint("Maps physical \(entry.name) button to a virtual slot")
                            }
                        }

                        Divider().padding(.vertical, 4)

                        HStack {
                            Text("On-Screen Button Visibility")
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(.secondary)
                                .accessibilityAddTraits(.isHeader)
                            Spacer()
                            if !store.controlConfig.hiddenSlots.isEmpty {
                                Button("Show All") {
                                    store.controlConfig.hiddenSlots.removeAll()
                                }
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                                .foregroundStyle(.cyan)
                                .accessibilityLabel("Show all on-screen buttons")
                                .accessibilityHint("Unhides all hidden virtual gamepad buttons")
                            }
                        }

                        LazyVGrid(columns: Self.visibilityColumns, spacing: 8) {
                            ForEach(Self.visibilitySlots, id: \.self) { slot in
                                let isHidden = store.controlConfig.hiddenSlots.contains(slot.rawValue)
                                Button {
                                    if isHidden {
                                        store.controlConfig.hiddenSlots.removeAll { $0 == slot.rawValue }
                                    } else {
                                        store.controlConfig.hiddenSlots.append(slot.rawValue)
                                    }
                                } label: {
                                    Text(slot.displayName)
                                        .font(.caption2.weight(.bold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 6)
                                        .background(isHidden ? Color.red.opacity(0.2) : Color.green.opacity(0.2), in: Capsule())
                                        .contentShape(Capsule())
                                        .foregroundStyle(isHidden ? .red : .green)
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.94))
                                .accessibilityLabel("\(slot.displayName) \(isHidden ? "hidden" : "visible")")
                                .accessibilityAddTraits(!isHidden ? .isSelected : [])
                                .accessibilityHint(isHidden ? "Double tap to show \(slot.displayName) on screen" : "Double tap to hide \(slot.displayName) on screen")
                            }
                        }
                        Toggle("Auto-Fade Idle Controls", isOn: $store.controlConfig.autoFadeControls)
                            .accessibilityHint("Fades virtual controls after inactivity")
                        Toggle("Haptic Feedback", isOn: $store.controlConfig.hapticsEnabled)
                            .accessibilityHint("Enables tactile vibration on virtual button presses")

                        if store.controlConfig.hapticsEnabled {
                            Picker("Haptic Strength", selection: $store.controlConfig.hapticStrength) {
                                ForEach(HapticStrength.allCases) { s in
                                    Text(s.rawValue).tag(s)
                                }
                            }
                            .pickerStyle(.segmented)
                            .accessibilityLabel("Haptic strength")
                            .accessibilityHint("Sets vibration intensity for virtual button presses")
                        }

                        Button {
                            showMappingSheet = true
                        } label: {
                            Label("Edit Button Mapping", systemImage: "slider.horizontal.3")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(store.themeConfig.accent.gradient, in: RoundedRectangle(cornerRadius: 12))
                                .contentShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.96))
                        .accessibilityHint("Opens detailed per-slot key mapping editor")

                        Button {
                            store.controlConfig.resetOffsets()
                            resetFeedback = "Dragged positions reset ✓"
                        } label: {
                            Text(resetFeedback ?? "Reset Dragged Positions")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(resetFeedback != nil ? .green : .white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                                .contentShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.96))
                        .accessibilityHint("Resets custom dragged positions for all touch buttons")
                        .task(id: resetFeedback) {
                            guard let current = resetFeedback else { return }
                            try? await Task.sleep(nanoseconds: 1_000_000_000)
                            if resetFeedback == current {
                                resetFeedback = nil
                            }
                        }
                    }
                    .padding(16)
                    .background(Color(red: 0.11, green: 0.11, blue: 0.14), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .padding(16)
            }
            .onDisappear {
                GCController.stopWirelessControllerDiscovery()
            }
            .background(Color(red: 0.055, green: 0.055, blue: 0.075).ignoresSafeArea())
            .navigationTitle("Controllers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.white.opacity(0.7))
                            .contentShape(Circle())
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.92))
                    .accessibilityLabel("Close Controllers")
                    .accessibilityHint("Closes controller settings")
                }
            }
        }
        .preferredColorScheme(.dark)
        .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidConnect)) { _ in
            connectedControllers = GCController.controllers()
        }
        .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidDisconnect)) { _ in
            connectedControllers = GCController.controllers()
        }
        .sheet(isPresented: $showMappingSheet) {
            GamepadMappingView(mappings: $store.controlConfig.buttonMappings)
        }
    }
}
