import SwiftUI
import PhotosUI

struct LibraryView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var openTheme: () -> Void
    var openControllers: () -> Void
    var openImport: () -> Void

    @State private var searchText: String = ""
    @State private var selectedEngineFilter: GameEngine? = nil
    @State private var collapsedEngines: Set<GameEngine> = []
    @State private var gamePendingDelete: GameEntry?
    @State private var gamePendingRename: GameEntry?
    @State private var renameDraft: String = ""
    @State private var gamePendingCover: GameEntry?
    @State private var pickedPhotoItem: PhotosPickerItem?
    @State private var selectedGameDetails: GameEntry?
    @State private var favoritesOnly: Bool = false
    @State private var selectedCollection: String? = nil
    @State private var showNewCollectionAlert: Bool = false
    @State private var newCollectionName: String = ""
    @State private var gamePendingRTPCheck: GameEntry?
    @State private var showRTPManagerSheet: Bool = false
    @AppStorage("zrpg.library.isListView.v1") private var isListView: Bool = false
    @AppStorage("zrpg.library.pinFavorites.v1") private var pinFavoritesSection: Bool = true
    @ObservedObject private var updateChecker = UpdateChecker.shared

    private var pinnedFavoriteGames: [GameEntry] {
        guard pinFavoritesSection && !favoritesOnly else { return [] }
        return groupedGames.flatMap(\.games).filter(\.isFavorite)
    }

    private var groupedGames: [(engine: GameEngine, games: [GameEntry])] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = store.sortedGames.filter { game in
            let matchesEngine = selectedEngineFilter == nil || game.engine == selectedEngineFilter
            let matchesFav = !favoritesOnly || game.isFavorite
            let matchesCol = selectedCollection.map { game.collections.contains($0) } ?? true
            let matchesQuery = query.isEmpty || game.title.localizedCaseInsensitiveContains(query)
            return matchesEngine && matchesFav && matchesCol && matchesQuery
        }
        return GameEngine.allCases.compactMap { engine in
            let list = filtered.filter { $0.engine == engine }
                .sorted { lhs, rhs in
                    if lhs.isFavorite != rhs.isFavorite {
                        return lhs.isFavorite
                    }
                    switch store.themeConfig.sortBy {
                    case .recent:
                        return (lhs.lastPlayedAt ?? lhs.addedAt) > (rhs.lastPlayedAt ?? rhs.addedAt)
                    case .title:
                        return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
                    case .playtime:
                        return lhs.totalPlaytimeSeconds > rhs.totalPlaytimeSeconds
                    }
                }
            return list.isEmpty ? nil : (engine, list)
        }
    }

    private var gridColumns: [GridItem] {
        let count = max(2, min(5, store.themeConfig.gamesPerRow))
        return Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: count)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                topBar

                if let update = updateChecker.availableUpdate, !updateChecker.dismissed {
                    HStack(spacing: 10) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.cyan)
                            .accessibilityHidden(true)
                        Text("PocketRealm v\(update.version) is available!")
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(AppColors.primaryText(colorScheme))
                        Spacer()
                        Link("Update", destination: update.releaseURL)
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.black)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.cyan, in: Capsule())
                            .contentShape(Capsule())
                            .accessibilityLabel("Update PocketRealm")
                            .accessibilityHint("Opens the latest release page on GitHub")
                        Button {
                            withAnimation(reduceMotion ? nil : .default) { updateChecker.dismissed = true }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                                .padding(4)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.92))
                        .accessibilityLabel("Dismiss update notice")
                        .accessibilityHint("Hides the update banner for this session")
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(Color.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.cyan.opacity(0.35), lineWidth: 0.8))
                }

                if store.games.isEmpty {
                    searchBar
                    emptyState
                } else {
                    if let recent = store.featuredGame, searchText.isEmpty {
                        continuePlayingBanner(recent)
                    }
                    searchBar
                    HStack(spacing: 10) {
                        Label("\(store.games.count) Games", systemImage: "square.grid.2x2.fill")
                            .accessibilityLabel("\(store.games.count) games in library")
                        Text("•")
                            .accessibilityHidden(true)
                        Label(store.totalPlaytimeFormatted, systemImage: "clock.fill")
                            .accessibilityLabel("Total playtime \(store.totalPlaytimeFormatted)")
                        Spacer()
                        let favs = store.games.filter(\.isFavorite).count
                        if favs > 0 {
                            Button {
                                withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.8)) {
                                    favoritesOnly.toggle()
                                }
                            } label: {
                                Label("\(favs) Fav", systemImage: favoritesOnly ? "star.circle.fill" : "star.fill")
                                    .lineLimit(1)
                                    .foregroundStyle(favoritesOnly ? .orange : .yellow)
                                    .padding(.vertical, 4)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityAddTraits(favoritesOnly ? .isSelected : [])
                            .accessibilityHint("Filters library to favorite games only")
                        }
                        Button {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { isListView.toggle() }
                        } label: {
                            Image(systemName: isListView ? "square.grid.2x2" : "list.bullet")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(store.themeConfig.accent.startColor)
                                .padding(4)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactilePressStyle(scale: 0.92))
                        .accessibilityLabel(isListView ? "Switch to grid view" : "Switch to list view")
                        .accessibilityHint("Toggles between card grid and compact list layout")
                    }
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                    .padding(.horizontal, 4)
                    engineFilterPills
                    if groupedGames.isEmpty {
                        VStack(spacing: 10) {
                            Text(searchText.isEmpty ? "No games match the selected filter." : "No games match \"\(searchText)\".")
                                .font(.subheadline)
                                .lineLimit(2)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                            Button("Reset Filters") {
                                withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.8)) {
                                    searchText = ""
                                    selectedEngineFilter = nil
                                    favoritesOnly = false
                                    selectedCollection = nil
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
                            .accessibilityHint("Clears search text and resets all filters")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                    } else if isListView {
                        LazyVStack(spacing: 10) {
                            ForEach(groupedGames.flatMap(\.games)) { game in
                                Button {
                                    attemptLaunch(game)
                                } label: {
                                    HStack(spacing: 12) {
                                        Group {
                                            if let cover = store.coverImage(for: game) {
                                                Image(uiImage: cover)
                                                    .resizable()
                                                    .scaledToFill()
                                                    .frame(width: 48, height: 48)
                                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                            } else {
                                                RoundedRectangle(cornerRadius: 10)
                                                    .fill(game.engine.badgeColor.opacity(0.28))
                                                    .frame(width: 48, height: 48)
                                                    .overlay(
                                                        Image(systemName: game.engine.isNativeEngine ? "cpu.fill" : "gamecontroller.fill")
                                                            .foregroundStyle(game.engine.badgeColor)
                                                    )
                                            }
                                        }
                                        .accessibilityHidden(true)
                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack(spacing: 4) {
                                                if game.isFavorite {
                                                    Image(systemName: "star.fill")
                                                        .font(.caption2)
                                                        .foregroundStyle(.orange)
                                                        .accessibilityHidden(true)
                                                }
                                                Text(game.title)
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundStyle(AppColors.primaryText(colorScheme))
                                                    .lineLimit(1)
                                                    .minimumScaleFactor(0.85)
                                            }
                                            Text("\(game.engine.displayName) • \(game.formattedPlaytime) • \(game.lastPlayedLabel)")
                                                .font(.caption2)
                                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.85)
                                        }
                                        .accessibilityElement(children: .combine)
                                        Spacer()
                                        Image(systemName: "play.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(store.themeConfig.accent.startColor)
                                            .accessibilityHidden(true)
                                    }
                                    .padding(10)
                                    .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 14))
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppColors.border(colorScheme), lineWidth: 0.7))
                                    .contentShape(RoundedRectangle(cornerRadius: 14))
                                }
                                .buttonStyle(TactilePressStyle(scale: 0.96))
                                .accessibilityHint("Launches \(game.title)")
                                .contextMenu {
                                    gameContextMenu(for: game)
                                }
                            }
                        }
                    } else {
                        if !pinnedFavoriteGames.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack(spacing: 8) {
                                    Image(systemName: "star.fill")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.orange)
                                        .accessibilityHidden(true)
                                    Text("Favorites")
                                        .font(.headline.weight(.bold))
                                        .lineLimit(1)
                                        .accessibilityAddTraits(.isHeader)
                                        .foregroundStyle(AppColors.primaryText(colorScheme))
                                    Text("\(pinnedFavoriteGames.count)")
                                        .font(.caption2.weight(.bold))
                                        .lineLimit(1)
                                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(AppColors.surface(colorScheme), in: Capsule())
                                        .accessibilityLabel("\(pinnedFavoriteGames.count) favorite games")
                                    Spacer()
                                }
                                LazyVGrid(columns: gridColumns, spacing: 14) {
                                    ForEach(pinnedFavoriteGames) { game in
                                        gameCard(game)
                                    }
                                }
                            }
                        }
                        ForEach(groupedGames, id: \.engine) { group in
                            engineSection(engine: group.engine, games: group.games)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 110)
        }
        .refreshable {
            store.scanGamesFolder()
            updateChecker.checkIfNeeded(force: true)
        }
        .onAppear {
            updateChecker.checkIfNeeded()
        }
        .alert("Library Scan", isPresented: Binding(
            get: { store.scanMessage != nil },
            set: { if !$0 { store.scanMessage = nil } }
        )) {
            Button("OK", role: .cancel) { store.scanMessage = nil }
        } message: {
            Text(store.scanMessage ?? "")
        }
        .alert("New Collection", isPresented: $showNewCollectionAlert) {
            TextField("Collection name (e.g. Cozy RPGs)", text: $newCollectionName)
                .accessibilityLabel("Collection name")
                .accessibilityHint("Enter a name for the new library folder")
                .submitLabel(.done)
            Button("Create") {
                store.addCollection(newCollectionName)
                newCollectionName = ""
            }
            Button("Cancel", role: .cancel) { newCollectionName = "" }
        }
        .alert("Rename Game", isPresented: Binding(
            get: { gamePendingRename != nil },
            set: { if !$0 { gamePendingRename = nil } }
        )) {
            TextField("Game title", text: $renameDraft)
                .accessibilityLabel("Game title")
                .accessibilityHint("Enter a new display title for this game")
                .autocorrectionDisabled()
                .submitLabel(.done)
            Button("Save") {
                if let g = gamePendingRename {
                    store.renameGame(g, to: renameDraft)
                }
                gamePendingRename = nil
            }
            Button("Cancel", role: .cancel) { gamePendingRename = nil }
        }
        .sheet(item: $selectedGameDetails) { game in
            GameDetailsSheet(game: game)
                .environmentObject(store)
        }
        .sheet(isPresented: $showRTPManagerSheet) {
            BIOSManagerView()
                .environmentObject(store)
        }
        .alert("VX Ace RTP Missing", isPresented: Binding(
            get: { gamePendingRTPCheck != nil },
            set: { if !$0 { gamePendingRTPCheck = nil } }
        )) {
            Button("Launch Anyway") {
                if let g = gamePendingRTPCheck {
                    store.launch(g)
                }
                gamePendingRTPCheck = nil
            }
            Button("Open RTP Manager") {
                gamePendingRTPCheck = nil
                showRTPManagerSheet = true
            }
            Button("Cancel", role: .cancel) { gamePendingRTPCheck = nil }
        } message: {
            Text("This RPG Maker XP/VX/VX Ace game may need the shared RPGVXAce RTP pack (Graphics & Audio) if it wasn't bundled inside the game folder.")
        }
        .photosPicker(
            isPresented: Binding(
                get: { gamePendingCover != nil },
                set: { if !$0 { gamePendingCover = nil } }
            ),
            selection: $pickedPhotoItem,
            matching: .images
        )
        .onChange(of: pickedPhotoItem) { newItem in
            guard let newItem, let targetGame = gamePendingCover else { return }
            Task {
                do {
                    if let data = try await newItem.loadTransferable(type: Data.self) {
                        store.setCustomCover(data, for: targetGame)
                    }
                } catch {
                    EngineLogger.shared.log("[Library] Failed loading picked cover: \(error.localizedDescription)")
                }
                pickedPhotoItem = nil
                gamePendingCover = nil
            }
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
        } message: {
            Text("This will permanently delete \(gamePendingDelete?.title ?? "this game") along with its saves, backups, and screenshots.")
        }
    }

    private var topBar: some View {
        HStack(alignment: .center, spacing: 10) {
            Text("Library")
                .font(.system(size: 30, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .accessibilityAddTraits(.isHeader)
                .foregroundStyle(AppColors.primaryText(colorScheme))

            Spacer()

            Button(action: openImport) {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(store.themeConfig.accent.startColor)
                    .frame(width: 32, height: 32)
                    .background(Color(.secondarySystemFill), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(TactilePressStyle(scale: 0.92))
            .accessibilityLabel("Import Game")
            .accessibilityHint("Opens the Import tab to add games or ROMs")

            Menu {
                ForEach(GameSortMode.allCases) { mode in
                    Button {
                        store.themeConfig.sortBy = mode
                    } label: {
                        Label(mode.rawValue, systemImage: store.themeConfig.sortBy == mode ? "checkmark" : "arrow.up.arrow.down")
                    }
                }
                Divider()
                Button {
                    pinFavoritesSection.toggle()
                } label: {
                    Label("Pin Favorites Section", systemImage: pinFavoritesSection ? "checkmark" : "star")
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(store.themeConfig.accent.startColor)
                    .frame(width: 32, height: 32)
                    .background(Color(.secondarySystemFill), in: Circle())
                    .contentShape(Circle())
            }
            .accessibilityLabel("Sort Games")
            .accessibilityHint("Changes game sort order or pins Favorites")

            Button(action: openControllers) {
                Image(systemName: "gamecontroller")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(store.themeConfig.accent.startColor)
                    .frame(width: 32, height: 32)
                    .background(Color(.secondarySystemFill), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(TactilePressStyle(scale: 0.92))
            .accessibilityLabel("Controllers")
            .accessibilityHint("Configures virtual gamepad and Bluetooth controllers")

            Button(action: openTheme) {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(store.themeConfig.accent.startColor)
                    .frame(width: 32, height: 32)
                    .background(Color(.secondarySystemFill), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(TactilePressStyle(scale: 0.92))
            .accessibilityLabel("Theme & Layout")
            .accessibilityHint("Customizes accent colors, card style, and grid size")
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .accessibilityHidden(true)
                .foregroundStyle(AppColors.secondaryText(colorScheme))

            TextField("Search games", text: $searchText)
                .accessibilityLabel("Search games")
                .accessibilityHint("Filters your game library by title")
                .font(.system(size: 14))
                .foregroundStyle(AppColors.primaryText(colorScheme))
                .autocorrectionDisabled()
                .submitLabel(.search)

            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                        .contentShape(Circle())
                }
                .buttonStyle(TactilePressStyle(scale: 0.92))
                .accessibilityLabel("Clear search")
                .accessibilityHint("Clears the library search text")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color(.secondarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func engineSection(engine: GameEngine, games: [GameEntry]) -> some View {
        let isCollapsed = collapsedEngines.contains(engine)

        return VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                    if isCollapsed { collapsedEngines.remove(engine) }
                    else { collapsedEngines.insert(engine) }
                }
            } label: {
                HStack(alignment: .center, spacing: 8) {
                    Text(engine.rawValue)
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .lineLimit(1)
                        .foregroundStyle(AppColors.primaryText(colorScheme))

                    Text(engine.displayName)
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(AppColors.surface(colorScheme), in: Capsule())

                    Spacer()

                    HStack(spacing: 4) {
                        Text("\(games.count) \(games.count == 1 ? "Game" : "Games")")
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                        Image(systemName: isCollapsed ? "chevron.right" : "chevron.up")
                            .font(.system(size: 11, weight: .semibold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(TactilePressStyle(scale: 0.98))
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(isCollapsed ? "Collapsed" : "Expanded")
            .accessibilityHint(isCollapsed ? "Double tap to expand section" : "Double tap to collapse section")

            if !isCollapsed {
                LazyVGrid(columns: gridColumns, spacing: 14) {
                    ForEach(games) { game in
                        gameCard(game)
                    }
                }
            }
        }
    }

    private func gameCard(_ game: GameEntry) -> some View {
        let radius = max(12, CGFloat(store.themeConfig.cardCornerRadius))

        return Button {
            attemptLaunch(game)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .topLeading) {
                    Color.black.opacity(0.18)
                        .frame(height: 106)
                        .frame(maxWidth: .infinity)
                        .overlay {
                            if let cover = store.coverImage(for: game) {
                                Image(uiImage: cover)
                                    .resizable()
                                    .scaledToFill()
                            } else {
                                LinearGradient(
                                    colors: game.gradientColors,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                .overlay(
                                    Image(systemName: "gamecontroller.fill")
                                        .font(.system(size: 22))
                                        .foregroundStyle(.white.opacity(0.45))
                                        .accessibilityHidden(true)
                                )
                            }
                        }
                        .clipped()

                    if !store.themeConfig.hideEngineBadge {
                        Text(game.engine.rawValue)
                            .font(.system(size: 9, weight: .semibold))
                            .lineLimit(1)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.52), in: Capsule())
                            .padding(7)
                            .accessibilityHidden(true)
                    }
                }

                if !store.themeConfig.hideGameTitle || store.themeConfig.showPlaytimeOnCards {
                    VStack(alignment: .leading, spacing: 2) {
                        if !store.themeConfig.hideGameTitle {
                            HStack(spacing: 4) {
                                if game.isFavorite {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.orange)
                                        .accessibilityHidden(true)
                                }
                                Text(game.title)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AppColors.primaryText(colorScheme))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                        }

                        if store.themeConfig.showPlaytimeOnCards {
                            Text("\(game.engine.displayName) • \(game.formattedPlaytime)")
                                .font(.system(size: 11))
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 9)
                }
            }
            .background(AppColors.card(colorScheme))
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(AppColors.border(colorScheme), lineWidth: 0.7)
            )
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.25 : 0.06), radius: 8, y: 3)
            .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
        .buttonStyle(TactilePressStyle(scale: 0.95))
        .accessibilityLabel("\(game.title), \(game.engine.displayName), \(game.formattedPlaytime)")
        .accessibilityHint("Double tap to launch game, or long press for options")
        .contextMenu {
            gameContextMenu(for: game)
        }
    }

    private func attemptLaunch(_ game: GameEntry) {
        if game.engine == .rpgMakerXP {
            let status = store.rpgMakerAssetStatus(for: game)
            if !status.hasBundled && !status.hasSharedRTP {
                gamePendingRTPCheck = game
                return
            }
        }
        store.launch(game)
    }

    @ViewBuilder
    private func gameContextMenu(for game: GameEntry) -> some View {
        Button { attemptLaunch(game) } label: {
            Label("Play", systemImage: "play.fill")
        }
        Button { selectedGameDetails = game } label: {
            Label("Game Details & Gallery", systemImage: "info.circle")
        }
        Button { store.toggleFavorite(for: game) } label: {
            Label(game.isFavorite ? "Unfavorite" : "Favorite", systemImage: game.isFavorite ? "star.slash" : "star.fill")
        }
        Menu {
            ForEach(store.collections, id: \.self) { col in
                let inCol = game.collections.contains(col)
                Button {
                    store.toggleGame(game, inCollection: col)
                } label: {
                    Label(col, systemImage: inCol ? "checkmark.circle.fill" : "folder")
                }
            }
            Divider()
            Button {
                newCollectionName = ""
                showNewCollectionAlert = true
            } label: {
                Label("New Collection…", systemImage: "folder.badge.plus")
            }
        } label: {
            Label("Collections", systemImage: "folder")
        }
        Button {
            renameDraft = game.title
            gamePendingRename = game
        } label: {
            Label("Rename", systemImage: "pencil")
        }
        Button {
            gamePendingCover = game
        } label: {
            Label("Change Cover", systemImage: "photo")
        }
        Button(role: .destructive) { gamePendingDelete = game } label: {
            Label("Delete Game", systemImage: "trash")
        }
    }

    private func continuePlayingBanner(_ game: GameEntry) -> some View {
        Button {
            attemptLaunch(game)
        } label: {
            VStack(spacing: 0) {
                ZStack(alignment: .bottomLeading) {
                    Group {
                        if let cover = store.coverImage(for: game) {
                            Image(uiImage: cover)
                                .resizable()
                                .scaledToFill()
                        } else {
                            LinearGradient(colors: game.gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                        }
                    }
                    .frame(height: 124)
                    .frame(maxWidth: .infinity)
                    .clipped()

                    LinearGradient(
                        colors: [.clear, .black.opacity(0.72)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 76)
                    .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("CONTINUE PLAYING")
                            .font(.system(size: 10, weight: .bold))
                            .lineLimit(1)
                            .tracking(0.6)
                            .foregroundStyle(.white.opacity(0.85))
                        Text(game.title)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .padding(14)
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(game.engine.displayName)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .foregroundStyle(AppColors.primaryText(colorScheme))
                        Text("\(game.formattedPlaytime) • \(game.lastPlayedLabel)")
                            .font(.caption2)
                            .lineLimit(1)
                            .foregroundStyle(AppColors.secondaryText(colorScheme))
                    }

                    Spacer()

                    Text("Resume")
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(store.themeConfig.accent.startColor, in: Capsule())
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(AppColors.card(colorScheme))
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.28 : 0.08), radius: 12, y: 4)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(TactilePressStyle(scale: 0.96))
        .accessibilityLabel("Continue playing \(game.title), \(game.engine.displayName)")
        .accessibilityHint("Resumes \(game.title)")
        .contextMenu {
            gameContextMenu(for: game)
        }
    }

    private var engineFilterPills: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    filterPill(title: "All", isSelected: selectedEngineFilter == nil && !favoritesOnly && selectedCollection == nil) {
                        selectedEngineFilter = nil
                        favoritesOnly = false
                        selectedCollection = nil
                    }
                    filterPill(title: "★ Favorites", isSelected: favoritesOnly) {
                        favoritesOnly.toggle()
                    }
                    let installedEngines = GameEngine.allCases.filter { eng in
                        store.games.contains { $0.engine == eng }
                    }
                    ForEach(installedEngines) { engine in
                        filterPill(title: engine.rawValue, isSelected: selectedEngineFilter == engine) {
                            selectedEngineFilter = (selectedEngineFilter == engine) ? nil : engine
                        }
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(store.collections, id: \.self) { col in
                        filterPill(title: "📁 \(col)", isSelected: selectedCollection == col) {
                            selectedCollection = (selectedCollection == col) ? nil : col
                        }
                        .contextMenu {
                            Button("Delete Collection", role: .destructive) {
                                if selectedCollection == col { selectedCollection = nil }
                                store.removeCollection(col)
                            }
                        }
                    }
                    Button {
                        newCollectionName = ""
                        showNewCollectionAlert = true
                    } label: {
                        Label("New Folder", systemImage: "plus")
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .foregroundStyle(.cyan)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.cyan.opacity(0.12), in: Capsule())
                            .overlay(Capsule().stroke(Color.cyan.opacity(0.35), lineWidth: 0.7))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.94))
                    .accessibilityHint("Creates a new library collection folder")
                }
            }
        }
    }

    private func filterPill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(isSelected ? Color.white : AppColors.primaryText(colorScheme))
                .padding(.horizontal, 13)
                .padding(.vertical, 6.5)
                .background(
                    isSelected ? AnyShapeStyle(store.themeConfig.accent.startColor) : AnyShapeStyle(Color(.secondarySystemFill)),
                    in: Capsule()
                )
                .contentShape(Capsule())
        }
        .buttonStyle(TactilePressStyle(scale: 0.94))
        .accessibilityLabel(title.replacingOccurrences(of: "★ ", with: "").replacingOccurrences(of: "📁 ", with: "") + " filter")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint("Filters library by \(title.replacingOccurrences(of: "★ ", with: "").replacingOccurrences(of: "📁 ", with: ""))")
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(store.themeConfig.accent.previewGradient.opacity(0.22))
                    .frame(width: 84, height: 84)
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(store.themeConfig.accent.startColor)
            }
            .accessibilityHidden(true)

            Text("No Games Yet")
                .font(.title3.weight(.bold))
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
                .foregroundStyle(AppColors.primaryText(colorScheme))

            Text("Import RPG Maker (XP/VX/VXA/MV/MZ), HTML5, or Flash games from the Import tab, or drop folders/.zip files into Files → PocketRealm → Games.")
                .font(.subheadline)
                .lineLimit(4)
                .foregroundStyle(AppColors.secondaryText(colorScheme))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)

            HStack(spacing: 10) {
                Button(action: openImport) {
                    Label("Go to Import", systemImage: "tray.and.arrow.down.fill")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(store.themeConfig.accent.gradient, in: Capsule())
                        .shadow(color: store.themeConfig.accent.startColor.opacity(0.4), radius: 12, y: 5)
                        .contentShape(Capsule())
                }
                .buttonStyle(GlowPressStyle(tint: store.themeConfig.accent.startColor))
                .accessibilityHint("Opens the Import tab to add games")

                Button {
                    store.scanGamesFolder()
                } label: {
                    Label("Scan Files", systemImage: "folder.badge.gearshape")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .foregroundStyle(AppColors.primaryText(colorScheme))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(AppColors.surface(colorScheme), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(TactilePressStyle(scale: 0.96))
                .accessibilityHint("Scans the PocketRealm Games folder for new games")
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("QUICK START")
                    .font(.system(size: 10, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .tracking(1)
                    .accessibilityAddTraits(.isHeader)
                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                Label("1. Zip your RPG Maker, HTML5, or .swf game", systemImage: "doc.zipper")
                    .lineLimit(2)
                Label("2. Import via Files, Wi-Fi Upload, or Games folder", systemImage: "folder.fill")
                    .lineLimit(2)
                Label("3. Pick your controller skin & press Play", systemImage: "gamecontroller.fill")
                    .lineLimit(2)
            }
            .font(.caption)
            .foregroundStyle(AppColors.secondaryText(colorScheme))
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColors.surface(colorScheme), in: RoundedRectangle(cornerRadius: 14))

            Link(destination: SupportLinks.discordURL) {
                Label("Need help? Join Discord", systemImage: "bubble.left.and.bubble.right.fill")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .foregroundStyle(Color(red: 0.345, green: 0.396, blue: 0.949))
                    .contentShape(Rectangle())
            }
            .accessibilityHint("Opens the PocketRealm Discord community invite")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
        .padding(.horizontal, 20)
        .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(AppColors.border(colorScheme), lineWidth: 0.8))
        .padding(.top, 16)
    }
}
