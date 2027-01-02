import SwiftUI
import UIKit

struct VirtualGamepadView: View {
    @Binding var config: ControlConfig
    let isLandscape: Bool
    let isEditingLayout: Bool
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void

    @State private var dpadDragStart: CGSize? = nil
    @State private var actionsDragStart: CGSize? = nil

    private var currentOffsets: ControlOffsets {
        isLandscape ? config.landscapeOffsets : config.portraitOffsets
    }

    private func visibleBinding(_ slot: GamepadSlot) -> KeyBinding? {
        config.hiddenSlots.contains(slot.rawValue) ? nil : config.binding(for: slot)
    }

    private func updateDpadOffset(_ value: CGSize) {
        if isLandscape {
            config.landscapeOffsets.dpadOffset = value
        } else {
            config.portraitOffsets.dpadOffset = value
        }
    }

    private func updateActionsOffset(_ value: CGSize) {
        if isLandscape {
            config.landscapeOffsets.actionsOffset = value
        } else {
            config.portraitOffsets.actionsOffset = value
        }
    }

    var body: some View {
        switch config.style {
        case .touchOnly:
            EmptyView()
        case .crystalEdge:
            crystalEdgeOverlay
        case .dualPillPro:
            dualPillProOverlay
        case .neonFrame:
            neonFrameOverlay
        case .handheldWings:
            handheldWingsOverlay
        case .zenGlass:
            zenGlassOverlay
        case .glassFloat:
            floatingOverlay
        case .joiPlayPad:
            joiPlayOverlay
        case .dockedDeck:
            dockedDeck
        case .ps1Matte, .gbaIndigo, .snesClassic, .titaniumPro,
             .gamecubeIndigo, .gbcAtomic, .ndsOnyx, .pspBlack,
             .dmgClassic, .nesClassic, .genesisArcade, .n64Charcoal, .dreamcastPearl,
             .wiiClassic, .ps2DualShock2, .n3dsPearl, .saturnBlack, .arcadeStick, .vitaCrystal:
            hardwareConsoleOverlay(for: config.style)
        }
    }

    // MARK: - Ultra-Detailed Hardware Console Skins (PS1, GBA, SNES, Titanium)

    @ViewBuilder
    private func hardwareConsoleOverlay(for style: ControlStyle) -> some View {
        let spec = HardwareSkinSpec.spec(for: style)
        let l1 = visibleBinding(.l1)
        let l2 = visibleBinding(.l2)
        let r1 = visibleBinding(.r1)
        let r2 = visibleBinding(.r2)
        let bx = visibleBinding(.x)
        let by = visibleBinding(.y)
        let ba = visibleBinding(.a)
        let bb = visibleBinding(.b)
        let bSelect = visibleBinding(.select)
        let bStart = visibleBinding(.start)

        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: isLandscape ? 8 : 14) {
                // Top Shoulder Triggers + Screw / Seam Header
                HStack(spacing: 8) {
                    if let l2, style == .ps1Matte || style == .ps2DualShock2 || style == .titaniumPro || style == .gamecubeIndigo {
                        HardwareShoulderButton(label: style == .gamecubeIndigo ? "Z" : "L2", spec: spec, binding: l2, haptics: config.hapticsEnabled, strength: config.hapticStrength, onKey: onKey)
                    }
                    if let l1 {
                        HardwareShoulderButton(label: (style == .gbaIndigo || style == .snesClassic || style == .pspBlack || style == .ndsOnyx || style == .gamecubeIndigo) ? "L" : "L1", spec: spec, binding: l1, haptics: config.hapticsEnabled, strength: config.hapticStrength, onKey: onKey)
                    }

                    Spacer()

                    if !isLandscape {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(spec.ledColor)
                                .frame(width: 6, height: 6)
                                .shadow(color: spec.ledColor.opacity(0.8), radius: 4)
                                .accessibilityHidden(true)
                            Text(spec.badgeTitle)
                                .font(.system(size: 9, weight: .black, design: .rounded))
                                .lineLimit(1)
                                .accessibilityLabel("\(spec.badgeTitle) controller skin")
                                .tracking(1.2)
                                .foregroundStyle(spec.labelColor.opacity(0.75))
                        }
                        Spacer()
                    }

                    if let r1 {
                        HardwareShoulderButton(label: (style == .gbaIndigo || style == .snesClassic || style == .pspBlack || style == .ndsOnyx || style == .gamecubeIndigo) ? "R" : "R1", spec: spec, binding: r1, haptics: config.hapticsEnabled, strength: config.hapticStrength, onKey: onKey)
                    }
                    if let r2, style == .ps1Matte || style == .ps2DualShock2 || style == .titaniumPro {
                        HardwareShoulderButton(label: "R2", spec: spec, binding: r2, haptics: config.hapticsEnabled, strength: config.hapticStrength, onKey: onKey)
                    }
                }
                .padding(.horizontal, isLandscape ? 20 : 16)

                // Main D-Pad + Face Buttons Row
                HStack(alignment: .center) {
                    Group {
                        if config.directionalStyle == .joystick || style == .gamecubeIndigo || style == .n64Charcoal {
                            AnalogStickControl(deadzone: config.stickDeadzone, sensitivity: config.stickSensitivity, haptics: config.hapticsEnabled, onKey: onKey)
                        } else if style == .ps1Matte || style == .pspBlack || style == .ps2DualShock2 || style == .vitaCrystal {
                            HardwareSonyDPad(spec: spec, haptics: config.hapticsEnabled, strength: config.hapticStrength, onKey: onKey)
                        } else {
                            HardwareRibbedDPad(spec: spec, haptics: config.hapticsEnabled, strength: config.hapticStrength, onKey: onKey)
                        }
                    }
                    .scaleEffect(config.scale * config.buttonScale * (isLandscape ? 0.88 : 1.0))
                    .offset(
                        x: currentOffsets.dpadOffset.width,
                        y: currentOffsets.dpadOffset.height
                    )

                    Spacer()

                    HardwareFaceCluster(
                        style: style,
                        spec: spec,
                        bx: bx,
                        by: by,
                        ba: ba,
                        bb: bb,
                        showActionNames: config.showActionLabels,
                        haptics: config.hapticsEnabled,
                        strength: config.hapticStrength,
                        onKey: onKey
                    )
                    .scaleEffect(config.scale * config.buttonScale * (isLandscape ? 0.88 : 1.0))
                    .offset(
                        x: currentOffsets.actionsOffset.width,
                        y: currentOffsets.actionsOffset.height
                    )
                }
                .padding(.horizontal, isLandscape ? 24 : 18)

                // Bottom Select / Start / C-Stick Row
                HStack(spacing: 18) {
                    if let bSelect {
                        HardwareSystemPill(label: "SELECT", spec: spec, accent: false, binding: bSelect, haptics: config.hapticsEnabled, strength: config.hapticStrength, onKey: onKey)
                    }
                    if style == .titaniumPro {
                        HardwareSystemPill(label: "MENU", spec: spec, accent: true, binding: .x, haptics: config.hapticsEnabled, strength: config.hapticStrength, onKey: onKey)
                    }
                    if let bStart {
                        HardwareSystemPill(label: "START", spec: spec, accent: false, binding: bStart, haptics: config.hapticsEnabled, strength: config.hapticStrength, onKey: onKey)
                    }
                    if style == .gamecubeIndigo || style == .ps1Matte || style == .ps2DualShock2 || style == .vitaCrystal {
                        AnalogStickControl(analogIndex: 1, deadzone: config.stickDeadzone, sensitivity: config.stickSensitivity, haptics: config.hapticsEnabled, onKey: onKey)
                            .scaleEffect(0.48)
                            .frame(width: 58, height: 58)
                    }
                }
                .padding(.bottom, isLandscape ? 6 : 12)
            }
            .padding(.top, isLandscape ? 8 : 14)
            .background {
                if isLandscape {
                    Color.clear
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(LinearGradient(colors: spec.shellColors, startPoint: .top, endPoint: .bottom))
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.55), radius: 18, y: -4)
                    .ignoresSafeArea(edges: .bottom)
                    .accessibilityHidden(true)
                }
            }
            .opacity(isLandscape ? config.opacity : min(1.0, config.opacity + 0.16))
        }
        .allowsHitTesting(!isEditingLayout)
    }

    // Dual Pill Pro: directionalControl (D-Pad or Analog Stick) + tilted 2x2 frosted action cluster.
    private var dualPillProOverlay: some View {
        let l1 = visibleBinding(.l1)
        let l2 = visibleBinding(.l2)
        let r1 = visibleBinding(.r1)
        let r2 = visibleBinding(.r2)
        let bx = visibleBinding(.x)
        let by = visibleBinding(.y)
        let ba = visibleBinding(.a)
        let bb = visibleBinding(.b)

        return ZStack {
            VStack {
                Spacer()
                HStack {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 6) {
                            if let l1 {
                                CrystalMicroPill(label: "L1", keyCode: l1.keyCode, key: l1.key, code: l1.code, haptics: config.hapticsEnabled, onKey: onKey)
                            }
                            if let l2 {
                                CrystalMicroPill(label: "L2", keyCode: l2.keyCode, key: l2.key, code: l2.code, haptics: config.hapticsEnabled, onKey: onKey)
                            }
                            if config.showExtraKeys {
                                CrystalMicroPill(label: "CTRL", keyCode: 17, key: "Control", code: "ControlLeft", haptics: config.hapticsEnabled, onKey: onKey)
                            }
                        }
                        directionalControl
                    }
                    .clusterPlacement(
                        title: "Drag D-Pad",
                        scale: config.scale,
                        opacity: isEditingLayout ? 1.0 : config.opacity,
                        isEditing: isEditingLayout,
                        offset: currentOffsets.dpadOffset,
                        dragGesture: dpadDragGesture
                    )
                    .padding(.leading, isLandscape ? 24 : 16)
                    .padding(.bottom, isLandscape ? 20 : 30)
                    Spacer()
                }
            }

            VStack {
                Spacer()
                HStack {
                    Spacer()
                    VStack(alignment: .trailing, spacing: 10) {
                        HStack(spacing: 6) {
                            if let r2 {
                                CrystalMicroPill(label: "R2", keyCode: r2.keyCode, key: r2.key, code: r2.code, haptics: config.hapticsEnabled, onKey: onKey)
                            }
                            if let r1 {
                                CrystalMicroPill(label: "R1", keyCode: r1.keyCode, key: r1.key, code: r1.code, haptics: config.hapticsEnabled, onKey: onKey)
                            }
                            if config.showExtraKeys {
                                CrystalMicroPill(label: "SHIFT", keyCode: 16, key: "Shift", code: "ShiftLeft", haptics: config.hapticsEnabled, onKey: onKey)
                                CrystalMicroPill(label: "R", keyCode: 82, key: "r", code: "KeyR", haptics: config.hapticsEnabled, onKey: onKey)
                            }
                        }

                        VStack(spacing: 10) {
                            HStack(spacing: 10) {
                                if let by { DualPillSquareButton(label: by.displayLabel(showActionNames: config.showActionLabels), tint: .white, binding: by, haptics: config.hapticsEnabled, onKey: onKey) }
                                if let bx { DualPillSquareButton(label: bx.displayLabel(showActionNames: config.showActionLabels), tint: .white, binding: bx, haptics: config.hapticsEnabled, onKey: onKey) }
                            }
                            HStack(spacing: 10) {
                                if let bb { DualPillSquareButton(label: bb.displayLabel(showActionNames: config.showActionLabels), tint: .white, binding: bb, haptics: config.hapticsEnabled, onKey: onKey) }
                                if let ba { DualPillSquareButton(label: ba.displayLabel(showActionNames: config.showActionLabels), tint: Color(red: 0.22, green: 0.74, blue: 0.97), binding: ba, haptics: config.hapticsEnabled, onKey: onKey) }
                            }
                        }
                        .rotationEffect(.degrees(-8))
                        .padding(.trailing, 4)
                    }
                    .clusterPlacement(
                        title: "Drag Buttons",
                        scale: config.scale,
                        opacity: isEditingLayout ? 1.0 : config.opacity,
                        isEditing: isEditingLayout,
                        offset: currentOffsets.actionsOffset,
                        dragGesture: actionsDragGesture
                    )
                    .padding(.trailing, isLandscape ? 24 : 16)
                    .padding(.bottom, isLandscape ? 22 : 30)
                }
            }
        }
        .allowsHitTesting(true)
    }

    // Neon Frame: color-coded diamond glass rings + L1/R1 tinted pills + single top-right toolbar.
    private var neonFrameOverlay: some View {
        let l1 = visibleBinding(.l1)
        let r1 = visibleBinding(.r1)
        let bx = visibleBinding(.x)
        let by = visibleBinding(.y)
        let ba = visibleBinding(.a)
        let bb = visibleBinding(.b)

        return ZStack {
            VStack {
                Spacer()
                HStack {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 6) {
                            if let l1 {
                                CrystalPillShoulder(label: "L1", tint: Color(red: 0.22, green: 0.74, blue: 0.97), binding: l1, haptics: config.hapticsEnabled, onKey: onKey)
                            }
                            if let r1 {
                                CrystalPillShoulder(label: "R1", tint: Color(red: 0.98, green: 0.44, blue: 0.52), binding: r1, haptics: config.hapticsEnabled, onKey: onKey)
                            }
                        }
                        directionalControl
                    }
                    .clusterPlacement(
                        title: "Drag D-Pad",
                        scale: config.scale,
                        opacity: isEditingLayout ? 1.0 : config.opacity,
                        isEditing: isEditingLayout,
                        offset: currentOffsets.dpadOffset,
                        dragGesture: dpadDragGesture
                    )
                    .padding(.leading, isLandscape ? 24 : 16)
                    .padding(.bottom, isLandscape ? 20 : 30)
                    Spacer()
                }
            }

            VStack {
                Spacer()
                HStack {
                    Spacer()
                    VStack(alignment: .trailing, spacing: 10) {
                        if config.showExtraKeys {
                            HStack(spacing: 6) {
                                CrystalMicroPill(label: "CTRL", keyCode: 17, key: "Control", code: "ControlLeft", haptics: config.hapticsEnabled, onKey: onKey)
                                CrystalMicroPill(label: "SHIFT", keyCode: 16, key: "Shift", code: "ShiftLeft", haptics: config.hapticsEnabled, onKey: onKey)
                                CrystalMicroPill(label: "R", keyCode: 82, key: "r", code: "KeyR", haptics: config.hapticsEnabled, onKey: onKey)
                            }
                        }
                        ZStack {
                            if let by {
                                CrystalArcButton(label: by.displayLabel(showActionNames: config.showActionLabels), size: 44, tint: Color(red: 0.65, green: 0.55, blue: 0.98), binding: by, haptics: config.hapticsEnabled, onKey: onKey)
                                    .offset(x: 0, y: -44)
                            }
                            if let bb {
                                CrystalArcButton(label: bb.displayLabel(showActionNames: config.showActionLabels), size: 44, tint: Color(red: 0.96, green: 0.62, blue: 0.04), binding: bb, haptics: config.hapticsEnabled, onKey: onKey)
                                    .offset(x: -44, y: 0)
                            }
                            if let bx {
                                CrystalArcButton(label: bx.displayLabel(showActionNames: config.showActionLabels), size: 44, tint: Color(red: 0.98, green: 0.44, blue: 0.52), binding: bx, haptics: config.hapticsEnabled, onKey: onKey)
                                    .offset(x: 44, y: 0)
                            }
                            if let ba {
                                CrystalArcButton(label: ba.displayLabel(showActionNames: config.showActionLabels), size: 44, tint: Color(red: 0.22, green: 0.74, blue: 0.97), binding: ba, haptics: config.hapticsEnabled, onKey: onKey)
                                    .offset(x: 0, y: 44)
                            }
                        }
                        .frame(width: 136, height: 136)
                    }
                    .clusterPlacement(
                        title: "Drag Buttons",
                        scale: config.scale,
                        opacity: isEditingLayout ? 1.0 : config.opacity,
                        isEditing: isEditingLayout,
                        offset: currentOffsets.actionsOffset,
                        dragGesture: actionsDragGesture
                    )
                    .padding(.trailing, isLandscape ? 22 : 16)
                    .padding(.bottom, isLandscape ? 18 : 28)
                }
            }
        }
        .allowsHitTesting(true)
    }

    // Handheld Wings: Switch/Backbone-style curved frosted side grip panels framing the 4:3 screen.
    private var handheldWingsOverlay: some View {
        HStack {
            handheldLeftWing
            Spacer()
            handheldRightWing
        }
        .frame(maxHeight: .infinity, alignment: isLandscape ? .center : .bottom)
        .allowsHitTesting(true)
    }

    private var handheldLeftWing: some View {
        let l1 = visibleBinding(.l1)
        return VStack(spacing: 14) {
            if let l1 {
                CrystalPillShoulder(label: "L1 · OK", tint: Color(red: 0.22, green: 0.74, blue: 0.97), binding: l1, haptics: config.hapticsEnabled, onKey: onKey)
            }
            Spacer(minLength: 4)
            directionalControl
            Spacer(minLength: 4)
            if config.showExtraKeys {
                HStack(spacing: 6) {
                    CrystalMicroPill(label: "CTRL", keyCode: 17, key: "Control", code: "ControlLeft", haptics: config.hapticsEnabled, onKey: onKey)
                    CrystalMicroPill(label: "RUN", keyCode: 16, key: "Shift", code: "ShiftLeft", haptics: config.hapticsEnabled, onKey: onKey)
                }
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 10)
        .frame(width: isLandscape ? 156 : 140)
        .frame(maxHeight: isLandscape ? .infinity : 260)
        .background(Color.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 26))
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        .clusterPlacement(
            title: "D-PAD",
            scale: config.scale,
            opacity: isEditingLayout ? 1.0 : config.opacity,
            isEditing: isEditingLayout,
            offset: currentOffsets.dpadOffset,
            dragGesture: dpadDragGesture
        )
        .padding(.leading, isLandscape ? 12 : 8)
        .padding(.vertical, isLandscape ? 12 : 24)
    }

    private var handheldRightWing: some View {
        let r1 = visibleBinding(.r1)
        let bx = visibleBinding(.x)
        let by = visibleBinding(.y)
        let ba = visibleBinding(.a)
        let bb = visibleBinding(.b)
        return VStack(spacing: 14) {
            if let r1 {
                CrystalPillShoulder(label: "R1 · BACK", tint: Color(red: 0.98, green: 0.44, blue: 0.52), binding: r1, haptics: config.hapticsEnabled, onKey: onKey)
            }
            Spacer(minLength: 4)
            ZStack {
                if let by { CrystalArcButton(label: by.displayLabel(showActionNames: config.showActionLabels), size: 40, tint: .white, binding: by, haptics: config.hapticsEnabled, onKey: onKey).offset(x: 0, y: -38) }
                if let bx { CrystalArcButton(label: bx.displayLabel(showActionNames: config.showActionLabels), size: 40, tint: .white, binding: bx, haptics: config.hapticsEnabled, onKey: onKey).offset(x: -38, y: 0) }
                if let bb { CrystalArcButton(label: bb.displayLabel(showActionNames: config.showActionLabels), size: 40, tint: .white, binding: bb, haptics: config.hapticsEnabled, onKey: onKey).offset(x: 38, y: 0) }
                if let ba { CrystalArcButton(label: ba.displayLabel(showActionNames: config.showActionLabels), size: 42, tint: Color(red: 0.22, green: 0.74, blue: 0.97), binding: ba, haptics: config.hapticsEnabled, onKey: onKey).offset(x: 0, y: 38) }
            }
            .frame(width: 120, height: 120)
            Spacer(minLength: 4)
            if config.showExtraKeys {
                HStack(spacing: 6) {
                    CrystalMicroPill(label: "SKIP", keyCode: 32, key: " ", code: "Space", haptics: config.hapticsEnabled, onKey: onKey)
                    CrystalMicroPill(label: "R", keyCode: 82, key: "r", code: "KeyR", haptics: config.hapticsEnabled, onKey: onKey)
                }
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 10)
        .frame(width: isLandscape ? 156 : 140)
        .frame(maxHeight: isLandscape ? .infinity : 260)
        .background(Color.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 26))
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        .clusterPlacement(
            title: "BUTTONS",
            scale: config.scale,
            opacity: isEditingLayout ? 1.0 : config.opacity,
            isEditing: isEditingLayout,
            offset: currentOffsets.actionsOffset,
            dragGesture: actionsDragGesture
        )
        .padding(.trailing, isLandscape ? 12 : 8)
        .padding(.vertical, isLandscape ? 12 : 24)
    }

    // Zen Glass: ultra-minimal ghost controls for visual novels, Ren'Py, and atmospheric RPGs.
    private var zenGlassOverlay: some View {
        let ba = visibleBinding(.a)
        let bx = visibleBinding(.x)

        return ZStack {
            VStack {
                Spacer()
                HStack {
                    directionalControl
                        .clusterPlacement(
                            title: "Drag Move",
                            scale: config.scale * 0.9,
                            opacity: isEditingLayout ? 1.0 : min(config.opacity, 0.52),
                            isEditing: isEditingLayout,
                            offset: currentOffsets.dpadOffset,
                            dragGesture: dpadDragGesture
                        )
                        .padding(.leading, isLandscape ? 26 : 18)
                        .padding(.bottom, isLandscape ? 20 : 28)
                    Spacer()
                }
            }

            VStack {
                Spacer()
                HStack {
                    Spacer()
                    VStack(alignment: .trailing, spacing: 10) {
                        if config.showExtraKeys {
                            HStack(spacing: 6) {
                                CrystalMicroPill(label: "SKIP", keyCode: 17, key: "Control", code: "ControlLeft", haptics: config.hapticsEnabled, onKey: onKey)
                                CrystalMicroPill(label: "RUN", keyCode: 16, key: "Shift", code: "ShiftLeft", haptics: config.hapticsEnabled, onKey: onKey)
                                CrystalMicroPill(label: "Q", keyCode: 81, key: "q", code: "KeyQ", haptics: config.hapticsEnabled, onKey: onKey)
                            }
                        }
                        HStack(alignment: .bottom, spacing: 12) {
                            if let bx {
                                CrystalArcButton(label: bx.displayLabel(showActionNames: config.showActionLabels), size: 42, tint: .white, binding: bx, haptics: config.hapticsEnabled, onKey: onKey)
                            }
                            if let ba {
                                CrystalArcButton(label: ba.displayLabel(showActionNames: config.showActionLabels), size: 58, tint: Color(red: 0.22, green: 0.74, blue: 0.97), binding: ba, haptics: config.hapticsEnabled, onKey: onKey)
                            }
                        }
                    }
                    .clusterPlacement(
                        title: "Drag Buttons",
                        scale: config.scale,
                        opacity: isEditingLayout ? 1.0 : min(config.opacity, 0.65),
                        isEditing: isEditingLayout,
                        offset: currentOffsets.actionsOffset,
                        dragGesture: actionsDragGesture
                    )
                    .padding(.trailing, isLandscape ? 24 : 18)
                    .padding(.bottom, isLandscape ? 20 : 28)
                }
            }
        }
        .allowsHitTesting(true)
    }

    // Crystal Edge (Arc Halo): frosted Liquid Glass, ergonomic thumb arc, semantic rings, zero artwork overlap.
    private var crystalEdgeOverlay: some View {
        let l1 = visibleBinding(.l1)
        let l2 = visibleBinding(.l2)
        let r1 = visibleBinding(.r1)
        let r2 = visibleBinding(.r2)
        let bx = visibleBinding(.x)
        let by = visibleBinding(.y)
        let ba = visibleBinding(.a)
        let bb = visibleBinding(.b)
        let bStart = visibleBinding(.start)
        let bSelect = visibleBinding(.select)

        return ZStack {
            // Left thumb zone: L1/L2 frosted triggers + Directional Control (D-Pad or Analog Stick)
            VStack {
                Spacer()
                HStack {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            if let l1 {
                                CrystalMicroPill(label: "L1", keyCode: l1.keyCode, key: l1.key, code: l1.code, haptics: config.hapticsEnabled, onKey: onKey)
                            }
                            if let l2 {
                                CrystalMicroPill(label: "L2", keyCode: l2.keyCode, key: l2.key, code: l2.code, haptics: config.hapticsEnabled, onKey: onKey)
                            }
                        }
                        directionalControl
                    }
                    .clusterPlacement(
                        title: "Drag D-Pad",
                        scale: config.scale,
                        opacity: isEditingLayout ? 1.0 : config.opacity,
                        isEditing: isEditingLayout,
                        offset: currentOffsets.dpadOffset,
                        dragGesture: dpadDragGesture
                    )
                    .padding(.leading, isLandscape ? 28 : 16)
                    .padding(.bottom, isLandscape ? 22 : 30)
                    Spacer()
                }
            }

            // Right thumb zone: R2/R1 frosted triggers + clean Diamond (X/Y/A/B) cluster
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    VStack(alignment: .trailing, spacing: 12) {
                        HStack(spacing: 8) {
                            if config.showExtraKeys {
                                CrystalMicroPill(label: "CTRL", keyCode: 17, key: "Control", code: "ControlLeft", haptics: config.hapticsEnabled, onKey: onKey)
                                CrystalMicroPill(label: "SHIFT", keyCode: 16, key: "Shift", code: "ShiftLeft", haptics: config.hapticsEnabled, onKey: onKey)
                                CrystalMicroPill(label: "R", keyCode: 82, key: "r", code: "KeyR", haptics: config.hapticsEnabled, onKey: onKey)
                            }
                            if let r2 {
                                CrystalMicroPill(label: "R2", keyCode: r2.keyCode, key: r2.key, code: r2.code, haptics: config.hapticsEnabled, onKey: onKey)
                            }
                            if let r1 {
                                CrystalMicroPill(label: "R1", keyCode: r1.keyCode, key: r1.key, code: r1.code, haptics: config.hapticsEnabled, onKey: onKey)
                            }
                        }

                        ZStack {
                            if let bx {
                                CrystalArcButton(
                                    label: bx.displayLabel(showActionNames: config.showActionLabels),
                                    size: 46,
                                    tint: .white,
                                    binding: bx,
                                    haptics: config.hapticsEnabled,
                                    onKey: onKey
                                )
                                .offset(x: 0, y: -42)
                            }
                            if let by {
                                CrystalArcButton(
                                    label: by.displayLabel(showActionNames: config.showActionLabels),
                                    size: 46,
                                    tint: .white,
                                    binding: by,
                                    haptics: config.hapticsEnabled,
                                    onKey: onKey
                                )
                                .offset(x: -42, y: 0)
                            }
                            if let ba {
                                CrystalArcButton(
                                    label: ba.displayLabel(showActionNames: config.showActionLabels),
                                    size: 46,
                                    tint: .white,
                                    binding: ba,
                                    haptics: config.hapticsEnabled,
                                    onKey: onKey
                                )
                                .offset(x: 42, y: 0)
                            }
                            if let bb {
                                CrystalArcButton(
                                    label: bb.displayLabel(showActionNames: config.showActionLabels),
                                    size: 46,
                                    tint: .white,
                                    binding: bb,
                                    haptics: config.hapticsEnabled,
                                    onKey: onKey
                                )
                                .offset(x: 0, y: 42)
                            }
                        }
                        .frame(width: 132, height: 132)
                    }
                    .clusterPlacement(
                        title: "Drag Buttons",
                        scale: config.scale,
                        opacity: isEditingLayout ? 1.0 : config.opacity,
                        isEditing: isEditingLayout,
                        offset: currentOffsets.actionsOffset,
                        dragGesture: actionsDragGesture
                    )
                    .padding(.trailing, isLandscape ? 28 : 16)
                    .padding(.bottom, isLandscape ? 22 : 30)
                }
            }

            // Bottom-center SELECT / START frosted pills
            if bSelect != nil || bStart != nil {
                VStack {
                    Spacer()
                    HStack(spacing: 16) {
                        if let bSelect {
                            CrystalMicroPill(label: "SELECT", keyCode: bSelect.keyCode, key: bSelect.key, code: bSelect.code, haptics: config.hapticsEnabled, onKey: onKey)
                        }
                        if let bStart {
                            CrystalMicroPill(label: "START", keyCode: bStart.keyCode, key: bStart.key, code: bStart.code, haptics: config.hapticsEnabled, onKey: onKey)
                        }
                    }
                    .opacity(isEditingLayout ? 1.0 : config.opacity)
                    .padding(.bottom, isLandscape ? 14 : 18)
                }
            }
        }
        .allowsHitTesting(true)
    }

    private var joiPlayOverlay: some View {
        let l1 = visibleBinding(.l1)
        let r1 = visibleBinding(.r1)
        let bx = visibleBinding(.x)
        let by = visibleBinding(.y)
        let ba = visibleBinding(.a)
        let bb = visibleBinding(.b)
        let bStart = visibleBinding(.start)
        let bSelect = visibleBinding(.select)

        return ZStack {
            // Left: L1 shoulder + Cross D-Pad (or Stick)
            VStack {
                Spacer()
                HStack {
                    VStack(alignment: .leading, spacing: 14) {
                        if let l1 {
                            JoiShoulderButton(binding: l1, haptics: config.hapticsEnabled, onKey: onKey)
                        }
                        directionalControl
                    }
                    .clusterPlacement(
                        title: "Drag D-Pad",
                        scale: config.scale,
                        opacity: isEditingLayout ? 1.0 : config.opacity,
                        isEditing: isEditingLayout,
                        offset: currentOffsets.dpadOffset,
                        dragGesture: dpadDragGesture
                    )
                    .padding(.leading, isLandscape ? 26 : 18)
                    .padding(.bottom, isLandscape ? 20 : 34)
                    Spacer()
                }
            }

            // Right: R1 shoulder + 6-button circular cluster (exact JoiPlay mapping style!)
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    VStack(alignment: .trailing, spacing: 14) {
                        if let r1 {
                            JoiShoulderButton(binding: r1, haptics: config.hapticsEnabled, onKey: onKey)
                        }
                        VStack(spacing: 8) {
                            HStack(spacing: 12) {
                                if let bx { JoiRoundButton(binding: bx, haptics: config.hapticsEnabled, onKey: onKey) }
                                if let by { JoiRoundButton(binding: by, haptics: config.hapticsEnabled, onKey: onKey) }
                            }
                            HStack(spacing: 28) {
                                if let ba { JoiRoundButton(binding: ba, haptics: config.hapticsEnabled, onKey: onKey) }
                                if let bb { JoiRoundButton(binding: bb, haptics: config.hapticsEnabled, onKey: onKey) }
                            }
                            HStack(spacing: 12) {
                                if let bStart { JoiRoundButton(binding: bStart, haptics: config.hapticsEnabled, onKey: onKey) }
                                if let bSelect { JoiRoundButton(binding: bSelect, haptics: config.hapticsEnabled, onKey: onKey) }
                            }
                        }
                    }
                    .clusterPlacement(
                        title: "Drag Buttons",
                        scale: config.scale,
                        opacity: isEditingLayout ? 1.0 : config.opacity,
                        isEditing: isEditingLayout,
                        offset: currentOffsets.actionsOffset,
                        dragGesture: actionsDragGesture
                    )
                    .padding(.trailing, isLandscape ? 26 : 18)
                    .padding(.bottom, isLandscape ? 20 : 34)
                }
            }
        }
        .allowsHitTesting(true)
    }

    private var floatingOverlay: some View {
        ZStack {
            // Left: D-Pad or Analog Stick
            VStack {
                Spacer()
                HStack {
                    directionalControl
                        .clusterPlacement(
                            title: "Drag D-Pad",
                            scale: config.scale,
                            opacity: isEditingLayout ? 1.0 : config.opacity,
                            isEditing: isEditingLayout,
                            offset: currentOffsets.dpadOffset,
                            dragGesture: dpadDragGesture
                        )
                        .padding(.leading, isLandscape ? 28 : 22)
                        .padding(.bottom, isLandscape ? 24 : 38)
                    Spacer()
                }
            }

            // Right: A / B (+ optional Menu / Shift / F5)
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    actionCluster
                        .clusterPlacement(
                            title: "Drag Buttons",
                            scale: config.scale,
                            opacity: isEditingLayout ? 1.0 : config.opacity,
                            isEditing: isEditingLayout,
                            offset: currentOffsets.actionsOffset,
                            dragGesture: actionsDragGesture
                        )
                        .padding(.trailing, isLandscape ? 28 : 22)
                        .padding(.bottom, isLandscape ? 24 : 38)
                }
            }
        }
        .allowsHitTesting(true)
    }

    private var dockedDeck: some View {
        Group {
            if isLandscape {
                HStack {
                    directionalControl
                        .scaleEffect(min(config.scale, 1.05))
                        .padding(.horizontal, 12)
                    Spacer()
                    actionCluster
                        .scaleEffect(min(config.scale, 1.05))
                        .padding(.horizontal, 12)
                }
                .padding(.vertical, 12)
            } else {
                VStack(spacing: 14) {
                    HStack(alignment: .center) {
                        directionalControl
                            .scaleEffect(config.scale)
                        Spacer()
                        actionCluster
                            .scaleEffect(config.scale)
                    }
                    .padding(.horizontal, 26)

                    if config.showExtraKeys {
                        extraKeysRow
                    }
                }
                .padding(.vertical, 22)
                .frame(maxWidth: .infinity)
                .background(Color(red: 0.08, green: 0.085, blue: 0.11))
                .overlay(alignment: .top) {
                    Rectangle().fill(Color.white.opacity(0.12)).frame(height: 1)
                }
            }
        }
        .opacity(isEditingLayout ? 1.0 : max(0.35, config.opacity))
    }

    @ViewBuilder
    private var directionalControl: some View {
        if config.directionalStyle == .joystick {
            AnalogStickControl(deadzone: config.stickDeadzone, sensitivity: config.stickSensitivity, haptics: config.hapticsEnabled, onKey: onKey)
        } else {
            GlassDPadControl(haptics: config.hapticsEnabled, onKey: onKey)
        }
    }

    private var actionCluster: some View {
        let ba = visibleBinding(.a)
        let bb = visibleBinding(.b)
        return VStack(spacing: 12) {
            HStack(spacing: 16) {
                if let bb {
                    GlassActionButton(label: bb.displayLabel(showActionNames: config.showActionLabels), keyCode: bb.keyCode, key: bb.key, code: bb.code, size: 54, haptics: config.hapticsEnabled, onKey: onKey)
                        .offset(y: 14)
                }
                if let ba {
                    GlassActionButton(label: ba.displayLabel(showActionNames: config.showActionLabels), keyCode: ba.keyCode, key: ba.key, code: ba.code, size: 60, haptics: config.hapticsEnabled, onKey: onKey)
                        .offset(y: -6)
                }
            }

            if config.showExtraKeys && config.style == .glassFloat {
                extraKeysRow
                    .padding(.top, 4)
            }
        }
    }

    private var extraKeysRow: some View {
        HStack(spacing: 10) {
            GlassMiniPill(label: "MENU", keyCode: 88, key: "x", code: "KeyX", haptics: config.hapticsEnabled, onKey: onKey)
            GlassMiniPill(label: "SHIFT", keyCode: 16, key: "Shift", code: "ShiftLeft", haptics: config.hapticsEnabled, onKey: onKey)
            GlassMiniPill(label: "F5", keyCode: 116, key: "F5", code: "F5", haptics: config.hapticsEnabled, onKey: onKey)
        }
    }

    private var dpadDragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                let start = dpadDragStart ?? currentOffsets.dpadOffset
                if dpadDragStart == nil { dpadDragStart = start }
                updateDpadOffset(CGSize(
                    width: start.width + value.translation.width,
                    height: start.height + value.translation.height
                ))
            }
            .onEnded { _ in
                dpadDragStart = nil
            }
    }

    private var actionsDragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                let start = actionsDragStart ?? currentOffsets.actionsOffset
                if actionsDragStart == nil { actionsDragStart = start }
                updateActionsOffset(CGSize(
                    width: start.width + value.translation.width,
                    height: start.height + value.translation.height
                ))
            }
            .onEnded { _ in
                actionsDragStart = nil
            }
    }

    @ViewBuilder
    fileprivate static func editBorderView(_ title: String, active: Bool) -> some View {
        if active {
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                .foregroundStyle(Color.cyan)
                .overlay(alignment: .top) {
                    Text(title)
                        .font(.system(size: 10, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundStyle(.black)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.cyan, in: Capsule())
                        .offset(y: -14)
                        .accessibilityLabel(title)
                }
        }
    }
}

private extension View {
    func clusterPlacement<G: Gesture>(
        title: String,
        scale: CGFloat,
        opacity: Double,
        isEditing: Bool,
        offset: CGSize,
        dragGesture: G
    ) -> some View {
        self
            .scaleEffect(scale)
            .opacity(opacity)
            .overlay(VirtualGamepadView.editBorderView(title, active: isEditing))
            .offset(offset)
            .gesture(isEditing ? dragGesture : nil)
    }
}

private struct GlassDPadControl: View {
    let haptics: Bool
    let onKey: (Bool, Int, String, String) -> Void

    @State private var activeDirections: Set<String> = []
    private static let generator = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 132, height: 132)
                .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 1))
                .shadow(color: .black.opacity(0.4), radius: 14, y: 6)

            // Cross arm visuals
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.white.opacity(0.14))
                .frame(width: 38, height: 108)
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.white.opacity(0.14))
                .frame(width: 108, height: 38)

            // Arrow glyphs
            VStack {
                Image(systemName: "arrowtriangle.up.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(activeDirections.contains("up") ? Color.white : Color.white.opacity(0.65))
                Spacer()
                Image(systemName: "arrowtriangle.down.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(activeDirections.contains("down") ? Color.white : Color.white.opacity(0.65))
            }
            .frame(height: 92)

            HStack {
                Image(systemName: "arrowtriangle.left.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(activeDirections.contains("left") ? Color.white : Color.white.opacity(0.65))
                Spacer()
                Image(systemName: "arrowtriangle.right.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(activeDirections.contains("right") ? Color.white : Color.white.opacity(0.65))
            }
            .frame(width: 92)
        }
        .contentShape(Circle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("D-Pad")
        .accessibilityHint("Drag up, down, left, or right to move")
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let dx = value.location.x - 66
                    let dy = value.location.y - 66
                    let threshold: CGFloat = 18
                    var next = Set<String>()
                    if dx < -threshold { next.insert("left") }
                    if dx > threshold { next.insert("right") }
                    if dy < -threshold { next.insert("up") }
                    if dy > threshold { next.insert("down") }
                    applyDirections(next)
                }
                .onEnded { _ in
                    applyDirections([])
                }
        )
        .onDisappear {
            applyDirections([])
        }
    }

    private func applyDirections(_ next: Set<String>) {
        if next == activeDirections { return }
        let added = next.subtracting(activeDirections)
        let removed = activeDirections.subtracting(next)

        if haptics && !added.isEmpty {
            Self.generator.prepare()
            Self.generator.impactOccurred()
        }

        for dir in removed { emitDPadDirection(dir, down: false, onKey: onKey) }
        for dir in added { emitDPadDirection(dir, down: true, onKey: onKey) }
        activeDirections = next
    }
}

private struct AnalogStickControl: View {
    var analogIndex: Int32 = 0
    var deadzone: Double = 0.12
    var sensitivity: Double = 1.0
    let haptics: Bool
    let onKey: (Bool, Int, String, String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var knobOffset: CGSize = .zero
    @State private var activeDirections: Set<String> = []
    private static let generator = UIImpactFeedbackGenerator(style: .light)
    private let maxRadius: CGFloat = 40

    var body: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 132, height: 132)
                .overlay(Circle().stroke(Color.white.opacity(0.22), lineWidth: 1))

            Circle()
                .fill(Color.white.opacity(0.26))
                .frame(width: 54, height: 54)
                .overlay(Circle().stroke(Color.white.opacity(0.55), lineWidth: 1.2))
                .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
                .offset(knobOffset)
        }
        .contentShape(Circle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(analogIndex == 0 ? "Left analog stick" : "Right analog stick")
        .accessibilityHint("Drag to steer analog input")
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let dx = value.location.x - 66
                    let dy = value.location.y - 66
                    guard dx.isFinite, dy.isFinite else { return }
                    let dist = sqrt(dx * dx + dy * dy)
                    let clamped = min(dist, maxRadius)
                    let angle = atan2(dy, dx)
                    knobOffset = CGSize(width: cos(angle) * clamped, height: sin(angle) * clamped)

                    let rawNx = (cos(angle) * clamped) / maxRadius
                    let rawNy = (sin(angle) * clamped) / maxRadius
                    let mag = sqrt(rawNx * rawNx + rawNy * rawNy)
                    let scaledMag = mag < deadzone ? 0.0 : min(1.0, ((mag - deadzone) / max(0.01, 1.0 - deadzone)) * sensitivity)
                    let nx = mag > 0.0001 ? (rawNx / mag) * scaledMag : 0.0
                    let ny = mag > 0.0001 ? (rawNy / mag) * scaledMag : 0.0
                    NativeEngineBridge.setLibretroAnalog(index: analogIndex, x: Int32(nx * 32767.0), y: Int32(ny * 32767.0))

                    if analogIndex == 0 {
                        var next = Set<String>()
                        if dx < -18 { next.insert("left") }
                        if dx > 18 { next.insert("right") }
                        if dy < -18 { next.insert("up") }
                        if dy > 18 { next.insert("down") }
                        applyDirections(next)
                    }
                }
                .onEnded { _ in
                    withAnimation(reduceMotion ? nil : .spring(response: 0.2, dampingFraction: 0.7)) {
                        knobOffset = .zero
                    }
                    NativeEngineBridge.setLibretroAnalog(index: analogIndex, x: 0, y: 0)
                    if analogIndex == 0 { applyDirections([]) }
                }
        )
        .onDisappear {
            knobOffset = .zero
            NativeEngineBridge.setLibretroAnalog(index: analogIndex, x: 0, y: 0)
            if analogIndex == 0 { applyDirections([]) }
        }
    }

    private func applyDirections(_ next: Set<String>) {
        if next == activeDirections { return }
        let added = next.subtracting(activeDirections)
        let removed = activeDirections.subtracting(next)
        if haptics && !added.isEmpty {
            Self.generator.prepare()
            Self.generator.impactOccurred()
        }

        for dir in removed { emitDPadDirection(dir, down: false, onKey: onKey) }
        for dir in added { emitDPadDirection(dir, down: true, onKey: onKey) }
        activeDirections = next
    }
}

private struct GlassActionButton: View {
    let label: String
    let keyCode: Int
    let key: String
    let code: String
    let size: CGFloat
    let haptics: Bool
    let onKey: (Bool, Int, String, String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false
    private static let generator = UIImpactFeedbackGenerator(style: .medium)

    var body: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: size, height: size)
                .overlay(
                    Circle()
                        .fill(isPressed ? Color.white.opacity(0.28) : Color.white.opacity(0.06))
                )
                .overlay(Circle().stroke(Color.white.opacity(isPressed ? 0.65 : 0.28), lineWidth: 1))
                .shadow(color: .black.opacity(0.4), radius: 12, y: 5)

            Text(label)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(.white)
        }
        .contentShape(Circle())
        .scaleEffect((isPressed && !reduceMotion) ? 0.92 : 1.0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) button")
        .accessibilityHint("Press and hold to send \(key)")
        .accessibilityAddTraits(.isButton)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        isPressed = true
                        if haptics {
                            Self.generator.prepare()
                            Self.generator.impactOccurred()
                        }
                        onKey(true, keyCode, key, code)
                    }
                }
                .onEnded { _ in
                    isPressed = false
                    onKey(false, keyCode, key, code)
                }
        )
        .onDisappear {
            if isPressed {
                isPressed = false
                onKey(false, keyCode, key, code)
            }
        }
    }
}

private struct DualPillSquareButton: View {
    let label: String
    let tint: Color
    let binding: KeyBinding
    let haptics: Bool
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pressed = false

    var body: some View {
        Text(label)
            .font(.system(size: 11, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(.white)
            .frame(width: 48, height: 48)
            .background(
                RoundedRectangle(cornerRadius: 15)
                    .fill(pressed ? tint.opacity(0.35) : tint.opacity(0.11))
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 15))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 15)
                    .strokeBorder(pressed ? tint : tint.opacity(0.55), lineWidth: 1.4)
            )
            .contentShape(RoundedRectangle(cornerRadius: 15))
            .shadow(color: pressed ? tint.opacity(0.55) : .clear, radius: 10)
            .rotationEffect(.degrees(8))
            .scaleEffect((pressed && !reduceMotion) ? 0.92 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: pressed)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label) button")
            .accessibilityHint("Press and hold to send \(binding.key)")
            .accessibilityAddTraits(.isButton)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        if haptics { HapticEngine.trigger(enabled: true, strength: .medium) }
                        onKey(true, binding.keyCode, binding.key, binding.code)
                    }
                    .onEnded { _ in
                        pressed = false
                        onKey(false, binding.keyCode, binding.key, binding.code)
                    }
            )
            .onDisappear {
                if pressed {
                    pressed = false
                    onKey(false, binding.keyCode, binding.key, binding.code)
                }
            }
    }
}

private struct CrystalPillShoulder: View {
    let label: String
    let tint: Color
    let binding: KeyBinding
    let haptics: Bool
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pressed = false

    var body: some View {
        Text(label)
            .font(.system(size: 10, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .tracking(0.8)
            .foregroundStyle(pressed ? .white : tint.opacity(0.95))
            .padding(.horizontal, 14)
            .frame(height: 28)
            .background(
                Capsule()
                    .fill(pressed ? tint.opacity(0.32) : Color.white.opacity(0.08))
                    .background(.ultraThinMaterial, in: Capsule())
            )
            .overlay(
                Capsule()
                    .strokeBorder(pressed ? tint : tint.opacity(0.45), lineWidth: 1.2)
            )
            .contentShape(Capsule())
            .shadow(color: pressed ? tint.opacity(0.55) : .clear, radius: 10)
            .scaleEffect((pressed && !reduceMotion) ? 0.93 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: pressed)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label) shoulder button")
            .accessibilityHint("Press and hold to send \(binding.key)")
            .accessibilityAddTraits(.isButton)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        if haptics { HapticEngine.trigger(enabled: true, strength: .light) }
                        onKey(true, binding.keyCode, binding.key, binding.code)
                    }
                    .onEnded { _ in
                        pressed = false
                        onKey(false, binding.keyCode, binding.key, binding.code)
                    }
            )
            .onDisappear {
                if pressed {
                    pressed = false
                    onKey(false, binding.keyCode, binding.key, binding.code)
                }
            }
    }
}

private struct CrystalMicroPill: View {
    let label: String
    let keyCode: Int
    let key: String
    let code: String
    let haptics: Bool
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pressed = false

    var body: some View {
        Text(label)
            .font(.system(size: 9.5, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .tracking(0.5)
            .foregroundStyle(.white.opacity(pressed ? 1.0 : 0.88))
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(
                Capsule()
                    .fill(pressed ? Color.cyan.opacity(0.32) : Color.white.opacity(0.08))
                    .background(.ultraThinMaterial, in: Capsule())
            )
            .overlay(
                Capsule()
                    .strokeBorder(pressed ? Color.cyan : Color.white.opacity(0.18), lineWidth: 1)
            )
            .contentShape(Capsule())
            .shadow(color: pressed ? Color.cyan.opacity(0.45) : .black.opacity(0.18), radius: pressed ? 6 : 2)
            .scaleEffect((pressed && !reduceMotion) ? 0.92 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: pressed)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label) button")
            .accessibilityHint("Press and hold to send \(key)")
            .accessibilityAddTraits(.isButton)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        if haptics { HapticEngine.trigger(enabled: true, strength: .light) }
                        onKey(true, keyCode, key, code)
                    }
                    .onEnded { _ in
                        pressed = false
                        onKey(false, keyCode, key, code)
                    }
            )
            .onDisappear {
                if pressed {
                    pressed = false
                    onKey(false, keyCode, key, code)
                }
            }
    }
}

private struct CrystalArcButton: View {
    let label: String
    let size: CGFloat
    let tint: Color
    let binding: KeyBinding
    let haptics: Bool
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pressed = false

    var body: some View {
        Text(label)
            .font(.system(size: size >= 52 ? 12 : 10, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(
                Circle()
                    .fill(pressed ? tint.opacity(0.38) : tint.opacity(0.12))
                    .background(.ultraThinMaterial, in: Circle())
            )
            .overlay(
                Circle()
                    .strokeBorder(pressed ? tint : tint.opacity(0.65), lineWidth: 1.5)
            )
            .contentShape(Circle())
            .shadow(color: pressed ? tint.opacity(0.65) : tint.opacity(0.18), radius: pressed ? 14 : 6)
            .scaleEffect((pressed && !reduceMotion) ? 0.91 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: pressed)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label) button")
            .accessibilityHint("Press and hold to send \(binding.key)")
            .accessibilityAddTraits(.isButton)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        if haptics { HapticEngine.trigger(enabled: true, strength: .medium) }
                        onKey(true, binding.keyCode, binding.key, binding.code)
                    }
                    .onEnded { _ in
                        pressed = false
                        onKey(false, binding.keyCode, binding.key, binding.code)
                    }
            )
            .onDisappear {
                if pressed {
                    pressed = false
                    onKey(false, binding.keyCode, binding.key, binding.code)
                }
            }
    }
}

private struct JoiShoulderButton: View {
    let binding: KeyBinding
    let haptics: Bool
    let onKey: (Bool, Int, String, String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false
    private static let generator = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        Text(binding.label)
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .lineLimit(1)
            .frame(minWidth: 74, minHeight: 34)
            .padding(.horizontal, 10)
            .background(Color(red: 0.14, green: 0.14, blue: 0.16).opacity(isPressed ? 0.98 : 0.85), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(Color.white.opacity(isPressed ? 0.65 : 0.28), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .shadow(color: .black.opacity(0.35), radius: isPressed ? 2 : 4, y: isPressed ? 0 : 2)
            .scaleEffect((isPressed && !reduceMotion) ? 0.94 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: isPressed)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(binding.label) shoulder button")
            .accessibilityHint("Press and hold to send \(binding.key)")
            .accessibilityAddTraits(.isButton)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !isPressed {
                            isPressed = true
                            if haptics {
                                Self.generator.prepare()
                                Self.generator.impactOccurred()
                            }
                            onKey(true, binding.keyCode, binding.key, binding.code)
                        }
                    }
                    .onEnded { _ in
                        isPressed = false
                        onKey(false, binding.keyCode, binding.key, binding.code)
                    }
            )
            .onDisappear {
                if isPressed {
                    isPressed = false
                    onKey(false, binding.keyCode, binding.key, binding.code)
                }
            }
    }
}

private struct JoiRoundButton: View {
    let binding: KeyBinding
    let haptics: Bool
    let onKey: (Bool, Int, String, String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false
    private static let generator = UIImpactFeedbackGenerator(style: .medium)

    private var shortLabel: String {
        binding.label.count > 7 ? binding.label.replacingOccurrences(of: "_LEFT", with: "") : binding.label
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.15, green: 0.15, blue: 0.17).opacity(isPressed ? 0.98 : 0.82))
                .frame(width: 48, height: 48)
                .overlay(Circle().stroke(Color.white.opacity(isPressed ? 0.7 : 0.28), lineWidth: 1))
                .shadow(color: .black.opacity(0.45), radius: 6, y: 3)

            Text(shortLabel)
                .font(.system(size: shortLabel.count > 4 ? 8.5 : 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 4)
        }
        .contentShape(Circle())
        .scaleEffect((isPressed && !reduceMotion) ? 0.92 : 1.0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: isPressed)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(shortLabel) button")
        .accessibilityHint("Press and hold to send \(binding.key)")
        .accessibilityAddTraits(.isButton)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        isPressed = true
                        if haptics {
                            Self.generator.prepare()
                            Self.generator.impactOccurred()
                        }
                        onKey(true, binding.keyCode, binding.key, binding.code)
                    }
                }
                .onEnded { _ in
                    isPressed = false
                    onKey(false, binding.keyCode, binding.key, binding.code)
                }
        )
        .onDisappear {
            if isPressed {
                isPressed = false
                onKey(false, binding.keyCode, binding.key, binding.code)
            }
        }
    }
}

private struct GlassMiniPill: View {
    let label: String
    let keyCode: Int
    let key: String
    let code: String
    let haptics: Bool
    let onKey: (Bool, Int, String, String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false
    private static let generator = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        Text(label)
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .foregroundStyle(.white.opacity(0.92))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(isPressed ? 0.65 : 0.22), lineWidth: 0.8))
            .contentShape(Capsule())
            .shadow(color: .black.opacity(0.28), radius: isPressed ? 2 : 4, y: isPressed ? 0 : 2)
            .scaleEffect((isPressed && !reduceMotion) ? 0.92 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: isPressed)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label) button")
            .accessibilityHint("Press and hold to send \(key)")
            .accessibilityAddTraits(.isButton)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !isPressed {
                            isPressed = true
                            if haptics {
                                Self.generator.prepare()
                                Self.generator.impactOccurred()
                            }
                            onKey(true, keyCode, key, code)
                        }
                    }
                    .onEnded { _ in
                        isPressed = false
                        onKey(false, keyCode, key, code)
                    }
            )
            .onDisappear {
                if isPressed {
                    isPressed = false
                    onKey(false, keyCode, key, code)
                }
            }
    }
}

// MARK: - Cached Tactile Haptics + Hardware Skin Components

private func computeHardwareDPadDirections(dx: CGFloat, dy: CGFloat) -> Set<String> {
    var next: Set<String> = []
    if hypot(dx, dy) > 12 {
        if dx < -16 { next.insert("left") }
        if dx > 16 { next.insert("right") }
        if dy < -16 { next.insert("up") }
        if dy > 16 { next.insert("down") }
    }
    return next
}

private func applyDPadTransition(
    to next: Set<String>,
    activeDirections: inout Set<String>,
    haptics: Bool,
    strength: HapticStrength,
    onKey: (Bool, Int, String, String) -> Void
) {
    let added = next.subtracting(activeDirections)
    let removed = activeDirections.subtracting(next)
    if !added.isEmpty { HapticEngine.trigger(enabled: haptics, strength: strength) }
    for d in removed { emitDPadDirection(d, down: false, onKey: onKey) }
    for d in added { emitDPadDirection(d, down: true, onKey: onKey) }
    activeDirections = next
}

private func emitDPadDirection(_ dir: String, down: Bool, onKey: (Bool, Int, String, String) -> Void) {
    switch dir {
    case "up": onKey(down, 38, "ArrowUp", "ArrowUp")
    case "down": onKey(down, 40, "ArrowDown", "ArrowDown")
    case "left": onKey(down, 37, "ArrowLeft", "ArrowLeft")
    case "right": onKey(down, 39, "ArrowRight", "ArrowRight")
    default: break
    }
}

private enum HapticEngine {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)

    static func trigger(enabled: Bool, strength: HapticStrength) {
        guard enabled else { return }
        switch strength {
        case .light:
            light.prepare()
            light.impactOccurred()
        case .medium:
            medium.prepare()
            medium.impactOccurred()
        case .heavy:
            heavy.prepare()
            heavy.impactOccurred()
        }
    }
}

private struct HardwareSkinSpec: Sendable {
    let badgeTitle: String
    let shellColors: [Color]
    let dpadColors: [Color]
    let wellColor: Color
    let triggerColor: Color
    let labelColor: Color
    let ledColor: Color

    static func spec(for style: ControlStyle) -> HardwareSkinSpec {
        switch style {
        case .ps1Matte:
            return HardwareSkinSpec(
                badgeTitle: "DUALSHOCK · PSX",
                shellColors: [Color(red: 0.74, green: 0.73, blue: 0.70), Color(red: 0.62, green: 0.61, blue: 0.58)],
                dpadColors: [Color(red: 0.28, green: 0.29, blue: 0.32), Color(red: 0.16, green: 0.17, blue: 0.19)],
                wellColor: Color.black.opacity(0.16),
                triggerColor: Color(red: 0.52, green: 0.51, blue: 0.49),
                labelColor: Color(red: 0.22, green: 0.23, blue: 0.26),
                ledColor: .red
            )
        case .gbaIndigo:
            return HardwareSkinSpec(
                badgeTitle: "GBA INDIGO",
                shellColors: [Color(red: 0.36, green: 0.32, blue: 0.66), Color(red: 0.25, green: 0.21, blue: 0.49)],
                dpadColors: [Color(red: 0.72, green: 0.71, blue: 0.77), Color(red: 0.52, green: 0.51, blue: 0.58)],
                wellColor: Color.black.opacity(0.22),
                triggerColor: Color(red: 0.64, green: 0.63, blue: 0.70),
                labelColor: Color.white,
                ledColor: .green
            )
        case .snesClassic:
            return HardwareSkinSpec(
                badgeTitle: "SUPER POCKET",
                shellColors: [Color(red: 0.84, green: 0.83, blue: 0.80), Color(red: 0.55, green: 0.54, blue: 0.52)],
                dpadColors: [Color(red: 0.32, green: 0.33, blue: 0.36), Color(red: 0.17, green: 0.18, blue: 0.20)],
                wellColor: Color.black.opacity(0.18),
                triggerColor: Color(red: 0.58, green: 0.56, blue: 0.60),
                labelColor: Color(red: 0.22, green: 0.21, blue: 0.24),
                ledColor: .red
            )
        case .gamecubeIndigo:
            return HardwareSkinSpec(
                badgeTitle: "GAMECUBE INDIGO",
                shellColors: [Color(red: 0.32, green: 0.27, blue: 0.64), Color(red: 0.22, green: 0.18, blue: 0.49)],
                dpadColors: [Color(red: 0.72, green: 0.71, blue: 0.77), Color(red: 0.52, green: 0.51, blue: 0.58)],
                wellColor: Color.black.opacity(0.24),
                triggerColor: Color(red: 0.64, green: 0.63, blue: 0.70),
                labelColor: .white,
                ledColor: .orange
            )
        case .gbcAtomic:
            return HardwareSkinSpec(
                badgeTitle: "ATOMIC PURPLE",
                shellColors: [Color(red: 0.45, green: 0.31, blue: 0.68), Color(red: 0.32, green: 0.20, blue: 0.52)],
                dpadColors: [Color(red: 0.25, green: 0.24, blue: 0.30), Color(red: 0.14, green: 0.13, blue: 0.18)],
                wellColor: Color.black.opacity(0.24),
                triggerColor: Color(red: 0.28, green: 0.24, blue: 0.38),
                labelColor: .white,
                ledColor: .red
            )
        case .ndsOnyx:
            return HardwareSkinSpec(
                badgeTitle: "NINTENDO DS ONYX",
                shellColors: [Color(red: 0.15, green: 0.16, blue: 0.19), Color(red: 0.09, green: 0.09, blue: 0.11)],
                dpadColors: [Color(red: 0.28, green: 0.29, blue: 0.33), Color(red: 0.14, green: 0.15, blue: 0.18)],
                wellColor: Color.black.opacity(0.32),
                triggerColor: Color(red: 0.22, green: 0.23, blue: 0.27),
                labelColor: .white,
                ledColor: .green
            )
        case .pspBlack:
            return HardwareSkinSpec(
                badgeTitle: "PSP PIANO BLACK",
                shellColors: [Color(red: 0.13, green: 0.14, blue: 0.17), Color(red: 0.05, green: 0.05, blue: 0.07)],
                dpadColors: [Color(red: 0.22, green: 0.23, blue: 0.27), Color(red: 0.10, green: 0.10, blue: 0.12)],
                wellColor: Color.black.opacity(0.38),
                triggerColor: Color(white: 0.36),
                labelColor: .white,
                ledColor: .green
            )
        case .dmgClassic:
            return HardwareSkinSpec(
                badgeTitle: "GAME BOY DMG-01",
                shellColors: [Color(red: 0.82, green: 0.80, blue: 0.75), Color(red: 0.72, green: 0.70, blue: 0.64)],
                dpadColors: [Color(red: 0.24, green: 0.25, blue: 0.29), Color(red: 0.13, green: 0.14, blue: 0.16)],
                wellColor: Color.black.opacity(0.14),
                triggerColor: Color(red: 0.52, green: 0.51, blue: 0.48),
                labelColor: Color(red: 0.19, green: 0.21, blue: 0.32),
                ledColor: .red
            )
        case .nesClassic:
            return HardwareSkinSpec(
                badgeTitle: "NES 1985 DECK",
                shellColors: [Color(red: 0.21, green: 0.21, blue: 0.23), Color(red: 0.14, green: 0.14, blue: 0.16)],
                dpadColors: [Color(red: 0.28, green: 0.29, blue: 0.32), Color(red: 0.14, green: 0.15, blue: 0.17)],
                wellColor: Color.black.opacity(0.28),
                triggerColor: Color(white: 0.45),
                labelColor: Color(red: 0.88, green: 0.24, blue: 0.20),
                ledColor: .red
            )
        case .genesisArcade:
            return HardwareSkinSpec(
                badgeTitle: "SEGA 16-BIT",
                shellColors: [Color(red: 0.14, green: 0.15, blue: 0.18), Color(red: 0.08, green: 0.08, blue: 0.10)],
                dpadColors: [Color(red: 0.26, green: 0.27, blue: 0.32), Color(red: 0.13, green: 0.14, blue: 0.17)],
                wellColor: Color.black.opacity(0.35),
                triggerColor: Color(white: 0.28),
                labelColor: .white,
                ledColor: .red
            )
        case .n64Charcoal:
            return HardwareSkinSpec(
                badgeTitle: "NINTENDO 64",
                shellColors: [Color(red: 0.26, green: 0.27, blue: 0.31), Color(red: 0.15, green: 0.16, blue: 0.19)],
                dpadColors: [Color(red: 0.72, green: 0.74, blue: 0.78), Color(red: 0.50, green: 0.52, blue: 0.56)],
                wellColor: Color.black.opacity(0.32),
                triggerColor: Color(red: 0.36, green: 0.38, blue: 0.43),
                labelColor: .white,
                ledColor: .red
            )
        case .dreamcastPearl:
            return HardwareSkinSpec(
                badgeTitle: "DREAMCAST",
                shellColors: [Color(red: 0.94, green: 0.94, blue: 0.92), Color(red: 0.80, green: 0.81, blue: 0.80)],
                dpadColors: [Color(red: 0.70, green: 0.71, blue: 0.73), Color(red: 0.50, green: 0.51, blue: 0.54)],
                wellColor: Color.black.opacity(0.14),
                triggerColor: Color(red: 0.78, green: 0.79, blue: 0.81),
                labelColor: Color(red: 0.18, green: 0.20, blue: 0.24),
                ledColor: Color(red: 0.95, green: 0.42, blue: 0.14)
            )
        case .wiiClassic:
            return HardwareSkinSpec(
                badgeTitle: "WII CLASSIC",
                shellColors: [Color(red: 0.96, green: 0.97, blue: 0.99), Color(red: 0.84, green: 0.86, blue: 0.90)],
                dpadColors: [Color(red: 0.76, green: 0.78, blue: 0.82), Color(red: 0.58, green: 0.60, blue: 0.65)],
                wellColor: Color.black.opacity(0.10),
                triggerColor: Color(red: 0.80, green: 0.82, blue: 0.86),
                labelColor: Color(red: 0.15, green: 0.18, blue: 0.24),
                ledColor: Color(red: 0.14, green: 0.72, blue: 0.96)
            )
        case .ps2DualShock2:
            return HardwareSkinSpec(
                badgeTitle: "DUALSHOCK 2",
                shellColors: [Color(red: 0.11, green: 0.12, blue: 0.15), Color(red: 0.04, green: 0.04, blue: 0.06)],
                dpadColors: [Color(red: 0.22, green: 0.23, blue: 0.27), Color(red: 0.10, green: 0.11, blue: 0.14)],
                wellColor: Color.black.opacity(0.42),
                triggerColor: Color(red: 0.18, green: 0.19, blue: 0.23),
                labelColor: Color.white,
                ledColor: Color(red: 0.24, green: 0.46, blue: 0.98)
            )
        case .n3dsPearl:
            return HardwareSkinSpec(
                badgeTitle: "NINTENDO 3DS",
                shellColors: [Color(red: 0.90, green: 0.92, blue: 0.95), Color(red: 0.72, green: 0.75, blue: 0.80)],
                dpadColors: [Color(red: 0.62, green: 0.64, blue: 0.68), Color(red: 0.42, green: 0.44, blue: 0.48)],
                wellColor: Color.black.opacity(0.14),
                triggerColor: Color(red: 0.74, green: 0.76, blue: 0.80),
                labelColor: Color(red: 0.14, green: 0.16, blue: 0.22),
                ledColor: Color(red: 0.14, green: 0.76, blue: 0.96)
            )
        case .saturnBlack:
            return HardwareSkinSpec(
                badgeTitle: "SEGA SATURN",
                shellColors: [Color(red: 0.14, green: 0.15, blue: 0.19), Color(red: 0.07, green: 0.07, blue: 0.09)],
                dpadColors: [Color(red: 0.24, green: 0.26, blue: 0.30), Color(red: 0.12, green: 0.13, blue: 0.16)],
                wellColor: Color.black.opacity(0.36),
                triggerColor: Color(red: 0.20, green: 0.22, blue: 0.26),
                labelColor: Color.white,
                ledColor: Color(red: 0.22, green: 0.62, blue: 0.98)
            )
        case .arcadeStick:
            return HardwareSkinSpec(
                badgeTitle: "ARCADE PRO",
                shellColors: [Color(red: 0.18, green: 0.15, blue: 0.14), Color(red: 0.08, green: 0.07, blue: 0.07)],
                dpadColors: [Color(red: 0.88, green: 0.22, blue: 0.22), Color(red: 0.62, green: 0.12, blue: 0.12)],
                wellColor: Color.black.opacity(0.40),
                triggerColor: Color(red: 0.28, green: 0.24, blue: 0.22),
                labelColor: Color.white,
                ledColor: Color(red: 0.98, green: 0.64, blue: 0.12)
            )
        case .vitaCrystal:
            return HardwareSkinSpec(
                badgeTitle: "PS VITA OLED",
                shellColors: [Color(red: 0.08, green: 0.09, blue: 0.12), Color(red: 0.03, green: 0.03, blue: 0.05)],
                dpadColors: [Color(red: 0.20, green: 0.22, blue: 0.26), Color(red: 0.10, green: 0.11, blue: 0.14)],
                wellColor: Color.black.opacity(0.42),
                triggerColor: Color(red: 0.18, green: 0.20, blue: 0.25),
                labelColor: Color.white,
                ledColor: Color(red: 0.16, green: 0.56, blue: 0.98)
            )
        default: // .titaniumPro
            return HardwareSkinSpec(
                badgeTitle: "TITANIUM PRO",
                shellColors: [Color(red: 0.50, green: 0.49, blue: 0.46), Color(red: 0.33, green: 0.32, blue: 0.30)],
                dpadColors: [Color(red: 0.24, green: 0.24, blue: 0.25), Color(red: 0.12, green: 0.12, blue: 0.13)],
                wellColor: Color.black.opacity(0.28),
                triggerColor: Color(red: 0.45, green: 0.44, blue: 0.41),
                labelColor: Color.white,
                ledColor: .green
            )
        }
    }
}

private struct HardwareShoulderButton: View {
    let label: String
    let spec: HardwareSkinSpec
    let binding: KeyBinding
    let haptics: Bool
    let strength: HapticStrength
    let onKey: (Bool, Int, String, String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false

    var body: some View {
        Text(label)
            .font(.system(size: 10, weight: .black, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .foregroundStyle(.white)
            .frame(width: 52, height: 24)
            .background(spec.triggerColor, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.white.opacity(isPressed ? 0.65 : 0.28), lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .shadow(color: .black.opacity(0.35), radius: 3, y: isPressed ? 0 : 2)
            .scaleEffect((isPressed && !reduceMotion) ? 0.94 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: isPressed)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(label) trigger button")
            .accessibilityHint("Press and hold to send \(binding.key)")
            .accessibilityAddTraits(.isButton)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !isPressed {
                            isPressed = true
                            HapticEngine.trigger(enabled: haptics, strength: strength)
                            onKey(true, binding.keyCode, binding.key, binding.code)
                        }
                    }
                    .onEnded { _ in
                        isPressed = false
                        onKey(false, binding.keyCode, binding.key, binding.code)
                    }
            )
            .onDisappear {
                if isPressed {
                    isPressed = false
                    onKey(false, binding.keyCode, binding.key, binding.code)
                }
            }
    }
}

private struct HardwareSystemPill: View {
    let label: String
    let spec: HardwareSkinSpec
    let accent: Bool
    let binding: KeyBinding
    let haptics: Bool
    let strength: HapticStrength
    let onKey: (Bool, Int, String, String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false

    var body: some View {
        VStack(spacing: 3) {
            Capsule()
                .fill(accent ? Color(red: 0.94, green: 0.42, blue: 0.18) : Color(white: 0.22))
                .frame(width: 36, height: 13)
                .overlay(Capsule().strokeBorder(Color.white.opacity(isPressed ? 0.6 : 0.22), lineWidth: 0.8))
                .shadow(color: .black.opacity(0.4), radius: 2, y: isPressed ? 0 : 1.5)
            Text(label)
                .font(.system(size: 8, weight: .black, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .tracking(0.8)
                .foregroundStyle(spec.labelColor.opacity(0.75))
        }
        .contentShape(Rectangle())
        .scaleEffect((isPressed && !reduceMotion) ? 0.92 : 1.0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: isPressed)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) button")
        .accessibilityHint("Press and hold to send \(binding.key)")
        .accessibilityAddTraits(.isButton)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        isPressed = true
                        HapticEngine.trigger(enabled: haptics, strength: strength)
                        onKey(true, binding.keyCode, binding.key, binding.code)
                    }
                }
                .onEnded { _ in
                    isPressed = false
                    onKey(false, binding.keyCode, binding.key, binding.code)
                }
        )
        .onDisappear {
            if isPressed {
                isPressed = false
                onKey(false, binding.keyCode, binding.key, binding.code)
            }
        }
    }
}

private struct HardwareSonyDPad: View {
    let spec: HardwareSkinSpec
    let haptics: Bool
    let strength: HapticStrength
    let onKey: (Bool, Int, String, String) -> Void

    @State private var activeDirections: Set<String> = []

    var body: some View {
        ZStack {
            Circle()
                .fill(spec.wellColor)
                .frame(width: 126, height: 126)
                .overlay(Circle().strokeBorder(Color.white.opacity(0.15), lineWidth: 0.8))
                .shadow(color: .black.opacity(0.25), radius: 6, y: 2)

            // 4 Split Sony Directional Wedges
            wedge(icon: "arrowtriangle.up.fill", active: activeDirections.contains("up"))
                .offset(y: -36)
            wedge(icon: "arrowtriangle.down.fill", active: activeDirections.contains("down"))
                .offset(y: 36)
            wedge(icon: "arrowtriangle.left.fill", active: activeDirections.contains("left"))
                .offset(x: -36)
            wedge(icon: "arrowtriangle.right.fill", active: activeDirections.contains("right"))
                .offset(x: 36)
        }
        .frame(width: 126, height: 126)
        .contentShape(Circle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("D-Pad")
        .accessibilityHint("Drag up, down, left, or right to move")
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in updateDirections(at: value.location) }
                .onEnded { _ in releaseAll() }
        )
        .onDisappear { releaseAll() }
    }

    private func wedge(icon: String, active: Bool) -> some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(LinearGradient(colors: spec.dpadColors, startPoint: .top, endPoint: .bottom))
            .frame(width: 34, height: 34)
            .overlay(
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(active ? Color.white : Color.white.opacity(0.55))
            )
            .shadow(color: .black.opacity(0.45), radius: 3, y: active ? 0 : 2)
            .scaleEffect(active ? 0.93 : 1.0)
    }

    private func updateDirections(at pt: CGPoint) {
        let next = computeHardwareDPadDirections(dx: pt.x - 63, dy: pt.y - 63)
        applyDPadTransition(to: next, activeDirections: &activeDirections, haptics: haptics, strength: strength, onKey: onKey)
    }

    private func releaseAll() {
        for d in activeDirections { emitDPadDirection(d, down: false, onKey: onKey) }
        activeDirections = []
    }
}

private struct HardwareRibbedDPad: View {
    let spec: HardwareSkinSpec
    let haptics: Bool
    let strength: HapticStrength
    let onKey: (Bool, Int, String, String) -> Void

    @State private var activeDirections: Set<String> = []

    var body: some View {
        ZStack {
            Circle()
                .fill(spec.wellColor)
                .frame(width: 124, height: 124)
                .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))

            // Cross Arms
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(LinearGradient(colors: spec.dpadColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 36, height: 104)
                .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(LinearGradient(colors: spec.dpadColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 104, height: 36)
                .shadow(color: .black.opacity(0.45), radius: 4, y: 2)

            // Concave Center Pivot
            Circle()
                .fill(Color.black.opacity(0.28))
                .frame(width: 22, height: 22)
                .overlay(Circle().strokeBorder(Color.white.opacity(0.08), lineWidth: 0.6))

            // Ribbed Tactile Grooves
            VStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { _ in Capsule().fill(Color.white.opacity(0.2)).frame(width: 16, height: 2) }
            }.offset(y: -38)
            VStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { _ in Capsule().fill(Color.white.opacity(0.2)).frame(width: 16, height: 2) }
            }.offset(y: 38)
            HStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { _ in Capsule().fill(Color.white.opacity(0.2)).frame(width: 2, height: 16) }
            }.offset(x: -38)
            HStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { _ in Capsule().fill(Color.white.opacity(0.2)).frame(width: 2, height: 16) }
            }.offset(x: 38)
        }
        .frame(width: 124, height: 124)
        .contentShape(Circle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("D-Pad")
        .accessibilityHint("Drag up, down, left, or right to move")
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in updateDirections(at: value.location) }
                .onEnded { _ in releaseAll() }
        )
        .onDisappear { releaseAll() }
    }

    private func updateDirections(at pt: CGPoint) {
        let next = computeHardwareDPadDirections(dx: pt.x - 62, dy: pt.y - 62)
        applyDPadTransition(to: next, activeDirections: &activeDirections, haptics: haptics, strength: strength, onKey: onKey)
    }

    private func releaseAll() {
        for d in activeDirections { emitDPadDirection(d, down: false, onKey: onKey) }
        activeDirections = []
    }
}

private struct HardwareFaceCluster: View {
    let style: ControlStyle
    let spec: HardwareSkinSpec
    let bx: KeyBinding?
    let by: KeyBinding?
    let ba: KeyBinding?
    let bb: KeyBinding?
    let showActionNames: Bool
    let haptics: Bool
    let strength: HapticStrength
    let onKey: (Bool, Int, String, String) -> Void

    var body: some View {
        if style == .gbaIndigo || style == .gbcAtomic || style == .dmgClassic || style == .nesClassic {
            let btnFill: Color = style == .dmgClassic
                ? Color(red: 0.65, green: 0.15, blue: 0.34)
                : (style == .nesClassic ? Color(red: 0.82, green: 0.18, blue: 0.15) : (style == .gbcAtomic ? Color(red: 0.20, green: 0.18, blue: 0.24) : Color(red: 0.66, green: 0.65, blue: 0.72)))
            let txtColor: Color = (style == .gbaIndigo) ? Color(red: 0.22, green: 0.21, blue: 0.28) : .white
            HStack(spacing: 14) {
                if let bb {
                    HardwareRoundButton(
                        title: bb.displayLabel(showActionNames: showActionNames),
                        fill: btnFill,
                        textColor: txtColor,
                        size: 54,
                        binding: bb,
                        haptics: haptics,
                        strength: strength,
                        onKey: onKey
                    )
                    .offset(y: style == .nesClassic ? 0 : 12)
                }
                if let ba {
                    HardwareRoundButton(
                        title: ba.displayLabel(showActionNames: showActionNames),
                        fill: btnFill,
                        textColor: txtColor,
                        size: 54,
                        binding: ba,
                        haptics: haptics,
                        strength: strength,
                        onKey: onKey
                    )
                }
            }
            .frame(width: 128, height: 124)
        } else if style == .gamecubeIndigo {
            ZStack {
                Circle().fill(spec.wellColor).frame(width: 128, height: 128)
                if let ba {
                    HardwareRoundButton(title: "A", fill: Color(red: 0.12, green: 0.68, blue: 0.36), textColor: .white, size: 54, binding: ba, haptics: haptics, strength: strength, onKey: onKey)
                }
                if let bb {
                    HardwareRoundButton(title: "B", fill: Color(red: 0.84, green: 0.18, blue: 0.14), textColor: .white, size: 32, binding: bb, haptics: haptics, strength: strength, onKey: onKey)
                        .offset(x: -42, y: 26)
                }
                if let bx {
                    HardwareRoundButton(title: "X", fill: Color(red: 0.68, green: 0.67, blue: 0.74), textColor: Color(white: 0.18), size: 34, binding: bx, haptics: haptics, strength: strength, onKey: onKey)
                        .offset(x: 42, y: -6)
                }
                if let by {
                    HardwareRoundButton(title: "Y", fill: Color(red: 0.68, green: 0.67, blue: 0.74), textColor: Color(white: 0.18), size: 34, binding: by, haptics: haptics, strength: strength, onKey: onKey)
                        .offset(x: -6, y: -42)
                }
            }
            .frame(width: 128, height: 128)
        } else if style == .genesisArcade {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    if let bx { HardwareRoundButton(title: "X", fill: Color(white: 0.24), textColor: .white, size: 36, binding: bx, haptics: haptics, strength: strength, onKey: onKey) }
                    if let by { HardwareRoundButton(title: "Y", fill: Color(white: 0.24), textColor: .white, size: 36, binding: by, haptics: haptics, strength: strength, onKey: onKey) }
                    HardwareRoundButton(title: "Z", fill: Color(white: 0.24), textColor: .white, size: 36, binding: .w, haptics: haptics, strength: strength, onKey: onKey)
                }
                HStack(spacing: 10) {
                    if let ba { HardwareRoundButton(title: "A", fill: Color(white: 0.14), textColor: .white, size: 42, binding: ba, haptics: haptics, strength: strength, onKey: onKey) }
                    if let bb { HardwareRoundButton(title: "B", fill: Color(white: 0.14), textColor: .white, size: 42, binding: bb, haptics: haptics, strength: strength, onKey: onKey) }
                    HardwareRoundButton(title: "C", fill: Color(white: 0.14), textColor: .white, size: 42, binding: .r, haptics: haptics, strength: strength, onKey: onKey)
                }
            }
            .frame(width: 146, height: 112)
        } else if style == .n64Charcoal {
            ZStack {
                Circle().fill(spec.wellColor).frame(width: 128, height: 128)
                HardwareRoundButton(title: "▲", accessibilityName: "C-Up", fill: Color(red: 0.90, green: 0.72, blue: 0.10), textColor: Color(red: 0.22, green: 0.16, blue: 0.0), size: 28, binding: .q, haptics: haptics, strength: strength, onKey: onKey)
                    .offset(x: 20, y: -40)
                HardwareRoundButton(title: "▼", accessibilityName: "C-Down", fill: Color(red: 0.90, green: 0.72, blue: 0.10), textColor: Color(red: 0.22, green: 0.16, blue: 0.0), size: 28, binding: .w, haptics: haptics, strength: strength, onKey: onKey)
                    .offset(x: 20, y: -4)
                HardwareRoundButton(title: "◀", accessibilityName: "C-Left", fill: Color(red: 0.90, green: 0.72, blue: 0.10), textColor: Color(red: 0.22, green: 0.16, blue: 0.0), size: 28, binding: .e, haptics: haptics, strength: strength, onKey: onKey)
                    .offset(x: 2, y: -22)
                HardwareRoundButton(title: "▶", accessibilityName: "C-Right", fill: Color(red: 0.90, green: 0.72, blue: 0.10), textColor: Color(red: 0.22, green: 0.16, blue: 0.0), size: 28, binding: .r, haptics: haptics, strength: strength, onKey: onKey)
                    .offset(x: 38, y: -22)
                if let bb {
                    HardwareRoundButton(title: "B", fill: Color(red: 0.12, green: 0.68, blue: 0.36), textColor: .white, size: 38, binding: bb, haptics: haptics, strength: strength, onKey: onKey)
                        .offset(x: -36, y: 12)
                }
                if let ba {
                    HardwareRoundButton(title: "A", fill: Color(red: 0.14, green: 0.44, blue: 0.88), textColor: .white, size: 42, binding: ba, haptics: haptics, strength: strength, onKey: onKey)
                        .offset(x: -8, y: 38)
                }
            }
            .frame(width: 128, height: 128)
        } else {
            ZStack {
                Circle()
                    .fill(spec.wellColor)
                    .frame(width: 126, height: 126)
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))

                if let bx {
                    HardwareRoundButton(
                        title: (style == .ps1Matte || style == .pspBlack) ? "△" : bx.displayLabel(showActionNames: showActionNames),
                        accessibilityName: (style == .ps1Matte || style == .pspBlack) ? "Triangle" : bx.label,
                        fill: buttonFill(for: .x),
                        textColor: buttonText(for: .x),
                        size: 40,
                        binding: bx,
                        haptics: haptics,
                        strength: strength,
                        onKey: onKey
                    )
                    .offset(y: -38)
                }
                if let by {
                    HardwareRoundButton(
                        title: (style == .ps1Matte || style == .pspBlack) ? "□" : by.displayLabel(showActionNames: showActionNames),
                        accessibilityName: (style == .ps1Matte || style == .pspBlack) ? "Square" : by.label,
                        fill: buttonFill(for: .y),
                        textColor: buttonText(for: .y),
                        size: 40,
                        binding: by,
                        haptics: haptics,
                        strength: strength,
                        onKey: onKey
                    )
                    .offset(x: -38)
                }
                if let ba {
                    HardwareRoundButton(
                        title: (style == .ps1Matte || style == .pspBlack) ? "○" : ba.displayLabel(showActionNames: showActionNames),
                        accessibilityName: (style == .ps1Matte || style == .pspBlack) ? "Circle" : ba.label,
                        fill: buttonFill(for: .a),
                        textColor: buttonText(for: .a),
                        size: 40,
                        binding: ba,
                        haptics: haptics,
                        strength: strength,
                        onKey: onKey
                    )
                    .offset(x: 38)
                }
                if let bb {
                    HardwareRoundButton(
                        title: (style == .ps1Matte || style == .pspBlack) ? "✕" : bb.displayLabel(showActionNames: showActionNames),
                        accessibilityName: (style == .ps1Matte || style == .pspBlack) ? "Cross" : bb.label,
                        fill: buttonFill(for: .b),
                        textColor: buttonText(for: .b),
                        size: 40,
                        binding: bb,
                        haptics: haptics,
                        strength: strength,
                        onKey: onKey
                    )
                    .offset(y: 38)
                }
            }
            .frame(width: 126, height: 126)
        }
    }

    private func buttonFill(for id: GamepadSlot) -> Color {
        switch style {
        case .ps1Matte, .pspBlack, .ndsOnyx, .ps2DualShock2:
            return Color(red: 0.16, green: 0.17, blue: 0.20)
        case .snesClassic:
            return (id == .x || id == .y) ? Color(red: 0.65, green: 0.56, blue: 0.86) : Color(red: 0.36, green: 0.23, blue: 0.63)
        case .dreamcastPearl:
            switch id {
            case .y: return Color(red: 0.95, green: 0.76, blue: 0.16) // Yellow Y
            case .x: return Color(red: 0.18, green: 0.46, blue: 0.88) // Blue X
            case .b: return Color(red: 0.88, green: 0.24, blue: 0.24) // Red B
            case .a: return Color(red: 0.18, green: 0.70, blue: 0.38) // Green A
            default: return Color(red: 0.22, green: 0.23, blue: 0.26)
            }
        default: // .titaniumPro
            return Color(red: 0.16, green: 0.16, blue: 0.17)
        }
    }

    private func buttonText(for id: GamepadSlot) -> Color {
        if style == .ps1Matte || style == .pspBlack || style == .ps2DualShock2 || style == .vitaCrystal {
            switch id {
            case .x: return Color(red: 0.25, green: 0.85, blue: 0.64) // △
            case .a: return Color(red: 0.96, green: 0.42, blue: 0.42) // ○
            case .b: return Color(red: 0.49, green: 0.66, blue: 1.00) // ✕
            case .y: return Color(red: 0.89, green: 0.53, blue: 0.80) // □
            default: return .white
            }
        }
        return .white
    }
}

private struct HardwareRoundButton: View {
    let title: String
    var accessibilityName: String? = nil
    let fill: Color
    let textColor: Color
    let size: CGFloat
    let binding: KeyBinding
    let haptics: Bool
    let strength: HapticStrength
    let onKey: (Bool, Int, String, String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false

    var body: some View {
        Text(title)
            .font(.system(size: size * 0.36, weight: .black, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.65)
            .foregroundStyle(textColor)
            .frame(width: size, height: size)
            .background(fill, in: Circle())
            .overlay(Circle().strokeBorder(Color.white.opacity(isPressed ? 0.6 : 0.24), lineWidth: 1))
            .contentShape(Circle())
            .shadow(color: .black.opacity(0.45), radius: 4, y: isPressed ? 0 : 2)
            .scaleEffect((isPressed && !reduceMotion) ? 0.91 : 1.0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: isPressed)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(accessibilityName ?? title) button")
            .accessibilityHint("Press and hold to send \(binding.key)")
            .accessibilityAddTraits(.isButton)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !isPressed {
                            isPressed = true
                            HapticEngine.trigger(enabled: haptics, strength: strength)
                            onKey(true, binding.keyCode, binding.key, binding.code)
                        }
                    }
                    .onEnded { _ in
                        isPressed = false
                        onKey(false, binding.keyCode, binding.key, binding.code)
                    }
            )
            .onDisappear {
                if isPressed {
                    isPressed = false
                    onKey(false, binding.keyCode, binding.key, binding.code)
                }
            }
    }
}
