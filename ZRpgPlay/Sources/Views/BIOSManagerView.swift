import SwiftUI
import UniformTypeIdentifiers

struct BIOSItem: Identifiable {
    let id: String
    let system: String
    let filename: String
    let relativeSubpath: String
    let note: String
}

struct BIOSManagerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showImporter = false
    @State private var targetSubpath: String?
    @State private var refreshToken = UUID()
    @State private var statusBanner: String?

    private let items: [BIOSItem] = [
        BIOSItem(id: "ps1", system: "PlayStation 1", filename: "scph5501.bin", relativeSubpath: "scph5501.bin", note: "Optional (built-in HLE fallback works; improves compatibility)"),
        BIOSItem(id: "nds7", system: "Nintendo DS", filename: "bios7.bin", relativeSubpath: "bios7.bin", note: "Optional for melonDS DSi/NDS"),
        BIOSItem(id: "nds9", system: "Nintendo DS", filename: "bios9.bin", relativeSubpath: "bios9.bin", note: "Optional for melonDS DSi/NDS"),
        BIOSItem(id: "ndsfw", system: "Nintendo DS", filename: "firmware.bin", relativeSubpath: "firmware.bin", note: "Optional for melonDS DSi/NDS"),
        BIOSItem(id: "dc_boot", system: "Dreamcast", filename: "dc_boot.bin", relativeSubpath: "dc/dc_boot.bin", note: "Optional (full Dreamcast boot animation & compatibility)"),
        BIOSItem(id: "dc_flash", system: "Dreamcast", filename: "dc_flash.bin", relativeSubpath: "dc/dc_flash.bin", note: "Optional (Dreamcast flash/region data)"),
        BIOSItem(id: "gba", system: "Game Boy Advance", filename: "gba_bios.bin", relativeSubpath: "gba_bios.bin", note: "Optional (mGBA has built-in open-source BIOS)")
    ]

    private var biosDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("BIOS", isDirectory: true)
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
            }
            .navigationTitle("BIOS Manager")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.item],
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
        }
    }
}
