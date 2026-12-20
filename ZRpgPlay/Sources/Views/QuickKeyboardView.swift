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
            .init(label: "F5", keyCode: 116, key: "F5", code: "F5"),
            .init(label: "F9", keyCode: 120, key: "F9", code: "F9"),
            .init(label: "F12", keyCode: 123, key: "F12", code: "F12")
        ],
        [
            .init(label: "CTRL", keyCode: 17, key: "Control", code: "ControlLeft"),
            .init(label: "SHIFT", keyCode: 16, key: "Shift", code: "ShiftLeft"),
            .init(label: "Z", keyCode: 90, key: "z", code: "KeyZ"),
            .init(label: "X", keyCode: 88, key: "x", code: "KeyX"),
            .init(label: "SPACE", keyCode: 32, key: " ", code: "Space"),
            .init(label: "ENTER", keyCode: 13, key: "Enter", code: "Enter")
        ]
    ]

    private let generator = UIImpactFeedbackGenerator(style: .light)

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
                                if haptics { generator.impactOccurred() }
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
                            .buttonStyle(.plain)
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
