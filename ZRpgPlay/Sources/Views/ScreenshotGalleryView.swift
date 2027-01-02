import SwiftUI
import UIKit

enum ScreenshotStore {
    static func directory(for gameID: UUID) -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return docs
            .appendingPathComponent("PocketRealm", isDirectory: true)
            .appendingPathComponent("Screenshots", isDirectory: true)
            .appendingPathComponent(gameID.uuidString, isDirectory: true)
    }

    @discardableResult
    static func save(_ image: UIImage, for gameID: UUID) -> URL? {
        let dir = directory(for: gameID)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            EngineLogger.shared.log("[Screenshot] Failed to create screenshots directory: \(error.localizedDescription)")
        }
        let stamp = Int(Date().timeIntervalSince1970 * 1000)
        let fileURL = dir.appendingPathComponent("shot_\(stamp).png")
        guard let data = image.pngData() else { return nil }
        do {
            try data.write(to: fileURL, options: .atomic)
            return fileURL
        } catch {
            EngineLogger.shared.log("[Screenshot] Failed saving \(fileURL.lastPathComponent): \(error.localizedDescription)")
            return nil
        }
    }

    static func list(for gameID: UUID) -> [URL] {
        let dir = directory(for: gameID)
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.creationDateKey],
            options: .skipsHiddenFiles
        ) else { return [] }
        return items
            .filter { $0.pathExtension.lowercased() == "png" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }
}

struct ScreenshotGalleryView: View {
    let game: GameEntry
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var shots: [URL] = []
    @State private var previewImage: UIImage? = nil
    @State private var showClearAllConfirm = false
    @State private var coverStatusMessage: String?

    private static let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        NavigationStack {
            contentView
                .background(AppColors.canvas(colorScheme).ignoresSafeArea())
                .navigationTitle(shots.isEmpty ? "Screenshots" : "Screenshots (\(shots.count))")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if !shots.isEmpty {
                        ToolbarItem(placement: .topBarLeading) {
                            HStack(spacing: 12) {
                                Button("Clear All", role: .destructive) {
                                    showClearAllConfirm = true
                                }
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                                .foregroundStyle(.red)
                                .buttonStyle(TactilePressStyle(scale: 0.94))
                                .accessibilityLabel("Clear all screenshots")
                                .accessibilityHint("Prompts to delete all screenshots for this game")
                                ShareLink(items: shots) {
                                    Image(systemName: "square.and.arrow.up.on.square")
                                        .contentShape(Rectangle())
                                }
                                .accessibilityLabel("Share All Screenshots")
                                .accessibilityHint("Opens share sheet for all screenshots of this game")
                            }
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { dismiss() }
                            .fontWeight(.semibold)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .buttonStyle(TactilePressStyle(scale: 0.94))
                            .accessibilityHint("Closes the screenshot gallery")
                    }
                }
                .alert("Clear All Screenshots?", isPresented: $showClearAllConfirm) {
                    Button("Delete All", role: .destructive) {
                        for url in shots {
                            do {
                                try FileManager.default.removeItem(at: url)
                            } catch {
                                EngineLogger.shared.log("[Screenshot] Failed deleting \(url.lastPathComponent): \(error.localizedDescription)")
                            }
                        }
                        shots.removeAll()
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This will permanently remove all \(shots.count) screenshots for \(game.title).")
                }
                .onAppear {
                    shots = ScreenshotStore.list(for: game.id)
                }
                .overlay(alignment: .bottom) {
                    coverToastOverlay
                }
                .overlay {
                    if let img = previewImage {
                        previewOverlay(img: img)
                    }
                }
        }
    }

    @ViewBuilder
    private var contentView: some View {
        if shots.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 42))
                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                    .accessibilityHidden(true)
                Text("No Screenshots Yet")
                    .font(.headline.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .accessibilityAddTraits(.isHeader)
                    .foregroundStyle(AppColors.primaryText(colorScheme))
                Text("Tap Screenshot in the pause menu while playing to save moments here.")
                    .font(.caption)
                    .lineLimit(3)
                    .foregroundStyle(AppColors.secondaryText(colorScheme))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 36)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVGrid(columns: Self.columns, spacing: 12) {
                    ForEach(shots, id: \.self) { url in
                        if let uiImage = UIImage(contentsOfFile: url.path) {
                            screenshotCard(url: url, uiImage: uiImage)
                        }
                    }
                }
                .padding(16)
            }
        }
    }

    @ViewBuilder
    private var coverToastOverlay: some View {
        if let coverStatusMessage {
            Text(coverStatusMessage)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(.white)
                .accessibilityAddTraits(.updatesFrequently)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background((coverStatusMessage.contains("failed") ? Color.red : Color.green).opacity(0.9), in: Capsule())
                .padding(.bottom, 20)
                .allowsHitTesting(false)
                .task(id: coverStatusMessage) {
                    let current = coverStatusMessage
                    try? await Task.sleep(nanoseconds: 2_200_000_000)
                    if self.coverStatusMessage == current {
                        self.coverStatusMessage = nil
                    }
                }
        }
    }

    private func previewOverlay(img: UIImage) -> some View {
        ZStack {
            Color.black.opacity(0.92)
                .ignoresSafeArea()
                .onTapGesture { previewImage = nil }
            Image(uiImage: img)
                .resizable()
                .scaledToFit()
                .padding(16)
                .accessibilityLabel("Full-screen screenshot preview")
            VStack {
                HStack {
                    Spacer()
                    Button {
                        previewImage = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title)
                            .foregroundStyle(.white.opacity(0.85))
                            .padding(20)
                            .contentShape(Circle())
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.92))
                    .accessibilityLabel("Close screenshot preview")
                    .accessibilityHint("Dismisses full-screen screenshot preview")
                }
                Spacer()
            }
        }
        .accessibilityAddTraits(.isModal)
        .transition(.opacity)
    }

    @ViewBuilder
    private func screenshotCard(url: URL, uiImage: UIImage) -> some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.black.opacity(0.25))
                .frame(height: 118)
                .overlay {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .contentShape(RoundedRectangle(cornerRadius: 12))
                .onTapGesture {
                    previewImage = uiImage
                }
                .accessibilityLabel("Preview screenshot")
                .accessibilityHint("Opens screenshot in full-screen preview")
                .accessibilityAddTraits(.isButton)

            HStack(spacing: 10) {
                ShareLink(item: url) {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.caption2.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .padding(4)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Share screenshot")
                .accessibilityHint("Opens share sheet for this screenshot")
                Button {
                    if let jpegData = uiImage.jpegData(compressionQuality: 0.85) {
                        store.setCustomCover(jpegData, for: game)
                        coverStatusMessage = "Set screenshot as game cover ✓"
                    }
                } label: {
                    Image(systemName: "photo.badge.checkmark")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.cyan)
                        .padding(4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactilePressStyle(scale: 0.92))
                .accessibilityLabel("Set as Game Cover")
                .accessibilityHint("Uses this screenshot as the library cover art")
                Spacer()
                Button(role: .destructive) {
                    do {
                        try FileManager.default.removeItem(at: url)
                        shots.removeAll { $0 == url }
                    } catch {
                        coverStatusMessage = "Delete failed: \(error.localizedDescription)"
                    }
                } label: {
                    Image(systemName: "trash")
                        .font(.caption2)
                        .foregroundStyle(.red)
                        .padding(4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactilePressStyle(scale: 0.92))
                .accessibilityLabel("Delete Screenshot")
                .accessibilityHint("Permanently deletes this screenshot")
            }
            .padding(.horizontal, 4)
        }
        .padding(8)
        .background(AppColors.card(colorScheme), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppColors.border(colorScheme), lineWidth: 0.7))
    }
}
