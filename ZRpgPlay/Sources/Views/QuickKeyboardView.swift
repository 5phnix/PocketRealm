import SwiftUI
import UIKit

struct QuickKeyItem: Identifiable, Sendable {
    var id: String { code }
    let label: String
    let keyCode: Int
    let key: String
    let code: String
}

struct QuickKeyboardBar: View {
    let haptics: Bool
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void
    let onClose: () -> Void

    @State private var shiftLocked = false
    @State private var ctrlLocked = false

    private static let rows: [[QuickKeyItem]] = [
        [
            .init(label: "ESC", keyCode: 27, key: "Escape", code: "Escape"),
            .init(label: "TAB", keyCode: 9, key: "Tab", code: "Tab"),
            .init(label: "Q", keyCode: 81, key: "q", code: "KeyQ"),
            .init(label: "W", keyCode: 87, key: "w", code: "KeyW"),
            .init(label: "E", keyCode: 69, key: "e", code: "KeyE"),
            .init(label: "R", keyCode: 82, key: "r", code: "KeyR"),
            .init(label: "PGU", keyCode: 33, key: "PageUp", code: "PageUp"),
            .init(label: "PGD", keyCode: 34, key: "PageDown", code: "PageDown"),
            .init(label: "F1", keyCode: 112, key: "F1", code: "F1"),
            .init(label: "F5", keyCode: 116, key: "F5", code: "F5"),
            .init(label: "F8", keyCode: 119, key: "F8", code: "F8"),
            .init(label: "F9", keyCode: 120, key: "F9", code: "F9"),
            .init(label: "F12", keyCode: 123, key: "F12", code: "F12")
        ],
        [
            .init(label: "CTRL", keyCode: 17, key: "Control", code: "ControlLeft"),
            .init(label: "SHIFT", keyCode: 16, key: "Shift", code: "ShiftLeft"),
            .init(label: "A", keyCode: 65, key: "a", code: "KeyA"),
            .init(label: "S", keyCode: 83, key: "s", code: "KeyS"),
            .init(label: "D", keyCode: 68, key: "d", code: "KeyD"),
            .init(label: "Z", keyCode: 90, key: "z", code: "KeyZ"),
            .init(label: "X", keyCode: 88, key: "x", code: "KeyX"),
            .init(label: "C", keyCode: 67, key: "c", code: "KeyC"),
            .init(label: "BKSP", keyCode: 8, key: "Backspace", code: "Backspace"),
            .init(label: "SPACE", keyCode: 32, key: " ", code: "Space"),
            .init(label: "ENTER", keyCode: 13, key: "Enter", code: "Enter")
        ]
    ]

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Quick Keys")
                    .font(.caption.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .accessibilityAddTraits(.isHeader)
                    .foregroundStyle(.white.opacity(0.85))
                if shiftLocked || ctrlLocked {
                    Text([ctrlLocked ? "CTRL" : nil, shiftLocked ? "SHIFT" : nil].compactMap { $0 }.joined(separator: "+") + " LOCKED")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(.cyan)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.cyan.opacity(0.2), in: Capsule())
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .accessibilityLabel("Modifier keys locked")
                        .accessibilityAddTraits(.updatesFrequently)
                }
                Spacer()
                Button {
                    releaseHeldModifiers()
                    onClose()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.75))
                        .contentShape(Circle())
                }
                .buttonStyle(TactilePressStyle(scale: 0.92))
                .accessibilityLabel("Close Quick Keys")
                .accessibilityHint("Hides the quick keyboard bar")
            }

            ForEach(0..<Self.rows.count, id: \.self) { rowIndex in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Self.rows[rowIndex]) { item in
                            let isModifier = item.keyCode == 16 || item.keyCode == 17
                            let isLocked = (item.keyCode == 16 && shiftLocked) || (item.keyCode == 17 && ctrlLocked)
                            Button {
                                if item.keyCode == 16 {
                                    shiftLocked.toggle()
                                    onKey(shiftLocked, item.keyCode, item.key, item.code)
                                } else if item.keyCode == 17 {
                                    ctrlLocked.toggle()
                                    onKey(ctrlLocked, item.keyCode, item.key, item.code)
                                } else {
                                    onKey(true, item.keyCode, item.key, item.code)
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                                        onKey(false, item.keyCode, item.key, item.code)
                                    }
                                }
                            } label: {
                                HStack(spacing: 3) {
                                    if isModifier {
                                        Image(systemName: isLocked ? "lock.fill" : "lock.open")
                                            .font(.system(size: 9, weight: .bold))
                                            .accessibilityHidden(true)
                                    }
                                    Text(item.label)
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.75)
                                }
                                .foregroundStyle(isLocked ? .black : .white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(
                                    (isLocked ? Color.cyan : Color.white.opacity(0.14)),
                                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(isLocked ? Color.cyan : Color.white.opacity(0.22), lineWidth: 0.7)
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            }
                            .buttonStyle(TactilePressStyle(scale: 0.92, haptics: haptics))
                            .accessibilityLabel(isModifier ? (isLocked ? "Unlock \(item.label)" : "Lock \(item.label)") : item.label)
                            .accessibilityHint(isModifier ? "Toggles holding \(item.label) down" : "Sends \(item.label) key press")
                            .accessibilityAddTraits(isLocked ? .isSelected : [])
                        }
                    }
                }
            }
        }
        .onDisappear {
            releaseHeldModifiers()
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.2), lineWidth: 0.8))
        .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }

    private func releaseHeldModifiers() {
        if shiftLocked {
            shiftLocked = false
            onKey(false, 16, "Shift", "ShiftLeft")
        }
        if ctrlLocked {
            ctrlLocked = false
            onKey(false, 17, "Control", "ControlLeft")
        }
    }
}
