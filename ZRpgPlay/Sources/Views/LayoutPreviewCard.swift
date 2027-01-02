import SwiftUI

/// Live miniature visual preview of the selected controller layout inside Controllers sheet.
struct LayoutPreviewCard: View {
    let style: ControlStyle
    let directional: DirectionalStyle
    let accent: Color

    var body: some View {
        ZStack {
            // Landscape mini phone canvas
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                )

            // 4:3 game artwork area
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [accent.opacity(0.28), Color(red: 0.08, green: 0.09, blue: 0.14)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .aspectRatio(4 / 3, contentMode: .fit)
                .overlay(Rectangle().strokeBorder(Color.white.opacity(0.06), lineWidth: 0.6))
                .padding(.vertical, 6)
                .overlay(
                    Text("4:3")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.28))
                        .accessibilityHidden(true)
                )

            // Controls overlay preview
            if style == .touchOnly {
                Text("Controls Hidden (Touch Only)")
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .foregroundStyle(.white.opacity(0.6))
            } else {
                HStack {
                    leftPreview
                    Spacer()
                    rightPreview
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }

            // Toolbar indicator preview
            toolbarPreview

            if style != .touchOnly {
                VStack {
                    Spacer()
                    Text(style.shortTitle)
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.55), in: Capsule())
                        .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
                        .padding(.bottom, 6)
                }
            }
        }
        .frame(height: 118)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(style.rawValue) layout preview with \(directional.rawValue)")
    }

    @ViewBuilder
    private var toolbarPreview: some View {
        switch style {
        case .crystalEdge, .dualPillPro:
            VStack {
                HStack {
                    Capsule().fill(Color.white.opacity(0.22)).frame(width: 44, height: 10)
                    Spacer()
                    Capsule().fill(Color.white.opacity(0.22)).frame(width: 56, height: 10)
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
                Spacer()
            }
        case .neonFrame:
            VStack {
                HStack {
                    Spacer()
                    Capsule().fill(accent.opacity(0.35)).frame(width: 74, height: 10)
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
                Spacer()
            }
        case .joiPlayPad:
            VStack {
                Capsule().fill(Color.white.opacity(0.22)).frame(width: 72, height: 11)
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5))
                    .padding(.top, 8)
                Spacer()
            }
        default:
            VStack {
                HStack {
                    Spacer()
                    Capsule().fill(Color.white.opacity(0.22)).frame(width: 22, height: 10)
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
                Spacer()
            }
        }
    }

    private var leftPreview: some View {
        VStack(spacing: 6) {
            if style == .crystalEdge || style == .neonFrame || style == .handheldWings || style == .joiPlayPad {
                Capsule()
                    .fill(accent.opacity(0.28))
                    .frame(width: 34, height: 9)
            }
            if directional == .joystick {
                Circle()
                    .strokeBorder(accent.opacity(0.6), lineWidth: 1.5)
                    .frame(width: 42, height: 42)
                    .overlay(Circle().fill(Color.white.opacity(0.26)).frame(width: 18, height: 18))
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.22)).frame(width: 14, height: 40)
                    RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.22)).frame(width: 40, height: 14)
                }
            }
        }
        .padding(style == .handheldWings ? 8 : 0)
        .background(style == .handheldWings ? Color.white.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityHidden(true)
    }

    private var rightPreview: some View {
        VStack(spacing: 6) {
            if style == .crystalEdge || style == .neonFrame || style == .handheldWings || style == .joiPlayPad {
                Capsule()
                    .fill(Color.pink.opacity(0.32))
                    .frame(width: 34, height: 9)
            }
            switch style {
            case .dualPillPro:
                VStack(spacing: 4) {
                    HStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 5).fill(Color.white.opacity(0.22)).frame(width: 18, height: 18)
                        RoundedRectangle(cornerRadius: 5).fill(Color.white.opacity(0.22)).frame(width: 18, height: 18)
                    }
                    HStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 5).fill(Color.white.opacity(0.22)).frame(width: 18, height: 18)
                        RoundedRectangle(cornerRadius: 5).fill(accent.opacity(0.55)).frame(width: 18, height: 18)
                    }
                }
                .rotationEffect(.degrees(-8))
            case .zenGlass:
                HStack(alignment: .bottom, spacing: 6) {
                    Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1.2).frame(width: 16, height: 16)
                    Circle().fill(accent.opacity(0.25)).overlay(Circle().strokeBorder(accent.opacity(0.75), lineWidth: 1.4)).frame(width: 24, height: 24)
                }
            case .neonFrame:
                ZStack {
                    Circle().strokeBorder(Color.purple, lineWidth: 1.5).frame(width: 16, height: 16).offset(y: -14)
                    Circle().strokeBorder(Color.orange, lineWidth: 1.5).frame(width: 16, height: 16).offset(x: -14)
                    Circle().strokeBorder(Color.pink, lineWidth: 1.5).frame(width: 16, height: 16).offset(x: 14)
                    Circle().strokeBorder(Color.cyan, lineWidth: 1.5).frame(width: 16, height: 16).offset(y: 14)
                }
                .frame(width: 46, height: 46)
            case .crystalEdge:
                ZStack {
                    Circle().strokeBorder(Color.purple.opacity(0.8), lineWidth: 1.4).frame(width: 14, height: 14).offset(x: -4, y: -26)
                    Circle().strokeBorder(Color.orange.opacity(0.8), lineWidth: 1.4).frame(width: 14, height: 14).offset(x: -22, y: -18)
                    Circle().strokeBorder(Color.pink.opacity(0.8), lineWidth: 1.4).frame(width: 16, height: 16).offset(x: -20, y: -2)
                    Circle().fill(accent.opacity(0.28)).overlay(Circle().strokeBorder(accent, lineWidth: 1.5)).frame(width: 22, height: 22)
                }
                .frame(width: 46, height: 46, alignment: .bottomTrailing)
            case .ps1Matte:
                ZStack {
                    Circle().strokeBorder(Color(white: 0.72), lineWidth: 1.4).frame(width: 15, height: 15).offset(y: -14)
                    Circle().strokeBorder(Color(white: 0.72), lineWidth: 1.4).frame(width: 15, height: 15).offset(x: -14)
                    Circle().strokeBorder(Color(white: 0.72), lineWidth: 1.4).frame(width: 15, height: 15).offset(x: 14)
                    Circle().strokeBorder(Color(white: 0.72), lineWidth: 1.4).frame(width: 15, height: 15).offset(y: 14)
                }
                .frame(width: 46, height: 46)
            case .gbaIndigo:
                HStack(spacing: 6) {
                    Circle().fill(Color(red: 0.66, green: 0.65, blue: 0.72)).frame(width: 18, height: 18).offset(y: 4)
                    Circle().fill(Color(red: 0.66, green: 0.65, blue: 0.72)).frame(width: 18, height: 18).offset(y: -4)
                }
            case .snesClassic:
                ZStack {
                    Circle().fill(Color(red: 0.68, green: 0.60, blue: 0.88)).frame(width: 14, height: 14).offset(y: -13)
                    Circle().fill(Color(red: 0.68, green: 0.60, blue: 0.88)).frame(width: 14, height: 14).offset(x: -13)
                    Circle().fill(Color(red: 0.38, green: 0.25, blue: 0.66)).frame(width: 14, height: 14).offset(x: 13)
                    Circle().fill(Color(red: 0.38, green: 0.25, blue: 0.66)).frame(width: 14, height: 14).offset(y: 13)
                }
                .frame(width: 46, height: 46)
            case .titaniumPro:
                ZStack {
                    Circle().fill(Color(white: 0.22)).overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1)).frame(width: 15, height: 15).offset(y: -14)
                    Circle().fill(Color(white: 0.22)).overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1)).frame(width: 15, height: 15).offset(x: -14)
                    Circle().fill(Color(white: 0.22)).overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1)).frame(width: 15, height: 15).offset(x: 14)
                    Circle().fill(Color(white: 0.22)).overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1)).frame(width: 15, height: 15).offset(y: 14)
                }
                .frame(width: 46, height: 46)
            case .gamecubeIndigo:
                HStack(spacing: 5) {
                    Circle().fill(Color(red: 0.85, green: 0.18, blue: 0.14)).frame(width: 12, height: 12)
                    Circle().fill(Color(red: 0.12, green: 0.68, blue: 0.36)).frame(width: 20, height: 20)
                    Circle().fill(Color(red: 0.90, green: 0.72, blue: 0.10)).frame(width: 14, height: 14)
                }
            case .gbcAtomic, .dmgClassic:
                HStack(spacing: 6) {
                    Circle().fill(style == .dmgClassic ? Color(red: 0.65, green: 0.15, blue: 0.34) : Color(white: 0.25)).frame(width: 17, height: 17).offset(y: 4)
                    Circle().fill(style == .dmgClassic ? Color(red: 0.65, green: 0.15, blue: 0.34) : Color(white: 0.25)).frame(width: 17, height: 17).offset(y: -4)
                }
            case .nesClassic:
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3).fill(Color(white: 0.82)).frame(width: 18, height: 18).overlay(Circle().fill(Color.red).frame(width: 12, height: 12))
                    RoundedRectangle(cornerRadius: 3).fill(Color(white: 0.82)).frame(width: 18, height: 18).overlay(Circle().fill(Color.red).frame(width: 12, height: 12))
                }
            case .genesisArcade:
                VStack(spacing: 4) {
                    HStack(spacing: 4) {
                        Circle().fill(Color(white: 0.25)).frame(width: 12, height: 12)
                        Circle().fill(Color(white: 0.25)).frame(width: 12, height: 12)
                        Circle().fill(Color(white: 0.25)).frame(width: 12, height: 12)
                    }
                    HStack(spacing: 4) {
                        Circle().fill(Color(white: 0.15)).frame(width: 14, height: 14)
                        Circle().fill(Color(white: 0.15)).frame(width: 14, height: 14)
                        Circle().fill(Color(white: 0.15)).frame(width: 14, height: 14)
                    }
                }
            case .ndsOnyx, .pspBlack:
                ZStack {
                    Circle().fill(Color(white: 0.18)).overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1)).frame(width: 14, height: 14).offset(y: -13)
                    Circle().fill(Color(white: 0.18)).overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1)).frame(width: 14, height: 14).offset(x: -13)
                    Circle().fill(Color(white: 0.18)).overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1)).frame(width: 14, height: 14).offset(x: 13)
                    Circle().fill(Color(white: 0.18)).overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 1)).frame(width: 14, height: 14).offset(y: 13)
                }
                .frame(width: 46, height: 46)
            case .n64Charcoal:
                HStack(spacing: 5) {
                    Circle().fill(Color(red: 0.12, green: 0.68, blue: 0.36)).frame(width: 16, height: 16)
                    Circle().fill(Color(red: 0.14, green: 0.44, blue: 0.88)).frame(width: 18, height: 18).offset(y: 6)
                    Circle().fill(Color(red: 0.90, green: 0.72, blue: 0.10)).frame(width: 13, height: 13).offset(y: -8)
                }
            case .dreamcastPearl:
                ZStack {
                    Circle().fill(Color(red: 0.95, green: 0.76, blue: 0.16)).frame(width: 13, height: 13).offset(y: -13)
                    Circle().fill(Color(red: 0.18, green: 0.46, blue: 0.88)).frame(width: 13, height: 13).offset(x: -13)
                    Circle().fill(Color(red: 0.88, green: 0.24, blue: 0.24)).frame(width: 13, height: 13).offset(x: 13)
                    Circle().fill(Color(red: 0.18, green: 0.70, blue: 0.38)).frame(width: 13, height: 13).offset(y: 13)
                }
                .frame(width: 46, height: 46)
            case .wiiClassic:
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.85)).frame(width: 14, height: 22)
                    Circle().fill(Color(red: 0.14, green: 0.72, blue: 0.96)).frame(width: 16, height: 16)
                }
            case .ps2DualShock2:
                ZStack {
                    Circle().fill(Color(red: 0.25, green: 0.85, blue: 0.64)).frame(width: 12, height: 12).offset(y: -13)
                    Circle().fill(Color(red: 0.89, green: 0.53, blue: 0.80)).frame(width: 12, height: 12).offset(x: -13)
                    Circle().fill(Color(red: 0.96, green: 0.42, blue: 0.42)).frame(width: 12, height: 12).offset(x: 13)
                    Circle().fill(Color(red: 0.49, green: 0.66, blue: 1.00)).frame(width: 12, height: 12).offset(y: 13)
                }
                .frame(width: 46, height: 46)
            case .n3dsPearl:
                HStack(spacing: 6) {
                    Circle().fill(Color(red: 0.14, green: 0.76, blue: 0.96)).frame(width: 14, height: 14)
                    RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.85)).frame(width: 18, height: 18)
                }
            case .saturnBlack:
                HStack(spacing: 4) {
                    Circle().fill(Color(red: 0.22, green: 0.62, blue: 0.98)).frame(width: 13, height: 13)
                    Circle().fill(Color(red: 0.22, green: 0.62, blue: 0.98)).frame(width: 13, height: 13)
                    Circle().fill(Color(red: 0.22, green: 0.62, blue: 0.98)).frame(width: 13, height: 13)
                }
            case .arcadeStick:
                HStack(spacing: 8) {
                    Circle().fill(Color(red: 0.90, green: 0.24, blue: 0.22)).frame(width: 18, height: 18)
                    Circle().fill(Color(red: 0.98, green: 0.64, blue: 0.12)).frame(width: 14, height: 14)
                }
            case .vitaCrystal:
                HStack(spacing: 8) {
                    Circle().fill(Color(red: 0.16, green: 0.56, blue: 0.98)).frame(width: 14, height: 14)
                    Circle().fill(Color.white.opacity(0.3)).frame(width: 16, height: 16)
                }
            default:
                ZStack {
                    Circle().fill(Color.white.opacity(0.24)).frame(width: 16, height: 16).offset(x: -12, y: -8)
                    Circle().fill(accent.opacity(0.45)).frame(width: 18, height: 18).offset(x: 10, y: 6)
                }
                .frame(width: 44, height: 42)
            }
        }
        .padding(style == .handheldWings ? 8 : 0)
        .background(style == .handheldWings ? Color.white.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityHidden(true)
    }
}
