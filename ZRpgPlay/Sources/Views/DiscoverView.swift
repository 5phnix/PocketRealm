import SwiftUI

struct CatalogGame: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let engine: String
    let author: String
    let genre: String
    let description: String
    let officialURL: String
    let directZipURL: String?
    let accentHex: String
}

private struct CatalogEnvelope: Codable {
    let updatedAt: String
    let games: [CatalogGame]
}

struct DiscoverView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var openImport: () -> Void

    @State private var items: [CatalogGame] = Self.bundledFallback
    @State private var selectedGenre: String = "All"
    @State private var searchText: String = ""
    @State private var isLoading = false

    private let catalogURL = URL(string: "https://raw.githubusercontent.com/5phnix/PocketRealm/main/games-catalog.json")!

    private var genres: [String] {
        ["All"] + Array(Set(items.map(\.genre))).sorted()
    }

    private var filtered: [CatalogGame] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return items.filter { item in
            let matchGenre = selectedGenre == "All" || item.genre == selectedGenre
            let matchQuery = q.isEmpty ||
                item.title.localizedCaseInsensitiveContains(q) ||
                item.author.localizedCaseInsensitiveContains(q) ||
                item.engine.localizedCaseInsensitiveContains(q)
            return matchGenre && matchQuery
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Pinned header safely below Dynamic Island
            HStack {
                Text("Discover")
                    .font(.system(size: 30, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .accessibilityAddTraits(.isHeader)
                    .foregroundStyle(AppColors.primaryText(colorScheme))
                Spacer()
                if isLoading {
                    ProgressView()
                        .tint(store.themeConfig.accent.startColor)
                        .accessibilityLabel("Loading catalog")
                } else {
                    Button {
                        fetchCatalog()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(store.themeConfig.accent.startColor)
                            .frame(width: 32, height: 32)
                            .background(Color(.secondarySystemFill), in: Circle())
                            .contentShape(Circle())
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.92))
                    .accessibilityLabel("Refresh Indie Catalog")
                    .accessibilityHint("Fetches the latest free indie games catalog from GitHub")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 8)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("100% legal free indie games & demos from official creator pages. Download the game archive, then add it in Import.")
                        .font(.caption)
                        .lineLimit(3)
                        .foregroundStyle(AppColors.secondaryText(colorScheme))

                    // Search bar
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 14, weight: .medium))
                            .accessibilityHidden(true)
                            .foregroundStyle(AppColors.secondaryText(colorScheme))
                        TextField("Search free indie games…", text: $searchText)
                            .accessibilityLabel("Search free indie games")
                            .accessibilityHint("Filters catalog by title, author, or engine")
                            .font(.system(size: 14))
                            .foregroundStyle(AppColors.primaryText(colorScheme))
                            .autocorrectionDisabled()
                            .submitLabel(.search)
                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                                    .contentShape(Circle())
                            }
                            .buttonStyle(TactilePressStyle(scale: 0.92))
                            .accessibilityLabel("Clear search")
                            .accessibilityHint("Clears the catalog search query")
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Color(.secondarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    // Genre pills
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(genres, id: \.self) { g in
                                let active = selectedGenre == g
                                Button {
                                    withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.8)) {
                                        selectedGenre = g
                                    }
                                } label: {
                                    Text(g)
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .foregroundStyle(active ? .white : AppColors.secondaryText(colorScheme))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(active ? AnyShapeStyle(store.themeConfig.accent.gradient) : AnyShapeStyle(AppColors.card(colorScheme)), in: Capsule())
                                        .overlay(Capsule().stroke(AppColors.border(colorScheme), lineWidth: 0.7))
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.94))
                                .accessibilityLabel("\(g) genre filter")
                                .accessibilityAddTraits(active ? .isSelected : [])
                                .accessibilityHint("Filters catalog to \(g) games")
                            }
                        }
                    }

                    // Cards
                    if filtered.isEmpty {
                        VStack(spacing: 10) {
                            Text("No matching indie games")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .accessibilityAddTraits(.isHeader)
                                .foregroundStyle(AppColors.primaryText(colorScheme))
                            Text("Try clearing your search or switching the genre filter.")
                                .font(.caption)
                                .lineLimit(2)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                                .multilineTextAlignment(.center)
                            Button("Reset Filters") {
                                withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.8)) {
                                    searchText = ""
                                    selectedGenre = "All"
                                }
                            }
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(store.themeConfig.accent.gradient, in: Capsule())
                            .contentShape(Capsule())
                            .buttonStyle(TactilePressStyle(scale: 0.95))
                            .accessibilityHint("Clears search text and resets genre to All")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(24)
                        .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.7))
                    } else {
                        ForEach(filtered) { item in
                            catalogCard(item)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 110)
            }
            .refreshable {
                fetchCatalog()
            }
        }
        .onAppear { fetchCatalog() }
    }

    private func catalogCard(_ item: CatalogGame) -> some View {
        let tint = Color(hex: item.accentHex) ?? .purple
        let alreadyInstalled = store.games.contains {
            $0.title.localizedCaseInsensitiveCompare(item.title) == .orderedSame
        }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(tint.opacity(0.28))
                    .frame(width: 52, height: 52)
                    .overlay(
                        Text(item.engine)
                            .font(.system(size: 11, weight: .black))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(tint)
                            .accessibilityHidden(true)
                    )
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(tint.opacity(0.45), lineWidth: 0.8))

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(item.title)
                            .font(.subheadline.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(AppColors.primaryText(colorScheme))
                        if alreadyInstalled {
                            Text("Installed ✓")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .lineLimit(1)
                                .foregroundStyle(.green)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.16), in: Capsule())
                                .accessibilityLabel("Already installed")
                                .accessibilityHint("This game is already in your library")
                        }
                    }
                    Text("\(item.author) • \(item.genre)")
                        .font(.caption2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                }
                .accessibilityElement(children: .combine)
                Spacer()
            }

            Text(item.description)
                .font(.caption)
                .lineLimit(3)
                .foregroundStyle(AppColors.primaryText(colorScheme).opacity(0.8))

            HStack(spacing: 10) {
                if let zipStr = item.directZipURL, !zipStr.isEmpty {
                    Button {
                        store.downloadAndImportZip(from: zipStr)
                        openImport()
                    } label: {
                        Label("Install", systemImage: "arrow.down.circle.fill")
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(store.themeConfig.accent.gradient, in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.95))
                    .accessibilityHint("Downloads and imports \(item.title)")
                } else if let url = URL(string: item.officialURL) {
                    Link(destination: url) {
                        Label("Get on Official Page", systemImage: "arrow.up.right.circle.fill")
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .background(tint.opacity(0.85), in: RoundedRectangle(cornerRadius: 10))
                            .contentShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.95))
                    .accessibilityHint("Opens the official creator page for \(item.title)")
                }

                Button("Import") {
                    openImport()
                }
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(AppColors.primaryText(colorScheme))
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(AppColors.surface(colorScheme), in: RoundedRectangle(cornerRadius: 10))
                .contentShape(RoundedRectangle(cornerRadius: 10))
                .buttonStyle(TactilePressStyle(scale: 0.95))
                .accessibilityHint("Opens the Import tab")
            }
        }
        .padding(14)
        .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
        .shadow(color: .black.opacity(colorScheme == .dark ? 0.22 : 0.05), radius: 6, y: 2)
        .contextMenu {
            Button {
                UIPasteboard.general.string = item.officialURL
            } label: {
                Label("Copy Official Link", systemImage: "doc.on.doc")
            }
            if let zipStr = item.directZipURL, !zipStr.isEmpty {
                Button {
                    UIPasteboard.general.string = zipStr
                } label: {
                    Label("Copy Direct Download URL", systemImage: "link")
                }
            }
        }
    }

    private func fetchCatalog() {
        guard !isLoading else { return }
        isLoading = true
        Task.detached(priority: .utility) {
            defer { Task { @MainActor in self.isLoading = false } }
            var req = URLRequest(url: catalogURL, timeoutInterval: 10)
            req.setValue("PocketRealm-iOS", forHTTPHeaderField: "User-Agent")
            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else { return }
                let decoded = try JSONDecoder().decode(CatalogEnvelope.self, from: data)
                guard !decoded.games.isEmpty else { return }
                await MainActor.run {
                    self.items = decoded.games
                }
            } catch {
                EngineLogger.shared.log("[Discover] Catalog fetch failed: \(error.localizedDescription)")
            }
        }
    }

    static let bundledFallback: [CatalogGame] = [
        .init(id: "married-in-red", title: "Married in Red", engine: "MV", author: "Studio Investigrave", genre: "Horror RPG", description: "Gothic horror RPG Maker MV classic with striking crimson art.", officialURL: "https://racheldrawsthis.itch.io/married-in-red", directZipURL: nil, accentHex: "#BE123C"),
        .init(id: "dead-plate", title: "Dead Plate", engine: "MV", author: "Studio Investigrave", genre: "Horror RPG", description: "Viral indie restaurant horror RPG set in 1960s France.", officialURL: "https://racheldrawsthis.itch.io/dead-plate", directZipURL: nil, accentHex: "#E11D48"),
        .init(id: "ddlc", title: "Doki Doki Literature Club!", engine: "RENPY", author: "Team Salvato", genre: "Horror VN", description: "Legendary psychological horror visual novel — pairs best with Zen Glass.", officialURL: "https://teamsalvato.itch.io/ddlc", directZipURL: nil, accentHex: "#EC4899"),
        .init(id: "ao-oni", title: "Ao Oni (Classic)", engine: "XP", author: "noprops", genre: "Classic Horror", description: "Iconic RPG Maker XP haunted-mansion chase horror (via mkxp-z).", officialURL: "https://vgperson.com/games/aooni.htm", directZipURL: nil, accentHex: "#6366F1")
    ]
}
