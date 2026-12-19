import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject private var store: AppStore
    var openSettings: () -> Void

    @State private var showFileImporter = false
    @State private var gamePendingDelete: GameEntry?
    @State private var selectedFilter: GameEngine? = nil
    @State private var searchText: String = ""

    private var filteredGames: [GameEntry] {
        store.recentlyPlayed.filter { game in
            let matchesFilter = selectedFilter == nil || game.engine == selectedFilter
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty || game.title.localizedCaseInsensitiveContains(query)
            return matchesFilter && matchesSearch
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                headerBar

                if let featured = store.featuredGame, searchText.isEmpty, selectedFilter == nil {
                    heroCard(for: featured)
                } else if store.games.isEmpty {
                    emptyHeroCard
                }

                if !store.games.isEmpty {
                    searchAndFilters
                }

                if !filteredGames.isEmpty {
                    recentlyPlayedSection
                    if filteredGames.count > 2 || selectedFilter != nil || !searchText.isEmpty {
                        allGamesGrid
                    }
                } else if !store.games.isEmpty {
                    Text("No games match your filter.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 32)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 110)
        }
        .refreshable {
            store.scanGamesFolder()
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.zip],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                store.importGameArchive(from: url)
            }
        }
        .overlay {
            if store.isImporting {
                ZStack {
                    Color.black.opacity(0.55).ignoresSafeArea()
                    VStack(spacing: 12) {
                        ProgressView().tint(.white)
                        Text("Extracting game archive...")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white)
                    }
                    .padding(24)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.2), lineWidth: 0.8))
                }
            }
        }
        .alert("Import Failed", isPresented: Binding(
            get: { store.importError != nil },
            set: { if !$0 { store.importError = nil } }
        )) {
            Button("OK", role: .cancel) { store.importError = nil }
        } message: {
            Text(store.importError ?? "")
        }
        .alert("Library Scan", isPresented: Binding(
            get: { store.scanMessage != nil },
            set: { if !$0 { store.scanMessage = nil } }
        )) {
            Button("OK", role: .cancel) { store.scanMessage = nil }
        } message: {
            Text(store.scanMessage ?? "")
        }
        .confirmationDialog(
            "Delete Game?",
            isPresented: Binding(
                get: { gamePendingDelete != nil },
                set: { if !$0 { gamePendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let game = gamePendingDelete {
                Button("Delete \(game.title) & Saves", role: .destructive) {
                    store.deleteGame(game)
                    gamePendingDelete = nil
                }
            }
            Button("Cancel", role: .cancel) { gamePendingDelete = nil }
        }
    }

    private var headerBar: some View {
        HStack {
            Text("Library")
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            Spacer()

            HStack(spacing: 10) {
                Button {
                    store.scanGamesFolder()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 0.8))
                }

                Button {
                    showFileImporter = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 0.8))
                }

                Button(action: openSettings) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 0.8))
                }
            }
        }
    }

    private var searchAndFilters: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.white.opacity(0.55))
                TextField("Search games...", text: $searchText)
                    .foregroundStyle(.white)
                    .autocorrectionDisabled()
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 0.7))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    filterChip(title: "All", isSelected: selectedFilter == nil) {
                        selectedFilter = nil
                    }
                    ForEach(GameEngine.allCases) { engine in
                        filterChip(title: engine.rawValue, isSelected: selectedFilter == engine) {
                            selectedFilter = engine
                        }
                    }
                }
            }
        }
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? Color.black : Color.white.opacity(0.88))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    isSelected ? AnyShapeStyle(Color.white) : AnyShapeStyle(.ultraThinMaterial),
                    in: Capsule()
                )
                .overlay(Capsule().stroke(Color.white.opacity(isSelected ? 0 : 0.18), lineWidth: 0.7))
        }
        .buttonStyle(.plain)
    }

    private func coverBackdrop(for game: GameEntry) -> some View {
        Group {
            if let image = store.coverImage(for: game) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(
                    colors: game.gradientColors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .overlay(
                    Circle()
                        .fill(Color.white.opacity(0.14))
                        .frame(width: 220, height: 220)
                        .blur(radius: 40)
                        .offset(x: 90, y: -70)
                )
            }
        }
    }

    private func heroCard(for game: GameEntry) -> some View {
        ZStack(alignment: .bottomLeading) {
            coverBackdrop(for: game)
                .frame(maxWidth: .infinity)
                .frame(height: 256)
                .clipped()
                .overlay(
                    LinearGradient(
                        colors: [Color.clear, Color.black.opacity(0.75)],
                        startPoint: .center,
                        endPoint: .bottom
                    )
                )

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(game.title)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(2)

                    HStack(spacing: 6) {
                        Text(game.engine.displayName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.95))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 0.7))

                        Text(game.formattedPlaytime)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Color.black.opacity(0.4), in: Capsule())
                    }
                }

                Spacer()

                Button {
                    store.launch(game)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text("Play")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.35), lineWidth: 0.8))
                }
            }
            .padding(20)
        }
        .frame(height: 256)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.2), lineWidth: 0.9)
        )
        .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
        .contextMenu {
            Button { store.launch(game) } label: {
                Label("Play", systemImage: "play.fill")
            }
            Button(role: .destructive) { gamePendingDelete = game } label: {
                Label("Delete Game", systemImage: "trash")
            }
        }
    }

    private var emptyHeroCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "gamecontroller.fill")
                .font(.system(size: 40))
                .foregroundStyle(.white.opacity(0.85))
                .padding(.bottom, 4)

            Text("Import Your First Game")
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)

            Text("Pick a .zip archive, or drop unzipped game folders into Files → ZRpg Play → Games and pull to refresh.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.68))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)

            Button {
                showFileImporter = true
            } label: {
                Label("Import .zip Game", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 11)
                    .background(Color.white, in: Capsule())
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 260)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 0.9)
        )
    }

    private var recentlyPlayedSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recently Played")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.92))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(filteredGames) { game in
                        posterCard(for: game)
                    }
                }
            }
        }
    }

    private func posterCard(for game: GameEntry) -> some View {
        Button {
            store.launch(game)
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                ZStack(alignment: .topLeading) {
                    coverBackdrop(for: game)
                        .frame(width: 118, height: 152)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color.white.opacity(0.2), lineWidth: 0.8)
                        )

                    Text(game.engine.rawValue)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.5), in: Capsule())
                        .padding(8)
                }

                Text(game.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(1)
                    .frame(width: 118, alignment: .leading)

                Text("\(game.formattedPlaytime) • \(game.lastPlayedLabel)")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
                    .frame(width: 118, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) { gamePendingDelete = game } label: {
                Label("Delete Game", systemImage: "trash")
            }
        }
    }

    private var allGamesGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("All Games")
                .font(.headline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.92))

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                ForEach(filteredGames) { game in
                    Button {
                        store.launch(game)
                    } label: {
                        HStack(spacing: 10) {
                            coverBackdrop(for: game)
                                .frame(width: 48, height: 48)
                                .clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(game.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text("\(game.engine.rawValue) • \(game.formattedPlaytime)")
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(10)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 0.7))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
