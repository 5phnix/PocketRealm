import SwiftUI

private struct SupporterPerk: Identifiable, Sendable {
    var id: String { title }
    let icon: String
    let title: String
    let detail: String
}

struct TipJarView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var copiedSource = false

    private static let perks: [SupporterPerk] = [
        SupporterPerk(icon: "bolt.fill", title: "Early-Access Beta IPAs", detail: "Try new Cheat Studio upgrades, touch modes, and engine optimizations early."),
        SupporterPerk(icon: "crown.fill", title: "Discord Supporter Role", detail: "Special badge & supporter chat inside the PocketRealm Discord."),
        SupporterPerk(icon: "ladybug.fill", title: "Priority Bug Fixes", detail: "Submit Diagnostic Reports to jump to the front of the fix queue."),
        SupporterPerk(icon: "checkmark.seal.fill", title: "Vote on the Roadmap", detail: "Help decide which engine or controller skin gets built next.")
    ]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    // Header message
                    VStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(store.themeConfig.accent.gradient.opacity(0.22))
                                .frame(width: 64, height: 64)
                            Image(systemName: "heart.fill")
                                .font(.title)
                                .foregroundStyle(store.themeConfig.accent.startColor)
                        }
                        .accessibilityHidden(true)
                        Text("Support PocketRealm")
                            .font(.title3.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.9)
                            .accessibilityAddTraits(.isHeader)
                            .foregroundStyle(AppColors.primaryText(colorScheme))
                        Text("PocketRealm is free and open-source. Zero ads, zero Apple cut — support directly via community links below.")
                            .font(.caption)
                            .lineLimit(3)
                            .foregroundStyle(AppColors.secondaryText(colorScheme))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                    }
                    .padding(.top, 4)

                    // Direct Support Links (Sideload-friendly — works outside the App Store!)
                    VStack(spacing: 10) {
                        linkCard(
                            url: SupportLinks.discordURL,
                            icon: "bubble.left.and.bubble.right.fill",
                            color: Color(red: 0.345, green: 0.396, blue: 0.949),
                            title: "Join the Discord",
                            subtitle: "Get beta news, help & supporter perks"
                        )

                        linkCard(
                            url: SupportLinks.githubSponsorsURL,
                            icon: "heart.circle.fill",
                            color: .pink,
                            title: "GitHub Sponsors",
                            subtitle: "One-time or monthly via GitHub"
                        )

                        if let kofiURL = SupportLinks.kofiURL {
                            linkCard(
                                url: kofiURL,
                                icon: "cup.and.saucer.fill",
                                color: .orange,
                                title: "Ko-fi",
                                subtitle: "Buy a coffee or join early access"
                            )
                        }

                        if let patreonURL = SupportLinks.patreonURL {
                            linkCard(
                                url: patreonURL,
                                icon: "sparkles",
                                color: .purple,
                                title: "Patreon",
                                subtitle: "Monthly supporter tiers & beta IPAs"
                            )
                        }

                        if let bmacURL = SupportLinks.buyMeACoffeeURL {
                            linkCard(
                                url: bmacURL,
                                icon: "mug.fill",
                                color: .yellow,
                                title: "Buy Me a Coffee",
                                subtitle: "Quick tip to fuel updates"
                            )
                        }
                    }

                    // One-Tap AltStore / SideStore Source Copy
                    Button {
                        UIPasteboard.general.string = SupportLinks.altStoreSourceString
                        withAnimation(reduceMotion ? nil : .default) { copiedSource = true }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: copiedSource ? "checkmark.circle.fill" : "square.and.arrow.down.on.square.fill")
                                .font(.title3)
                                .foregroundStyle(.white)
                                .frame(width: 42, height: 42)
                                .background(copiedSource ? Color.green : Color.cyan, in: RoundedRectangle(cornerRadius: 12))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(copiedSource ? "Copied AltStore / SideStore URL!" : "Copy AltStore / SideStore Feed")
                                    .font(.subheadline.weight(.bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .foregroundStyle(AppColors.primaryText(colorScheme))
                                Text("Paste into AltStore or SideStore for 1-tap updates")
                                    .font(.caption)
                                    .lineLimit(2)
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                            }
                            .accessibilityElement(children: .combine)
                            Spacer()
                            Image(systemName: "doc.on.doc")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.cyan)
                                .accessibilityHidden(true)
                        }
                        .padding(14)
                        .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 18))
                        .overlay(RoundedRectangle(cornerRadius: 18).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                        .contentShape(RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.96))
                    .accessibilityHint("Copies the AltStore and SideStore source URL to clipboard")
                    .task(id: copiedSource) {
                        guard copiedSource else { return }
                        try? await Task.sleep(nanoseconds: 2_000_000_000)
                        withAnimation(reduceMotion ? nil : .default) { copiedSource = false }
                    }

                    // Supporter Perks
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Supporter Perks")
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .accessibilityAddTraits(.isHeader)
                            .foregroundStyle(AppColors.secondaryText(colorScheme))
                            .textCase(.uppercase)

                        ForEach(Self.perks) { perk in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: perk.icon)
                                    .font(.subheadline.weight(.bold))
                                    .accessibilityHidden(true)
                                    .foregroundStyle(store.themeConfig.accent.startColor)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(perk.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(AppColors.primaryText(colorScheme))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                    Text(perk.detail)
                                        .font(.caption)
                                        .lineLimit(3)
                                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                }
                .padding(16)
            }
            .background(AppColors.canvas(colorScheme).ignoresSafeArea())
            .navigationTitle("Support")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .buttonStyle(TactilePressStyle(scale: 0.94))
                        .accessibilityHint("Closes the Support sheet")
                }
            }
        }
    }

    private func linkCard(url: URL, icon: String, color: Color, title: String, subtitle: String) -> some View {
        Link(destination: url) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(color, in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppColors.primaryText(colorScheme))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(subtitle)
                        .font(.caption)
                        .lineLimit(2)
                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                }
                .accessibilityElement(children: .combine)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                    .accessibilityHidden(true)
            }
            .padding(14)
            .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(TactilePressStyle(scale: 0.96))
        .accessibilityHint("Opens \(title) in your browser")
    }
}
