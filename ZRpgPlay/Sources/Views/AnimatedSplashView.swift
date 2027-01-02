import SwiftUI

/// Smooth Liquid Glass launch reveal animation played once when opening PocketRealm.
struct AnimatedSplashView: View {
    let accent: AccentTheme
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var logoScale: CGFloat = 0.68
    @State private var logoOpacity: Double = 0
    @State private var ringScale: CGFloat = 0.85
    @State private var ringOpacity: Double = 0.75
    @State private var textOffset: CGFloat = 14
    @State private var textOpacity: Double = 0
    @State private var dismissing = false

    var body: some View {
        ZStack {
            // Deep obsidian base with subtle theme glow
            Color(red: 0.05, green: 0.055, blue: 0.08)
                .ignoresSafeArea()

            Circle()
                .fill(accent.startColor.opacity(0.26))
                .frame(width: 280, height: 280)
                .blur(radius: 75)
                .scaleEffect(logoScale * 1.15)
                .opacity(logoOpacity)
                .accessibilityHidden(true)

            Circle()
                .fill(accent.endColor.opacity(0.18))
                .frame(width: 220, height: 220)
                .blur(radius: 70)
                .offset(x: 40, y: 40)
                .opacity(logoOpacity)
                .accessibilityHidden(true)

            VStack(spacing: 18) {
                ZStack {
                    // Expanding pulse ring
                    RoundedRectangle(cornerRadius: 34)
                        .strokeBorder(accent.gradient, lineWidth: 2)
                        .frame(width: 112, height: 112)
                        .scaleEffect(ringScale)
                        .opacity(ringOpacity)
                        .accessibilityHidden(true)

                    // Frosted glowing logo badge
                    RoundedRectangle(cornerRadius: 28)
                        .fill(accent.gradient)
                        .frame(width: 96, height: 96)
                        .shadow(color: accent.startColor.opacity(0.55), radius: 24, y: 8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 28)
                                .strokeBorder(Color.white.opacity(0.32), lineWidth: 1.2)
                        )
                        .overlay(
                            Image(systemName: "gamecontroller.fill")
                                .font(.system(size: 42, weight: .bold))
                                .foregroundStyle(.white)
                                .accessibilityHidden(true)
                                .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
                        )
                }
                .scaleEffect(logoScale)
                .opacity(logoOpacity)

                VStack(spacing: 5) {
                    Text("PocketRealm")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .foregroundStyle(.white)
                        .tracking(-0.4)

                    Text("MULTI-ENGINE RUNNER")
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1)
                        .foregroundStyle(.white.opacity(0.55))
                        .tracking(2.4)

                    if let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
                        Text("v\(ver)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                            .foregroundStyle(.white.opacity(0.35))
                            .padding(.top, 2)
                    }
                }
                .offset(y: textOffset)
                .opacity(textOpacity)
            }
        }
        .opacity(dismissing ? 0 : 1)
        .scaleEffect((dismissing && !reduceMotion) ? 1.04 : 1.0)
        .allowsHitTesting(!dismissing)
        .contentShape(Rectangle())
        .onTapGesture {
            dismissSplash()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("PocketRealm splash screen. Tap to skip.")
        .accessibilityHint("Skips the launch splash animation")
        .accessibilityAddTraits(.isButton)
        .onAppear {
            if reduceMotion {
                logoScale = 1.0
                logoOpacity = 1.0
                ringOpacity = 0.0
                textOffset = 0
                textOpacity = 1.0
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    dismissSplash()
                }
                return
            }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
                logoScale = 1.0
                logoOpacity = 1.0
            }
            withAnimation(.easeOut(duration: 0.85)) {
                ringScale = 1.55
                ringOpacity = 0.0
            }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8).delay(0.16)) {
                textOffset = 0
                textOpacity = 1.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.08) {
                dismissSplash()
            }
        }
    }

    private func dismissSplash() {
        guard !dismissing else { return }
        withAnimation(.easeInOut(duration: reduceMotion ? 0.15 : 0.34)) {
            dismissing = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.16 : 0.36)) {
            onFinish()
        }
    }
}
