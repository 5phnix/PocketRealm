import SwiftUI

struct SavesView: View {
    @EnvironmentObject private var store: AppStore
    @State private var exportedURL: URL?

    var body: some View {
        VStack(spacing: 0) {
            Text("Saves")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 8)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {

                if store.games.isEmpty {
                    Text("Import a game to manage and back up its save slots here. Saves are also accessible via the Files app under PocketRealm → Saves.")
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
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(game.title)
                                        .font(.headline.weight(.semibold))
                                        .foregroundStyle(.white)
                                    Text("\(files.count) save file\(files.count == 1 ? "" : "s")")
                                        .font(.caption)
                                        .foregroundStyle(.white.opacity(0.6))
                                }

                                Spacer()

                                if !files.isEmpty, let zipURL = store.exportSavesArchive(for: game) {
                                    ShareLink(item: zipURL) {
                                        Label("Backup", systemImage: "square.and.arrow.up")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(Color.white.opacity(0.14), in: Capsule())
                                    }
                                }
                            }

                            if files.isEmpty {
                                Text("No local save files yet.")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.5))
                            } else {
                                ForEach(files, id: \.path) { file in
                                    let vals = try? file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
                                    let sizeKB = Double(vals?.fileSize ?? 0) / 1024.0
                                    let modStr = vals?.contentModificationDate.map {
                                        RelativeDateTimeFormatter().localizedString(for: $0, relativeTo: Date())
                                    } ?? ""
                                    HStack {
                                        Image(systemName: "doc.fill")
                                            .foregroundStyle(game.engine.badgeColor)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(file.lastPathComponent)
                                                .font(.subheadline)
                                                .foregroundStyle(.white.opacity(0.9))
                                                .lineLimit(1)
                                            Text(String(format: "%.1f KB%@", sizeKB, modStr.isEmpty ? "" : " • \(modStr)"))
                                                .font(.caption2)
                                                .foregroundStyle(.white.opacity(0.5))
                                        }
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
            .padding(.top, 6)
            .padding(.bottom, 110)
        }
        }
    }
}
