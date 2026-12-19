import SwiftUI

struct SavesView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text("Saves")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                if store.games.isEmpty {
                    Text("Import a game to manage its save slots here. Saves are also accessible via the Files app under ZRpg Play → Saves.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.65))
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.16), lineWidth: 0.8))
                } else {
                    ForEach(store.games) { game in
                        let files = store.saveFiles(for: game)
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(game.title)
                                    .font(.headline.weight(.semibold))
                                    .foregroundStyle(.white)
                                Spacer()
                                Text("\(files.count) file\(files.count == 1 ? "" : "s")")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.6))
                            }

                            if files.isEmpty {
                                Text("No local save files yet.")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.5))
                            } else {
                                ForEach(files, id: \.path) { file in
                                    HStack {
                                        Image(systemName: "doc.fill")
                                            .foregroundStyle(game.engine.badgeColor)
                                        Text(file.lastPathComponent)
                                            .font(.subheadline)
                                            .foregroundStyle(.white.opacity(0.9))
                                            .lineLimit(1)
                                        Spacer()
                                        Button(role: .destructive) {
                                            store.deleteSaveFile(file)
                                        } label: {
                                            Image(systemName: "trash")
                                                .font(.caption)
                                                .foregroundStyle(.red.opacity(0.85))
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                        .padding(16)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.15), lineWidth: 0.8))
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 100)
        }
    }
}
