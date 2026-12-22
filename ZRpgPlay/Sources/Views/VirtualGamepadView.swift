import SwiftUI
import UIKit

struct VirtualGamepadView: View {
    @Binding var config: ControlConfig
    let isLandscape: Bool
    let isEditingLayout: Bool
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void

    @State private var dpadDragStart: CGSize = .zero
    @State private var actionsDragStart: CGSize = .zero

    private var currentOffsets: ControlOffsets {
        isLandscape ? config.landscapeOffsets : config.portraitOffsets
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
        }
    }

    // Dual Pill Pro: directionalControl (D-Pad or Analog Stick) + tilted 2x2 frosted action cluster.
    private var dualPillProOverlay: some View {
        let l1 = config.binding(for: .l1)
        let l2 = config.binding(for: .l2)
        let r1 = config.binding(for: .r1)
        let r2 = config.binding(for: .r2)
        let bx = config.binding(for: .x)
        let by = config.binding(for: .y)
        let ba = config.binding(for: .a)
        let bb = config.binding(for: .b)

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
                    .scaleEffect(config.scale)
                    .opacity(isEditingLayout ? 1.0 : config.opacity)
                    .overlay(editBorder("Drag D-Pad", active: isEditingLayout))
                    .offset(currentOffsets.dpadOffset)
                    .gesture(isEditingLayout ? dpadDragGesture : nil)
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
                    .scaleEffect(config.scale)
                    .opacity(isEditingLayout ? 1.0 : config.opacity)
                    .overlay(editBorder("Drag Buttons", active: isEditingLayout))
                    .offset(currentOffsets.actionsOffset)
                    .gesture(isEditingLayout ? actionsDragGesture : nil)
                    .padding(.trailing, isLandscape ? 24 : 16)
                    .padding(.bottom, isLandscape ? 22 : 30)
                }
            }
        }
        .allowsHitTesting(true)
    }

    // Neon Frame: color-coded diamond glass rings + L1/R1 tinted pills + single top-right toolbar.
    private var neonFrameOverlay: some View {
        let l1 = config.binding(for: .l1)
        let r1 = config.binding(for: .r1)
        let bx = config.binding(for: .x)
        let by = config.binding(for: .y)
        let ba = config.binding(for: .a)
        let bb = config.binding(for: .b)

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
                    .scaleEffect(config.scale)
                    .opacity(isEditingLayout ? 1.0 : config.opacity)
                    .overlay(editBorder("Drag D-Pad", active: isEditingLayout))
                    .offset(currentOffsets.dpadOffset)
                    .gesture(isEditingLayout ? dpadDragGesture : nil)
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
                    .scaleEffect(config.scale)
                    .opacity(isEditingLayout ? 1.0 : config.opacity)
                    .overlay(editBorder("Drag Buttons", active: isEditingLayout))
                    .offset(currentOffsets.actionsOffset)
                    .gesture(isEditingLayout ? actionsDragGesture : nil)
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
        let l1 = config.binding(for: .l1)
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
        .scaleEffect(config.scale)
        .opacity(isEditingLayout ? 1.0 : config.opacity)
        .offset(currentOffsets.dpadOffset)
        .gesture(isEditingLayout ? dpadDragGesture : nil)
        .padding(.leading, isLandscape ? 12 : 8)
        .padding(.vertical, isLandscape ? 12 : 24)
    }

    private var handheldRightWing: some View {
        let r1 = config.binding(for: .r1)
        let bx = config.binding(for: .x)
        let by = config.binding(for: .y)
        let ba = config.binding(for: .a)
        let bb = config.binding(for: .b)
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
        .scaleEffect(config.scale)
        .opacity(isEditingLayout ? 1.0 : config.opacity)
        .offset(currentOffsets.actionsOffset)
        .gesture(isEditingLayout ? actionsDragGesture : nil)
        .padding(.trailing, isLandscape ? 12 : 8)
        .padding(.vertical, isLandscape ? 12 : 24)
    }

    // Zen Glass: ultra-minimal ghost controls for visual novels, Ren'Py, and atmospheric RPGs.
    private var zenGlassOverlay: some View {
        let ba = config.binding(for: .a)
        let bx = config.binding(for: .x)

        return ZStack {
            VStack {
                Spacer()
                HStack {
                    directionalControl
                        .scaleEffect(config.scale * 0.9)
                        .opacity(isEditingLayout ? 1.0 : min(config.opacity, 0.52))
                        .overlay(editBorder("Drag Move", active: isEditingLayout))
                        .offset(currentOffsets.dpadOffset)
                        .gesture(isEditingLayout ? dpadDragGesture : nil)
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
                    .scaleEffect(config.scale)
                    .opacity(isEditingLayout ? 1.0 : min(config.opacity, 0.65))
                    .overlay(editBorder("Drag Buttons", active: isEditingLayout))
                    .offset(currentOffsets.actionsOffset)
                    .gesture(isEditingLayout ? actionsDragGesture : nil)
                    .padding(.trailing, isLandscape ? 24 : 18)
                    .padding(.bottom, isLandscape ? 20 : 28)
                }
            }
        }
        .allowsHitTesting(true)
    }

    // Crystal Edge (Arc Halo): frosted Liquid Glass, ergonomic thumb arc, semantic rings, zero artwork overlap.
    private var crystalEdgeOverlay: some View {
        let l1 = config.binding(for: .l1)
        let r1 = config.binding(for: .r1)
        let bx = config.binding(for: .x)
        let by = config.binding(for: .y)
        let ba = config.binding(for: .a)
        let bb = config.binding(for: .b)
        let bStart = config.binding(for: .start)
        let bSelect = config.binding(for: .select)

        return ZStack {
            // Left: L1 glass pill + Directional Control (D-Pad or Analog Stick)
            VStack {
                Spacer()
                HStack {
                    VStack(alignment: .leading, spacing: 14) {
                        if let l1 {
                            CrystalPillShoulder(
                                label: "L1 · OK",
                                tint: Color(red: 0.22, green: 0.74, blue: 0.97),
                                binding: l1,
                                haptics: config.hapticsEnabled,
                                onKey: onKey
                            )
                        }
                        directionalControl
                    }
                    .scaleEffect(config.scale)
                    .opacity(isEditingLayout ? 1.0 : config.opacity)
                    .overlay(editBorder("Drag D-Pad", active: isEditingLayout))
                    .offset(currentOffsets.dpadOffset)
                    .gesture(isEditingLayout ? dpadDragGesture : nil)
                    .padding(.leading, isLandscape ? 24 : 16)
                    .padding(.bottom, isLandscape ? 20 : 30)
                    Spacer()
                }
            }

            // Right: R1 glass pill + micro-pills (CTRL/SHIFT/R) + Arc Halo thumb buttons
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    VStack(alignment: .trailing, spacing: 10) {
                        if let r1 {
                            CrystalPillShoulder(
                                label: "R1 · BACK",
                                tint: Color(red: 0.98, green: 0.44, blue: 0.52),
                                binding: r1,
                                haptics: config.hapticsEnabled,
                                onKey: onKey
                            )
                        }

                        if config.showExtraKeys {
                            HStack(spacing: 6) {
                                CrystalMicroPill(label: "CTRL", keyCode: 17, key: "Control", code: "ControlLeft", haptics: config.hapticsEnabled, onKey: onKey)
                                CrystalMicroPill(label: "SHIFT", keyCode: 16, key: "Shift", code: "ShiftLeft", haptics: config.hapticsEnabled, onKey: onKey)
                                CrystalMicroPill(label: "R", keyCode: 82, key: "r", code: "KeyR", haptics: config.hapticsEnabled, onKey: onKey)
                            }
                        }

                        // Ergonomic right-thumb arc with color-coded frosted glass rings
                        ZStack(alignment: .bottomTrailing) {
                            if let bStart {
                                CrystalArcButton(
                                    label: bStart.displayLabel(showActionNames: config.showActionLabels),
                                    size: 40,
                                    tint: Color(red: 0.65, green: 0.55, blue: 0.98),
                                    binding: bStart,
                                    haptics: config.hapticsEnabled,
                                    onKey: onKey
                                )
                                .offset(x: -14, y: -86)
                            }
                            if let by {
                                CrystalArcButton(
                                    label: by.displayLabel(showActionNames: config.showActionLabels),
                                    size: 42,
                                    tint: Color(red: 0.96, green: 0.62, blue: 0.04),
                                    binding: by,
                                    haptics: config.hapticsEnabled,
                                    onKey: onKey
                                )
                                .offset(x: -68, y: -74)
                            }
                            if let bx {
                                CrystalArcButton(
                                    label: bx.displayLabel(showActionNames: config.showActionLabels),
                                    size: 46,
                                    tint: Color(red: 0.98, green: 0.44, blue: 0.52),
                                    binding: bx,
                                    haptics: config.hapticsEnabled,
                                    onKey: onKey
                                )
                                .offset(x: -64, y: -20)
                            }
                            if let ba {
                                CrystalArcButton(
                                    label: ba.displayLabel(showActionNames: config.showActionLabels),
                                    size: 56,
                                    tint: Color(red: 0.22, green: 0.74, blue: 0.97),
                                    binding: ba,
                                    haptics: config.hapticsEnabled,
                                    onKey: onKey
                                )
                            } else if let bb {
                                CrystalArcButton(
                                    label: bb.displayLabel(showActionNames: config.showActionLabels),
                                    size: 56,
                                    tint: Color(red: 0.22, green: 0.74, blue: 0.97),
                                    binding: bb,
                                    haptics: config.hapticsEnabled,
                                    onKey: onKey
                                )
                            }
                            if let bSelect {
                                CrystalMicroPill(
                                    label: bSelect.displayLabel(showActionNames: config.showActionLabels),
                                    keyCode: bSelect.keyCode,
                                    key: bSelect.key,
                                    code: bSelect.code,
                                    haptics: config.hapticsEnabled,
                                    onKey: onKey
                                )
                                .offset(x: -116, y: -4)
                            }
                        }
                        .frame(width: 148, height: 132, alignment: .bottomTrailing)
                    }
                    .scaleEffect(config.scale)
                    .opacity(isEditingLayout ? 1.0 : config.opacity)
                    .overlay(editBorder("Drag Buttons", active: isEditingLayout))
                    .offset(currentOffsets.actionsOffset)
                    .gesture(isEditingLayout ? actionsDragGesture : nil)
                    .padding(.trailing, isLandscape ? 22 : 16)
                    .padding(.bottom, isLandscape ? 18 : 28)
                }
            }
        }
        .allowsHitTesting(true)
    }

    private var joiPlayOverlay: some View {
        let l1 = config.binding(for: .l1)
        let r1 = config.binding(for: .r1)
        let bx = config.binding(for: .x)
        let by = config.binding(for: .y)
        let ba = config.binding(for: .a)
        let bb = config.binding(for: .b)
        let bStart = config.binding(for: .start)
        let bSelect = config.binding(for: .select)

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
                    .scaleEffect(config.scale)
                    .opacity(isEditingLayout ? 1.0 : config.opacity)
                    .overlay(editBorder("Drag D-Pad", active: isEditingLayout))
                    .offset(currentOffsets.dpadOffset)
                    .gesture(isEditingLayout ? dpadDragGesture : nil)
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
                    .scaleEffect(config.scale)
                    .opacity(isEditingLayout ? 1.0 : config.opacity)
                    .overlay(editBorder("Drag Buttons", active: isEditingLayout))
                    .offset(currentOffsets.actionsOffset)
                    .gesture(isEditingLayout ? actionsDragGesture : nil)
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
                        .scaleEffect(config.scale)
                        .opacity(isEditingLayout ? 1.0 : config.opacity)
                        .overlay(editBorder("Drag D-Pad", active: isEditingLayout))
                        .offset(currentOffsets.dpadOffset)
                        .gesture(isEditingLayout ? dpadDragGesture : nil)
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
                        .scaleEffect(config.scale)
                        .opacity(isEditingLayout ? 1.0 : config.opacity)
                        .overlay(editBorder("Drag Buttons", active: isEditingLayout))
                        .offset(currentOffsets.actionsOffset)
                        .gesture(isEditingLayout ? actionsDragGesture : nil)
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
            AnalogStickControl(haptics: config.hapticsEnabled, onKey: onKey)
        } else {
            GlassDPadControl(haptics: config.hapticsEnabled, onKey: onKey)
        }
    }

    private var actionCluster: some View {
        VStack(spacing: 12) {
            HStack(spacing: 16) {
                GlassActionButton(label: "B", keyCode: 27, key: "Escape", code: "Escape", size: 54, haptics: config.hapticsEnabled, onKey: onKey)
                    .offset(y: 14)
                GlassActionButton(label: "A", keyCode: 13, key: "Enter", code: "Enter", size: 60, haptics: config.hapticsEnabled, onKey: onKey)
                    .offset(y: -6)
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
                updateDpadOffset(CGSize(
                    width: dpadDragStart.width + value.translation.width,
                    height: dpadDragStart.height + value.translation.height
                ))
            }
            .onEnded { _ in
                dpadDragStart = currentOffsets.dpadOffset
            }
    }

    private var actionsDragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                updateActionsOffset(CGSize(
                    width: actionsDragStart.width + value.translation.width,
                    height: actionsDragStart.height + value.translation.height
                ))
            }
            .onEnded { _ in
                actionsDragStart = currentOffsets.actionsOffset
            }
    }

    @ViewBuilder
    private func editBorder(_ title: String, active: Bool) -> some View {
        if active {
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                .foregroundStyle(Color.cyan)
                .overlay(alignment: .top) {
                    Text(title)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.cyan, in: Capsule())
                        .offset(y: -14)
                }
        }
    }
}

private struct GlassDPadControl: View {
    let haptics: Bool
    let onKey: (Bool, Int, String, String) -> Void

    @State private var activeDirections: Set<String> = []
    private let generator = UIImpactFeedbackGenerator(style: .light)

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
    }

    private func applyDirections(_ next: Set<String>) {
        if next == activeDirections { return }
        let added = next.subtracting(activeDirections)
        let removed = activeDirections.subtracting(next)

        if haptics && !added.isEmpty {
            generator.impactOccurred()
        }

        for dir in removed { send(dir, down: false) }
        for dir in added { send(dir, down: true) }
        activeDirections = next
    }

    private func send(_ dir: String, down: Bool) {
        switch dir {
        case "up": onKey(down, 38, "ArrowUp", "ArrowUp")
        case "down": onKey(down, 40, "ArrowDown", "ArrowDown")
        case "left": onKey(down, 37, "ArrowLeft", "ArrowLeft")
        case "right": onKey(down, 39, "ArrowRight", "ArrowRight")
        default: break
        }
    }
}

private struct AnalogStickControl: View {
    let haptics: Bool
    let onKey: (Bool, Int, String, String) -> Void

    @State private var knobOffset: CGSize = .zero
    @State private var activeDirections: Set<String> = []
    private let generator = UIImpactFeedbackGenerator(style: .light)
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
                .overlay(Circle().stroke(Color.white.opacity(0.45), lineWidth: 1))
                .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
                .offset(knobOffset)
        }
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let dx = value.location.x - 66
                    let dy = value.location.y - 66
                    let dist = sqrt(dx * dx + dy * dy)
                    let clamped = min(dist, maxRadius)
                    let angle = atan2(dy, dx)
                    knobOffset = CGSize(width: cos(angle) * clamped, height: sin(angle) * clamped)

                    var next = Set<String>()
                    if dx < -18 { next.insert("left") }
                    if dx > 18 { next.insert("right") }
                    if dy < -18 { next.insert("up") }
                    if dy > 18 { next.insert("down") }
                    applyDirections(next)
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                        knobOffset = .zero
                    }
                    applyDirections([])
                }
        )
    }

    private func applyDirections(_ next: Set<String>) {
        if next == activeDirections { return }
        let added = next.subtracting(activeDirections)
        let removed = activeDirections.subtracting(next)
        if haptics && !added.isEmpty { generator.impactOccurred() }

        for dir in removed { send(dir, down: false) }
        for dir in added { send(dir, down: true) }
        activeDirections = next
    }

    private func send(_ dir: String, down: Bool) {
        switch dir {
        case "up": onKey(down, 38, "ArrowUp", "ArrowUp")
        case "down": onKey(down, 40, "ArrowDown", "ArrowDown")
        case "left": onKey(down, 37, "ArrowLeft", "ArrowLeft")
        case "right": onKey(down, 39, "ArrowRight", "ArrowRight")
        default: break
        }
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

    @State private var isPressed = false
    private let generator = UIImpactFeedbackGenerator(style: .medium)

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
                .foregroundStyle(.white)
        }
        .scaleEffect(isPressed ? 0.92 : 1.0)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        isPressed = true
                        if haptics { generator.impactOccurred() }
                        onKey(true, keyCode, key, code)
                    }
                }
                .onEnded { _ in
                    isPressed = false
                    onKey(false, keyCode, key, code)
                }
        )
    }
}

private struct DualPillSquareButton: View {
    let label: String
    let tint: Color
    let binding: KeyBinding
    let haptics: Bool
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void

    @State private var pressed = false

    var body: some View {
        Text(label)
            .font(.system(size: 11, weight: .bold))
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
            .shadow(color: pressed ? tint.opacity(0.55) : .clear, radius: 10)
            .rotationEffect(.degrees(8))
            .scaleEffect(pressed ? 0.92 : 1.0)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        if haptics { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
                        onKey(true, binding.keyCode, binding.key, binding.code)
                    }
                    .onEnded { _ in
                        pressed = false
                        onKey(false, binding.keyCode, binding.key, binding.code)
                    }
            )
    }
}

private struct CrystalPillShoulder: View {
    let label: String
    let tint: Color
    let binding: KeyBinding
    let haptics: Bool
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void

    @State private var pressed = false

    var body: some View {
        Text(label)
            .font(.system(size: 10, weight: .bold))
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
            .shadow(color: pressed ? tint.opacity(0.55) : .clear, radius: 10)
            .scaleEffect(pressed ? 0.93 : 1.0)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        if haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                        onKey(true, binding.keyCode, binding.key, binding.code)
                    }
                    .onEnded { _ in
                        pressed = false
                        onKey(false, binding.keyCode, binding.key, binding.code)
                    }
            )
    }
}

private struct CrystalMicroPill: View {
    let label: String
    let keyCode: Int
    let key: String
    let code: String
    let haptics: Bool
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void

    @State private var pressed = false

    var body: some View {
        Text(label)
            .font(.system(size: 9.5, weight: .bold))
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
            .scaleEffect(pressed ? 0.92 : 1.0)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        if haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                        onKey(true, keyCode, key, code)
                    }
                    .onEnded { _ in
                        pressed = false
                        onKey(false, keyCode, key, code)
                    }
            )
    }
}

private struct CrystalArcButton: View {
    let label: String
    let size: CGFloat
    let tint: Color
    let binding: KeyBinding
    let haptics: Bool
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void

    @State private var pressed = false

    var body: some View {
        Text(label)
            .font(.system(size: size >= 52 ? 12 : 10, weight: .bold))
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
            .shadow(color: pressed ? tint.opacity(0.65) : tint.opacity(0.18), radius: pressed ? 14 : 6)
            .scaleEffect(pressed ? 0.91 : 1.0)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        if haptics { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
                        onKey(true, binding.keyCode, binding.key, binding.code)
                    }
                    .onEnded { _ in
                        pressed = false
                        onKey(false, binding.keyCode, binding.key, binding.code)
                    }
            )
    }
}

private struct JoiShoulderButton: View {
    let binding: KeyBinding
    let haptics: Bool
    let onKey: (Bool, Int, String, String) -> Void

    @State private var isPressed = false
    private let generator = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        Text(binding.label)
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .lineLimit(1)
            .frame(minWidth: 74, minHeight: 34)
            .padding(.horizontal, 10)
            .background(Color(red: 0.14, green: 0.14, blue: 0.16).opacity(isPressed ? 0.98 : 0.85), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(Color.white.opacity(isPressed ? 0.65 : 0.28), lineWidth: 1))
            .scaleEffect(isPressed ? 0.94 : 1.0)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !isPressed {
                            isPressed = true
                            if haptics { generator.impactOccurred() }
                            onKey(true, binding.keyCode, binding.key, binding.code)
                        }
                    }
                    .onEnded { _ in
                        isPressed = false
                        onKey(false, binding.keyCode, binding.key, binding.code)
                    }
            )
    }
}

private struct JoiRoundButton: View {
    let binding: KeyBinding
    let haptics: Bool
    let onKey: (Bool, Int, String, String) -> Void

    @State private var isPressed = false
    private let generator = UIImpactFeedbackGenerator(style: .medium)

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
        .scaleEffect(isPressed ? 0.92 : 1.0)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        isPressed = true
                        if haptics { generator.impactOccurred() }
                        onKey(true, binding.keyCode, binding.key, binding.code)
                    }
                }
                .onEnded { _ in
                    isPressed = false
                    onKey(false, binding.keyCode, binding.key, binding.code)
                }
        )
    }
}

private struct GlassMiniPill: View {
    let label: String
    let keyCode: Int
    let key: String
    let code: String
    let haptics: Bool
    let onKey: (Bool, Int, String, String) -> Void

    @State private var isPressed = false
    private let generator = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        Text(label)
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .foregroundStyle(.white.opacity(0.92))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(isPressed ? 0.65 : 0.22), lineWidth: 0.8))
            .scaleEffect(isPressed ? 0.92 : 1.0)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !isPressed {
                            isPressed = true
                            if haptics { generator.impactOccurred() }
                            onKey(true, keyCode, key, code)
                        }
                    }
                    .onEnded { _ in
                        isPressed = false
                        onKey(false, keyCode, key, code)
                    }
            )
    }
}
