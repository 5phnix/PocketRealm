import SwiftUI

struct AboutView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showLicenses = false
    @State private var appeared = false
    @State private var copiedVersion = false

    private static let engines = ["RPG Maker MZ", "RPG Maker MV", "XP / VX / VXA (mkxp-z)", "EasyRPG 2K/2K3", "Ren'Py 8", "PlayStation 1", "NDS / GBA / SNES / NES", "Arcade / DOS / PCE", "HTML5", "Flash (.swf)"]
    private static let engineColumns = [GridItem(.adaptive(minimum: 118), spacing: 8)]

    private var appVersionLabel: String {
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "3.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "35"
        return "Version \(ver) (Build \(build))"
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    // Glowing app hero card
                    VStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .fill(store.themeConfig.accent.gradient)
                                .frame(width: 82, height: 82)
                                .shadow(color: store.themeConfig.accent.startColor.opacity(0.5), radius: 18, y: 6)
                            Image(systemName: "gamecontroller.fill")
                                .font(.system(size: 36, weight: .bold))
                                .foregroundStyle(.white)
                                .accessibilityHidden(true)
                        }
                        .scaleEffect(appeared ? 1.0 : 0.85)
                        .opacity(appeared ? 1.0 : 0.0)

                        Text("PocketRealm")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .accessibilityAddTraits(.isHeader)
                            .foregroundStyle(AppColors.primaryText(colorScheme))

                        Button {
                            UIPasteboard.general.string = "PocketRealm \(appVersionLabel) (\(UIDevice.current.systemName) \(UIDevice.current.systemVersion))"
                            withAnimation(reduceMotion ? nil : .default) { copiedVersion = true }
                        } label: {
                            Text(copiedVersion ? "Copied Version Info ✓" : appVersionLabel)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(AppColors.surface(colorScheme), in: Capsule())
                                .contentShape(Capsule())
                                .foregroundStyle(copiedVersion ? .green : AppColors.secondaryText(colorScheme))
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Copies app version info to clipboard")
                        .task(id: copiedVersion) {
                            guard copiedVersion else { return }
                            try? await Task.sleep(nanoseconds: 1_800_000_000)
                            copiedVersion = false
                        }
                    }
                    .padding(.vertical, 10)

                    // About Me / Creator Card
                    VStack(alignment: .leading, spacing: 10) {
                        Label("About the Creator", systemImage: "person.crop.circle.fill")
                            .font(.headline.weight(.bold))
                            .lineLimit(1)
                            .accessibilityAddTraits(.isHeader)
                            .foregroundStyle(AppColors.primaryText(colorScheme))

                        Text("Built by **5phnix** as a smooth, customizable multi-engine runner for iOS — bringing RPG Maker MV/MZ, XP/VX/VX Ace (`mkxp-z`), HTML5, Flash, and visual novels together in one clean Liquid Glass app.")
                            .font(.subheadline)
                            .lineLimit(5)
                            .foregroundStyle(AppColors.secondaryText(colorScheme))
                            .fixedSize(horizontal: false, vertical: true)

                        Link(destination: SupportLinks.githubRepoURL) {
                            HStack {
                                Image(systemName: "chevron.left.forwardslash.chevron.right")
                                    .accessibilityHidden(true)
                                Text("View on GitHub")
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .accessibilityHidden(true)
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(store.themeConfig.accent.gradient, in: RoundedRectangle(cornerRadius: 12))
                            .contentShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(GlowPressStyle(tint: store.themeConfig.accent.startColor))
                        .accessibilityHint("Opens the PocketRealm repository on GitHub")
                        .padding(.top, 4)

                        Link(destination: SupportLinks.discordURL) {
                            HStack {
                                Image(systemName: "bubble.left.and.bubble.right.fill")
                                    .accessibilityHidden(true)
                                Text("Join Discord Community")
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                Spacer()
                                Image(systemName: "arrow.up.right")
                                    .accessibilityHidden(true)
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Color(red: 0.345, green: 0.396, blue: 0.949), in: RoundedRectangle(cornerRadius: 12))
                            .contentShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(GlowPressStyle(tint: Color(red: 0.345, green: 0.396, blue: 0.949)))
                        .accessibilityHint("Opens the PocketRealm Discord invite link")

                        if let kofiURL = SupportLinks.kofiURL {
                            Link(destination: kofiURL) {
                                HStack {
                                    Image(systemName: "cup.and.saucer.fill")
                                        .accessibilityHidden(true)
                                    Text("Support on Ko-fi")
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                    Spacer()
                                    Image(systemName: "arrow.up.right")
                                        .accessibilityHidden(true)
                                }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(Color(red: 1.0, green: 0.37, blue: 0.36), in: RoundedRectangle(cornerRadius: 12))
                                .contentShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(GlowPressStyle(tint: Color(red: 1.0, green: 0.37, blue: 0.36)))
                            .accessibilityHint("Opens Ko-fi to support development")
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))

                    // Supported Engines
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Supported Engines", systemImage: "cpu.fill")
                            .font(.headline.weight(.bold))
                            .lineLimit(1)
                            .accessibilityAddTraits(.isHeader)
                            .foregroundStyle(AppColors.primaryText(colorScheme))

                        LazyVGrid(columns: Self.engineColumns, spacing: 8) {
                            ForEach(Self.engines, id: \.self) { eng in
                                Text(eng)
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .foregroundStyle(AppColors.primaryText(colorScheme))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(AppColors.surface(colorScheme), in: RoundedRectangle(cornerRadius: 10))
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))

                    // Open Source Licenses button
                    Button {
                        showLicenses = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "doc.text.fill")
                                .foregroundStyle(.cyan)
                                .frame(width: 30, height: 30)
                                .background(Color.cyan.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Open Source Licenses")
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                    .foregroundStyle(AppColors.primaryText(colorScheme))
                                Text("mkxp-z, SDL2, Ruby, Ruffle, OpenAL Soft & more")
                                    .font(.caption)
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                                .accessibilityHidden(true)
                        }
                        .padding(16)
                        .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
                        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.96))
                    .accessibilityHint("Shows licenses for bundled open-source libraries")
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .background(AppColors.canvas(colorScheme).ignoresSafeArea())
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .accessibilityHint("Closes About screen")
                }
            }
            .sheet(isPresented: $showLicenses) {
                OpenSourceLicensesView()
            }
            .onAppear {
                if reduceMotion {
                    appeared = true
                } else {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
                        appeared = true
                    }
                }
            }
        }
    }
}
