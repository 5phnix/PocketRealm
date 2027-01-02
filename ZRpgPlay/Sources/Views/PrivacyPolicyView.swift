import SwiftUI

struct PrivacyPolicyView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    policyCard(
                        title: "No Data Collection",
                        body: "PocketRealm does not collect, track, sell, or upload your personal information, game files, save data, or screenshots to any server."
                    )
                    policyCard(
                        title: "100% On-Device Storage",
                        body: "All imported games, saves, decrypted caches, and screenshots stay strictly on your iPhone/iPad inside Files → On My iPhone → PocketRealm."
                    )
                    policyCard(
                        title: "Local Wi-Fi Transfer",
                        body: "When you enable Wi-Fi Upload, a temporary HTTP server runs only on your local network so you can send files directly from your PC browser."
                    )
                    policyCard(
                        title: "Screenshots",
                        body: "Screenshots are saved locally inside PocketRealm → Screenshots and are only shared if you choose Share."
                    )
                    policyCard(
                        title: "Optional Sync & Online Services",
                        body: "iCloud Drive, WebDAV Save Sync, RetroAchievements, and GitHub update/boxart lookups only run when you configure or trigger them."
                    )
                }
                .padding(16)
            }
            .background(AppColors.canvas(colorScheme).ignoresSafeArea())
            .navigationTitle("Privacy Policy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .buttonStyle(TactilePressStyle(scale: 0.94))
                        .accessibilityHint("Closes the privacy policy")
                }
            }
        }
    }

    private func policyCard(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .accessibilityAddTraits(.isHeader)
                .foregroundStyle(AppColors.primaryText(colorScheme))
            Text(body)
                .font(.subheadline)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(AppColors.secondaryText(colorScheme))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
        .accessibilityElement(children: .combine)
    }
}
