import SwiftUI
import UniformTypeIdentifiers
import ZIPFoundation

struct BIOSItem: Identifiable {
    let id: String
    let system: String
    let filename: String
    let relativeSubpath: String
    let note: String
}

struct RTPPackItem: Identifiable {
    let id: String
    let engine: String
    let folderName: String
    let note: String
}

struct BIOSManagerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showImporter = false
    @State private var showRTPImporter = false
    @State private var targetSubpath: String?
    @State private var targetRTPFolder: String?
    @State private var refreshToken = UUID()
    @State private var statusBanner: String?
    @State private var isImportingRTP = false

    private let items: [BIOSItem] = [
        BIOSItem(id: "ps1", system: "PlayStation 1", filename: "scph5501.bin", relativeSubpath: "scph5501.bin", note: "Optional (built-in HLE fallback works; improves compatibility)"),
        BIOSItem(id: "nds7", system: "Nintendo DS", filename: "bios7.bin", relativeSubpath: "bios7.bin", note: "Optional for melonDS DSi/NDS"),
        BIOSItem(id: "nds9", system: "Nintendo DS", filename: "bios9.bin", relativeSubpath: "bios9.bin", note: "Optional for melonDS DSi/NDS"),
        BIOSItem(id: "ndsfw", system: "Nintendo DS", filename: "firmware.bin", relativeSubpath: "firmware.bin", note: "Optional for melonDS DSi/NDS"),
        BIOSItem(id: "gba", system: "Game Boy Advance", filename: "gba_bios.bin", relativeSubpath: "gba_bios.bin", note: "Optional (mGBA has built-in open-source BIOS)")
    ]

    private let rtpItems: [RTPPackItem] = [
        RTPPackItem(id: "vxace", engine: "RPG Maker VX Ace", folderName: "RPGVXAce", note: "Shared Graphics & Audio for VX Ace games"),
        RTPPackItem(id: "vx", engine: "RPG Maker VX", folderName: "RPGVX", note: "Shared Graphics & Audio for VX games"),
        RTPPackItem(id: "xp", engine: "RPG Maker XP", folderName: "RPGXP", note: "Shared Graphics & Audio for XP games"),
        RTPPackItem(id: "2000", engine: "RPG Maker 2000", folderName: "RPG2000", note: "Shared RTP for EasyRPG 2000 games"),
        RTPPackItem(id: "2003", engine: "RPG Maker 2003", folderName: "RPG2003", note: "Shared RTP for EasyRPG 2003 games")
    ]

    private var biosDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("BIOS", isDirectory: true)
    }

    private var rtpDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("RTP", isDirectory: true)
    }

    var body: some View {
        NavigationStack {
            List {
                if let statusBanner {
                    Section {
                        Text(statusBanner)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.green)
                    }
                }

                Section {
                    Text("BIOS files are stored in Files → On My iPhone → PocketRealm → BIOS.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("System BIOS Files") {
                    ForEach(items) { item in
                        let destURL = biosDirectory.appendingPathComponent(item.relativeSubpath)
                        let installed = FileManager.default.fileExists(atPath: destURL.path)
                        HStack(spacing: 12) {
                            Image(systemName: installed ? "checkmark.circle.fill" : "circle.dashed")
                                .foregroundStyle(installed ? .green : .secondary)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(item.filename)
                                        .font(.subheadline.weight(.semibold).monospaced())
                                    Text(item.system)
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.secondary.opacity(0.16), in: Capsule())
                                }
                                Text(item.note)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(installed ? "Replace" : "Import") {
                                targetSubpath = item.relativeSubpath
                                showImporter = true
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        .padding(.vertical, 2)
                        .id("\(item.id)-\(refreshToken)")
                    }
                }

                Section("RPG Maker RTP Packs") {
                    Text("Import an RTP .zip once (or copy Graphics/ & Audio/ into Files → On My iPhone → PocketRealm → RTP → RPGVXAce) to share across all games.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    ForEach(rtpItems) { item in
                        let destURL = rtpDirectory.appendingPathComponent(item.folderName, isDirectory: true)
                        let installed = isRTPInstalled(at: destURL)
                        HStack(spacing: 12) {
                            Image(systemName: installed ? "checkmark.circle.fill" : "circle.dashed")
                                .foregroundStyle(installed ? .green : .secondary)
                                .font(.title3)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(item.engine)
                                        .font(.subheadline.weight(.semibold))
                                    Text(item.folderName)
                                        .font(.caption2.weight(.bold).monospaced())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.secondary.opacity(0.16), in: Capsule())
                                }
                                Text(item.note)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button(installed ? "Replace" : (isImportingRTP && targetRTPFolder == item.folderName ? "Importing…" : "Import .zip")) {
                                targetRTPFolder = item.folderName
                                showRTPImporter = true
                            }
                            .disabled(isImportingRTP)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        .padding(.vertical, 2)
                        .id("rtp-\(item.id)-\(refreshToken)")
                    }
                }
            }
            .navigationTitle("BIOS & RTP Manager")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .background(
                Color.clear
                    .fileImporter(
                        isPresented: $showImporter,
                        allowedContentTypes: [.item, .data],
                        allowsMultipleSelection: false
                    ) { result in
                        guard case .success(let urls) = result, let src = urls.first else { return }
                        let accessed = src.startAccessingSecurityScopedResource()
                        defer { if accessed { src.stopAccessingSecurityScopedResource() } }
                        let subpath = targetSubpath ?? src.lastPathComponent
                        let dest = biosDirectory.appendingPathComponent(subpath)
                        do {
                            try FileManager.default.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                            if FileManager.default.fileExists(atPath: dest.path) {
                                try FileManager.default.removeItem(at: dest)
                            }
                            try FileManager.default.copyItem(at: src, to: dest)
                            refreshToken = UUID()
                            statusBanner = "Imported \(dest.lastPathComponent)!"
                        } catch {
                            statusBanner = "Import failed: \(error.localizedDescription)"
                        }
                    }
            )
            .overlay(
                Color.clear
                    .frame(width: 0, height: 0)
                    .fileImporter(
                        isPresented: $showRTPImporter,
                        allowedContentTypes: [.zip, .archive, .data, .item],
                        allowsMultipleSelection: false
                    ) { result in
                        switch result {
                        case .failure(let err):
                            statusBanner = "File picker failed: \(err.localizedDescription)"
                        case .success(let urls):
                            guard let src = urls.first, let folder = targetRTPFolder else { return }
                            importRTPZip(from: src, intoFolder: folder)
                        }
                    }
            )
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

    private func importRTPZip(from zipURL: URL, intoFolder folderName: String) {
        let accessed = zipURL.startAccessingSecurityScopedResource()
        let fm = FileManager.default
        let tempZip = fm.temporaryDirectory.appendingPathComponent("rtp-src-\(UUID().uuidString).zip")
        do {
            try fm.copyItem(at: zipURL, to: tempZip)
        } catch {
            if accessed { zipURL.stopAccessingSecurityScopedResource() }
            statusBanner = "RTP copy failed: \(error.localizedDescription)"
            return
        }
        if accessed { zipURL.stopAccessingSecurityScopedResource() }

        isImportingRTP = true
        statusBanner = "Extracting \(folderName) RTP…"
        let rtpDir = rtpDirectory

        Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            let tempDir = fm.temporaryDirectory.appendingPathComponent("rtp-\(UUID().uuidString)", isDirectory: true)
            defer {
                try? fm.removeItem(at: tempDir)
                try? fm.removeItem(at: tempZip)
            }

            do {
                try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
                try fm.unzipItem(at: tempZip, to: tempDir)

                // Unwrap a single wrapper folder (e.g., RPGVXAce_RTP/Graphics/... -> Graphics/...)
                var sourceRoot = tempDir
                for _ in 0..<2 {
                    let contents = (try? fm.contentsOfDirectory(at: sourceRoot, includingPropertiesForKeys: [.isDirectoryKey]))?
                        .filter { !$0.lastPathComponent.hasPrefix(".") && $0.lastPathComponent != "__MACOSX" } ?? []
                    if contents.count == 1,
                       let only = contents.first,
                       (try? only.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true,
                       only.lastPathComponent.caseInsensitiveCompare("Graphics") != .orderedSame,
                       only.lastPathComponent.caseInsensitiveCompare("Audio") != .orderedSame {
                        sourceRoot = only
                    } else {
                        break
                    }
                }

                let dest = rtpDir.appendingPathComponent(folderName, isDirectory: true)
                if fm.fileExists(atPath: dest.path) {
                    try fm.removeItem(at: dest)
                }
                try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                try fm.moveItem(at: sourceRoot, to: dest)
                await MainActor.run {
                    isImportingRTP = false
                    refreshToken = UUID()
                    statusBanner = "Installed \(folderName) RTP!"
                }
            } catch {
                await MainActor.run {
                    isImportingRTP = false
                    statusBanner = "RTP import failed: \(error.localizedDescription)"
                }
            }
        }
    }
}
