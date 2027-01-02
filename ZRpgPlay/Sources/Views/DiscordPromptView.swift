import SwiftUI

struct DiscordPromptView: View {
    @Environment(\.colorScheme) private var colorScheme
    let onDismiss: () -> Void
    let onDontShowAgain: () -> Void

    private let discordBlurple = Color(red: 0.345, green: 0.396, blue: 0.949)

    var body: some View {
        ZStack {
            Color.black.opacity(0.58)
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)
                .accessibilityLabel("Dismiss Discord prompt")
                .accessibilityHint("Closes the prompt for this session")
                .accessibilityAddTraits(.isButton)

            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(discordBlurple.opacity(0.18))
                        .frame(width: 72, height: 72)
                        .accessibilityHidden(true)
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.system(size: 32, weight: .semibold))
                        .foregroundStyle(discordBlurple)
                        .accessibilityHidden(true)
                }
                .padding(.top, 4)

                VStack(spacing: 6) {
                    Text("Join the PocketRealm Discord!")
                        .font(.headline.weight(.bold))
                        .lineLimit(2)
                        .accessibilityAddTraits(.isHeader)
                        .foregroundStyle(AppColors.primaryText(colorScheme))
                        .multilineTextAlignment(.center)
                    Text("Get game compatibility lists, early beta builds, help & share your feedback directly with 5phnix.")
                        .font(.caption)
                        .lineLimit(3)
                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 6)
                }

                VStack(spacing: 8) {
                    Link(destination: SupportLinks.discordURL) {
                        Label("Join Discord Server", systemImage: "arrow.up.right.circle.fill")
                            .font(.subheadline.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(discordBlurple, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.96))
                    .accessibilityHint("Opens the PocketRealm Discord invite link")
                    .simultaneousGesture(TapGesture().onEnded {
                        onDismiss()
                    })

                    HStack(spacing: 10) {
                        Button("Maybe Later", action: onDismiss)
                            .accessibilityHint("Closes the prompt for this session")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppColors.primaryText(colorScheme).opacity(0.8))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(AppColors.surface(colorScheme), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .buttonStyle(TactilePressStyle(scale: 0.96))

                        Button("Don't Show Again", action: onDontShowAgain)
                            .accessibilityHint("Permanently hides this Discord invite prompt")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppColors.secondaryText(colorScheme))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(AppColors.surface(colorScheme).opacity(0.6), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .buttonStyle(TactilePressStyle(scale: 0.96))
                    }
                }
            }
            .padding(22)
            .frame(maxWidth: 330)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(AppColors.border(colorScheme), lineWidth: 0.9)
            )
            .shadow(color: .black.opacity(0.55), radius: 28, y: 12)
            .padding(20)
            .accessibilityAddTraits(.isModal)
        }
    }
}
