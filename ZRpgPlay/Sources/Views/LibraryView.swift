import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
    @EnvironmentObject private var store: AppStore
    var openSettings: () -> Void

    @State private var showFileImporter = false
    @State private var gamePendingDelete: GameEntry?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                headerBar

                if let featured = store.featuredGame {
                    heroCard(for: featured)
                } else {
                    emptyHeroCard
                }

                if !store.recentlyPlayed.isEmpty {
                    recentlyPlayedSection
                }

                if store.games.count > 3 {
                    allGamesGrid
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 100)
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
                        ProgressView()
                            .tint(.white)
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

    private func heroCard(for game: GameEntry) -> some View {
        ZStack(alignment: .bottomLeading) {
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
            .overlay(
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.65)],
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

                    Text(game.engine.displayName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 0.7))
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
        .frame(height: 250)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.2), lineWidth: 0.9)
        )
        .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
        .contextMenu {
            Button {
                store.launch(game)
            } label: {
                Label("Play", systemImage: "play.fill")
            }
            Button(role: .destructive) {
                gamePendingDelete = game
            } label: {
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

            Text("Select an RPG Maker MZ, MV, or HTML5 .zip archive from the Files app to start playing.")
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
        .frame(height: 250)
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
                    ForEach(store.recentlyPlayed) { game in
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
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .topLeading) {
                    LinearGradient(
                        colors: game.gradientColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .frame(width: 118, height: 152)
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
                        .background(Color.black.opacity(0.45), in: Capsule())
                        .padding(8)
                }

                Text(game.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(1)
                    .frame(width: 118, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                gamePendingDelete = game
            } label: {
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
                ForEach(store.games) { game in
                    Button {
                        store.launch(game)
                    } label: {
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(LinearGradient(colors: game.gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 48, height: 48)
                                .overlay(Text(game.engine.rawValue).font(.system(size: 11, weight: .bold)).foregroundStyle(.white))

                            VStack(alignment: .leading, spacing: 3) {
                                Text(game.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text(game.engine.displayName)
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                            Spacer()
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
