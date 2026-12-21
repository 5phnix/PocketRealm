import SwiftUI
import StoreKit

struct TipJarView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var statusText: String?

    private let tipTiers: [(id: String, title: String, subtitle: String, price: String, icon: String)] = [
        ("com.pocketrealm.tip.small", "Buy a Coffee", "Support ongoing updates & bug fixes", "$0.99", "cup.and.saucer.fill"),
        ("com.pocketrealm.tip.medium", "Supporter Pack", "Help fund Ren'Py & mkxp-z work", "$2.99", "heart.fill"),
        ("com.pocketrealm.tip.large", "Super Supporter", "Fuel new engines & layouts", "$4.99", "sparkles")
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Text("PocketRealm is free and open-source. Optional tips help keep development active (in-app purchases activate automatically on App Store builds).")
                        .font(.subheadline)
                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)

                    ForEach(tipTiers, id: \.id) { tier in
                        Button {
                            statusText = "Thanks for supporting PocketRealm! StoreKit products activate on App Store release."
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: tier.icon)
                                    .font(.title3)
                                    .foregroundStyle(.white)
                                    .frame(width: 42, height: 42)
                                    .background(store.themeConfig.accent.gradient, in: RoundedRectangle(cornerRadius: 12))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tier.title)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(AppColors.primaryText(colorScheme))
                                    Text(tier.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                                }
                                Spacer()
                                Text(tier.price)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(store.themeConfig.accent.startColor)
                            }
                            .padding(14)
                            .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 18))
                            .overlay(RoundedRectangle(cornerRadius: 18).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.96))
                    }

                    if let statusText {
                        Text(statusText)
                            .font(.caption)
                            .foregroundStyle(.cyan)
                            .multilineTextAlignment(.center)
                            .padding(.top, 6)
                    }
                }
                .padding(16)
            }
            .background(AppColors.canvas(colorScheme).ignoresSafeArea())
            .navigationTitle("Support PocketRealm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
