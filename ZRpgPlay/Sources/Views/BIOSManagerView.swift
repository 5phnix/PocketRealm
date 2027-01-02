import SwiftUI
import UIKit
import UniformTypeIdentifiers
import ZIPFoundation

struct BIOSItem: Identifiable, Sendable {
    let id: String
    let system: String
    let filename: String
    let relativeSubpath: String
    let note: String
}

struct RTPPackItem: Identifiable, Sendable {
    let id: String
    let engine: String
    let folderName: String
    let note: String
}

private enum BIOSImportTarget: Sendable {
    case bios(subpath: String)
    case rtp(folder: String)
}

struct BIOSManagerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showFileImporter = false
    @State private var importTarget: BIOSImportTarget?
    @State private var refreshToken = UUID()
    @State private var statusBanner: String?
    @State private var isImportingRTP = false

    private static let items: [BIOSItem] = [
        BIOSItem(id: "ps1", system: "PlayStation 1", filename: "scph5501.bin", relativeSubpath: "scph5501.bin", note: "Optional (built-in HLE fallback works; improves compatibility)"),
        BIOSItem(id: "nds7", system: "Nintendo DS", filename: "bios7.bin", relativeSubpath: "bios7.bin", note: "Optional for melonDS DSi/NDS"),
        BIOSItem(id: "nds9", system: "Nintendo DS", filename: "bios9.bin", relativeSubpath: "bios9.bin", note: "Optional for melonDS DSi/NDS"),
        BIOSItem(id: "ndsfw", system: "Nintendo DS", filename: "firmware.bin", relativeSubpath: "firmware.bin", note: "Optional for melonDS DSi/NDS"),
        BIOSItem(id: "gba", system: "Game Boy Advance", filename: "gba_bios.bin", relativeSubpath: "gba_bios.bin", note: "Optional (mGBA has built-in open-source BIOS)")
    ]

    private static let rtpItems: [RTPPackItem] = [
        RTPPackItem(id: "vxace", engine: "RPG Maker VX Ace", folderName: "RPGVXAce", note: "Shared Graphics & Audio for VX Ace games"),
        RTPPackItem(id: "vx", engine: "RPG Maker VX", folderName: "RPGVX", note: "Shared Graphics & Audio for VX games"),
        RTPPackItem(id: "xp", engine: "RPG Maker XP", folderName: "RPGXP", note: "Shared Graphics & Audio for XP games"),
        RTPPackItem(id: "2000", engine: "RPG Maker 2000", folderName: "RPG2000", note: "Shared RTP for EasyRPG 2000 games"),
        RTPPackItem(id: "2003", engine: "RPG Maker 2003", folderName: "RPG2003", note: "Shared RTP for EasyRPG 2003 games")
    ]

    private var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
    }

    private var biosDirectory: URL {
        documentsDirectory.appendingPathComponent("BIOS", isDirectory: true)
    }

    private var rtpDirectory: URL {
        documentsDirectory.appendingPathComponent("RTP", isDirectory: true)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if isImportingRTP || statusBanner != nil {
                    HStack(spacing: 10) {
                        if isImportingRTP {
                            ProgressView()
                                .controlSize(.small)
                                .accessibilityLabel("Importing RTP")
                        }
                        Text(statusBanner ?? "Importing RTP…")
                            .font(.caption.weight(.semibold))
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle((statusBanner ?? "").contains("failed") ? Color.red : Color.green)
                            .accessibilityAddTraits(.updatesFrequently)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color(uiColor: .secondarySystemGroupedBackground))
                    .shadow(color: .black.opacity(0.1), radius: 3, y: 1)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if !isImportingRTP {
                            statusBanner = nil
                        }
                    }
                    .accessibilityLabel(statusBanner ?? "Importing RTP")
                    .accessibilityAddTraits(isImportingRTP ? [] : .isButton)
                    .accessibilityHint("Tap to dismiss status message")
                }

                List {

                Section {
                    Text("BIOS files are stored in Files → On My iPhone → PocketRealm → BIOS.")
                        .font(.caption)
                        .lineLimit(2)
                        .foregroundStyle(.secondary)
                }

                Section("System BIOS Files") {
                    ForEach(Self.items) { item in
                        let destURL = biosDirectory.appendingPathComponent(item.relativeSubpath)
                        let installed = FileManager.default.fileExists(atPath: destURL.path)
                        HStack(spacing: 12) {
                            Image(systemName: installed ? "checkmark.circle.fill" : "circle.dashed")
                                .foregroundStyle(installed ? .green : .secondary)
                                .font(.title3)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(item.filename)
                                        .font(.subheadline.weight(.semibold).monospaced())
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                    Text(item.system)
                                        .font(.caption2.weight(.bold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.secondary.opacity(0.16), in: Capsule())
                                }
                                Text(item.note)
                                    .font(.caption2)
                                    .lineLimit(2)
                                    .foregroundStyle(.secondary)
                                if installed {
                                    let sizeStr = (try? FileManager.default.attributesOfItem(atPath: destURL.path)[.size] as? Int64)
                                        .map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) }
                                    Text(sizeStr.map { "Installed ✓ • \($0)" } ?? "Installed ✓")
                                        .font(.caption2.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .foregroundStyle(.green)
                                }
                            }
                            .accessibilityElement(children: .combine)
                            Spacer()
                            Button(installed ? "Replace" : "Import") {
                                importTarget = .bios(subpath: item.relativeSubpath)
                                showFileImporter = true
                            }
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .contentShape(Rectangle())
                            .accessibilityLabel("\(installed ? "Replace" : "Import") \(item.filename)")
                            .accessibilityHint("Selects a BIOS file from the Files app")
                        }
                        .padding(.vertical, 2)
                        .id("\(item.id)-\(refreshToken)")
                        .swipeActions(edge: .trailing) {
                            if installed {
                                Button("Remove", role: .destructive) {
                                    do {
                                        try FileManager.default.removeItem(at: destURL)
                                        refreshToken = UUID()
                                        statusBanner = "Removed \(item.filename)."
                                    } catch {
                                        statusBanner = "Remove failed: \(error.localizedDescription)"
                                    }
                                }
                                .accessibilityHint("Deletes \(item.filename) from local storage")
                            }
                        }
                    }
                }

                Section("RPG Maker RTP Packs") {
                    Text("Import an RTP .zip once (or copy Graphics/ & Audio/ into Files → On My iPhone → PocketRealm → RTP → RPGVXAce) to share across all games.")
                        .font(.caption)
                        .lineLimit(3)
                        .foregroundStyle(.secondary)

                    ForEach(Self.rtpItems) { item in
                        let destURL = rtpDirectory.appendingPathComponent(item.folderName, isDirectory: true)
                        let installed = isRTPInstalled(at: destURL)
                        HStack(spacing: 12) {
                            Image(systemName: installed ? "checkmark.circle.fill" : "circle.dashed")
                                .foregroundStyle(installed ? .green : .secondary)
                                .font(.title3)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(item.engine)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                    Text(item.folderName)
                                        .font(.caption2.weight(.bold).monospaced())
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.secondary.opacity(0.16), in: Capsule())
                                }
                                Text(item.note)
                                    .font(.caption2)
                                    .lineLimit(2)
                                    .foregroundStyle(.secondary)
                                if installed {
                                    Text(rtpSummary(at: destURL))
                                        .font(.caption2.weight(.semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                        .foregroundStyle(.green)
                                }
                            }
                            .accessibilityElement(children: .combine)
                            Spacer()
                            Button(installed ? "Replace" : (isImportingRTP ? "Importing…" : "Import .zip")) {
                                importTarget = .rtp(folder: item.folderName)
                                showFileImporter = true
                            }
                            .lineLimit(1)
                            .contentShape(Rectangle())
                            .minimumScaleFactor(0.85)
                            .disabled(isImportingRTP)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .accessibilityLabel("\(installed ? "Replace" : "Import") \(item.engine) RTP")
                            .accessibilityHint("Selects an RTP zip archive from the Files app")
                        }
                        .padding(.vertical, 2)
                        .id("rtp-\(item.id)-\(refreshToken)")
                        .swipeActions(edge: .trailing) {
                            if installed {
                                Button("Remove", role: .destructive) {
                                    do {
                                        try FileManager.default.removeItem(at: destURL)
                                        refreshToken = UUID()
                                        statusBanner = "Removed \(item.folderName) RTP."
                                    } catch {
                                        statusBanner = "Remove failed: \(error.localizedDescription)"
                                    }
                                }
                                .accessibilityHint("Deletes \(item.folderName) RTP pack from local storage")
                            }
                        }
                    }
                }
                }
            }
            .navigationTitle("BIOS & RTP Manager")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        refreshToken = UUID()
                        statusBanner = "Refreshed BIOS & RTP status ✓"
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TactilePressStyle(scale: 0.92))
                    .accessibilityLabel("Refresh BIOS & RTP Status")
                    .accessibilityHint("Re-checks installed BIOS files and RTP packs")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .buttonStyle(TactilePressStyle(scale: 0.94))
                        .accessibilityHint("Closes the BIOS and RTP manager")
                }
            }
            .sheet(isPresented: $showFileImporter) {
                BIOSDocumentPicker(
                    contentTypes: [.item, .zip, .archive, .data]
                ) { url in
                    guard let src = url else { return }
                    let target = importTarget ?? .rtp(folder: "RPGVXAce")
                    switch target {
                    case .bios(let subpath):
                        let accessed = src.startAccessingSecurityScopedResource()
                        defer { if accessed { src.stopAccessingSecurityScopedResource() } }
                        let dest = biosDirectory.appendingPathComponent(subpath)
                        do {
                            try GameImporter.safeReplaceCopy(from: src, to: dest)
                            refreshToken = UUID()
                            statusBanner = "Imported \(dest.lastPathComponent)!"
                        } catch {
                            EngineLogger.shared.log("[BIOS] Import failed: \(error.localizedDescription)")
                            statusBanner = "Import failed: \(error.localizedDescription)"
                        }
                    case .rtp(let folder):
                        importRTPZip(from: src, intoFolder: folder)
                    }
                }
            }
        }
    }

    private func isRTPInstalled(at folderURL: URL) -> Bool {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(atPath: folderURL.path) else { return false }
        return entries.contains { name in
            let lower = name.lowercased()
            return lower == "graphics" || lower == "audio" || lower.hasSuffix(".rtp")
        }
    }

    private func rtpSummary(at folderURL: URL) -> String {
        let entries = ((try? FileManager.default.contentsOfDirectory(atPath: folderURL.path)) ?? [])
            .map { $0.lowercased() }
        let hasGraphics = entries.contains("graphics")
        let hasAudio = entries.contains("audio")
        if hasGraphics && hasAudio { return "Ready · Graphics ✓ Audio ✓" }
        if hasGraphics { return "Ready · Graphics ✓" }
        if hasAudio { return "Ready · Audio ✓" }
        return "Installed ✓"
    }

    private func importRTPZip(from zipURL: URL, intoFolder folderName: String) {
        guard !isImportingRTP else { return }
        isImportingRTP = true
        statusBanner = "Extracting \(folderName) RTP…"
        EngineLogger.shared.log("[RTP] Starting import from \(zipURL.lastPathComponent) into \(folderName)")
        let rtpDir = rtpDirectory

        Task.detached(priority: .userInitiated) {
            let accessed = zipURL.startAccessingSecurityScopedResource()
            defer { if accessed { zipURL.stopAccessingSecurityScopedResource() } }

            let fm = FileManager.default
            let tempDir = fm.temporaryDirectory.appendingPathComponent("rtp-\(UUID().uuidString)", isDirectory: true)
            defer {
                if fm.fileExists(atPath: tempDir.path) {
                    do {
                        try fm.removeItem(at: tempDir)
                    } catch {
                        EngineLogger.shared.log("[RTP] Temp cleanup failed: \(error.localizedDescription)")
                    }
                }
            }

            do {
                try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
                try fm.unzipItem(at: zipURL, to: tempDir)

                // Unwrap a single wrapper folder (e.g., RPGVXAce_RTP/Graphics/... -> Graphics/...)
                let sourceRoot = GameImporter.unwrapRTPDirectory(from: tempDir)

                let dest = rtpDir.appendingPathComponent(folderName, isDirectory: true)
                try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                if fm.fileExists(atPath: dest.path) {
                    _ = try fm.replaceItemAt(dest, withItemAt: sourceRoot)
                } else {
                    try fm.moveItem(at: sourceRoot, to: dest)
                }
                EngineLogger.shared.log("[RTP] Installed \(folderName) RTP successfully")
                await MainActor.run {
                    isImportingRTP = false
                    refreshToken = UUID()
                    statusBanner = "Installed \(folderName) RTP!"
                }
            } catch {
                EngineLogger.shared.log("[RTP] Import failed: \(error.localizedDescription)")
                await MainActor.run {
                    isImportingRTP = false
                    statusBanner = "RTP import failed: \(error.localizedDescription)"
                }
            }
        }
    }
}

private struct BIOSDocumentPicker: UIViewControllerRepresentable {
    let contentTypes: [UTType]
    let onPick: (URL?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL?) -> Void

        init(onPick: @escaping (URL?) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onPick(urls.first)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onPick(nil)
        }
    }
}
