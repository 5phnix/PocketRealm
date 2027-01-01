import SwiftUI

/// Reusable tactile press & entrance animations for PocketRealm.
struct TactilePressStyle: ButtonStyle {
    var scale: CGFloat = 0.93
    var haptics: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let feedback = UIImpactFeedbackGenerator(style: .light)

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect((configuration.isPressed && !reduceMotion) ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.65), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { isPressed in
                if isPressed && haptics {
                    Self.feedback.prepare()
                    Self.feedback.impactOccurred()
                }
            }
    }
}

struct GlowPressStyle: ButtonStyle {
    var tint: Color = .cyan
    var haptics: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let feedback = UIImpactFeedbackGenerator(style: .medium)

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect((configuration.isPressed && !reduceMotion) ? 0.95 : 1.0)
            .shadow(color: tint.opacity(configuration.isPressed ? 0.65 : 0.28), radius: (configuration.isPressed && !reduceMotion) ? 16 : 8, y: (configuration.isPressed && !reduceMotion) ? 2 : 5)
            .animation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.62), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { isPressed in
                if isPressed && haptics {
                    Self.feedback.prepare()
                    Self.feedback.impactOccurred()
                }
            }
    }
}

extension View {
    func tactilePress(scale: CGFloat = 0.93, haptics: Bool = true) -> some View {
        buttonStyle(TactilePressStyle(scale: scale, haptics: haptics))
    }

    func glowPress(_ tint: Color = .cyan, haptics: Bool = true) -> some View {
        buttonStyle(GlowPressStyle(tint: tint, haptics: haptics))
    }
}
