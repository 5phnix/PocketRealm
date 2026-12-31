import SwiftUI
import UIKit

struct QuickKeyItem: Identifiable {
    let id = UUID()
    let label: String
    let keyCode: Int
    let key: String
    let code: String
}

struct QuickKeyboardBar: View {
    let haptics: Bool
    let onKey: (_ down: Bool, _ keyCode: Int, _ key: String, _ code: String) -> Void
    let onClose: () -> Void

    private let rows: [[QuickKeyItem]] = [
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

    private static let generator = UIImpactFeedbackGenerator(style: .light)

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Quick Keys")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.75))
                }
            }

            ForEach(0..<rows.count, id: \.self) { rowIndex in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(rows[rowIndex]) { item in
                            Button {
                                if haptics { Self.generator.impactOccurred() }
                                onKey(true, item.keyCode, item.key, item.code)
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                                    onKey(false, item.keyCode, item.key, item.code)
                                }
                            } label: {
                                Text(item.label)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Color.white.opacity(0.22), lineWidth: 0.7))
                            }
                            .buttonStyle(TactilePressStyle(scale: 0.92))
                        }
                    }
                }
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.2), lineWidth: 0.8))
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }
}
