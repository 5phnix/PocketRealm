import SwiftUI

struct OpenSourceLibrary: Identifiable, Sendable {
    var id: String { name }
    let name: String
    let license: String
    let role: String
    let copyright: String
    let url: String
}

struct OpenSourceLicensesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var query = ""

    private static let libraries: [OpenSourceLibrary] = [
        .init(name: "mkxp-z", license: "GPLv2+", role: "RPG Maker XP / VX / VX Ace native engine", copyright: "Copyright (C) mkxp-z contributors & Ancurio", url: "https://github.com/mkxp-z/mkxp-z"),
        .init(name: "PCSX-ReARMed", license: "GPLv2+", role: "PlayStation 1 (PSX) no-JIT libretro core", copyright: "Copyright (C) notaz & libretro contributors", url: "https://github.com/libretro/pcsx_rearmed"),
        .init(name: "Ren'Py 8", license: "MIT", role: "Visual novel engine runtime", copyright: "Copyright (C) Tom Rothamel", url: "https://www.renpy.org"),
        .init(name: "CPython 3.13", license: "PSF-2.0", role: "Embedded Python framework (PEP 730 iOS)", copyright: "Copyright (C) Python Software Foundation", url: "https://www.python.org"),
        .init(name: "pygame_sdl2", license: "LGPLv2.1+ / zlib", role: "Ren'Py SDL2 graphics & input bindings", copyright: "Copyright (C) Tom Rothamel", url: "https://github.com/renpy/pygame_sdl2"),
        .init(name: "mGBA", license: "MPL-2.0", role: "Game Boy / GBC / GBA emulator core", copyright: "Copyright (C) Jeffrey Pfau", url: "https://mgba.io"),
        .init(name: "EasyRPG Player", license: "GPLv3+", role: "RPG Maker 2000/2003 native engine", copyright: "Copyright (C) EasyRPG authors", url: "https://easyrpg.org"),
        .init(name: "Snes9x", license: "Non-commercial / MIT-style", role: "Super Nintendo (SNES) emulator core", copyright: "Copyright (C) Snes9x team", url: "https://github.com/snes9xgit/snes9x"),
        .init(name: "liblcf", license: "MIT", role: "RPG Maker 2000/2003 reader for EasyRPG", copyright: "Copyright (C) EasyRPG authors", url: "https://github.com/EasyRPG/liblcf"),
        .init(name: "Ruby (MRI 3.3)", license: "Ruby / BSD-2-Clause", role: "RGSS scripting runtime for mkxp-z", copyright: "Copyright (C) Yukihiro Matsumoto", url: "https://www.ruby-lang.org"),
        .init(name: "SDL2", license: "zlib", role: "Windowing, input, and event forwarding", copyright: "Copyright (C) Sam Lantinga", url: "https://www.libsdl.org"),
        .init(name: "SDL2_image", license: "zlib", role: "Image decoding for mkxp-z", copyright: "Copyright (C) Sam Lantinga", url: "https://github.com/libsdl-org/SDL_image"),
        .init(name: "SDL2_ttf", license: "zlib", role: "TrueType font rendering for mkxp-z", copyright: "Copyright (C) Sam Lantinga", url: "https://github.com/libsdl-org/SDL_ttf"),
        .init(name: "SDL2_sound", license: "zlib", role: "Audio stream decoding for mkxp-z", copyright: "Copyright (C) Ryan C. Gordon", url: "https://github.com/icculus/SDL_sound"),
        .init(name: "OpenAL Soft", license: "LGPLv2+", role: "Cross-platform 3D audio backend", copyright: "Copyright (C) Chris Robinson & contributors", url: "https://github.com/kcat/openal-soft"),
        .init(name: "FluidSynth", license: "LGPLv2.1+", role: "MIDI synthesis for RPG Maker BGM", copyright: "Copyright (C) FluidSynth contributors", url: "https://github.com/FluidSynth/fluidsynth"),
        .init(name: "PhysicsFS", license: "zlib", role: "Virtual filesystem & RGSS archive access", copyright: "Copyright (C) Ryan C. Gordon", url: "https://github.com/icculus/physfs"),
        .init(name: "FreeType", license: "FTL / GPLv2", role: "Font glyph rasterization", copyright: "Copyright (C) The FreeType Project", url: "https://freetype.org"),
        .init(name: "Pixman", license: "MIT", role: "Low-level pixel manipulation", copyright: "Copyright (C) Pixman contributors", url: "https://gitlab.freedesktop.org/pixman/pixman"),
        .init(name: "libogg & libvorbis", license: "BSD-3-Clause", role: "Ogg Vorbis audio decoding", copyright: "Copyright (C) Xiph.Org Foundation", url: "https://xiph.org"),
        .init(name: "libtheora & theoraplay", license: "BSD-3-Clause / zlib", role: "Theora video playback", copyright: "Copyright (C) Xiph.Org & Ryan C. Gordon", url: "https://xiph.org/theora"),
        .init(name: "uchardet", license: "MPL-1.1 / GPLv2", role: "Text encoding detection", copyright: "Copyright (C) BYVoid & contributors", url: "https://www.freedesktop.org/wiki/Software/uchardet"),
        .init(name: "zlib", license: "zlib", role: "Compression & archive support", copyright: "Copyright (C) Jean-loup Gailly & Mark Adler", url: "https://zlib.net"),
        .init(name: "Ruffle", license: "MIT / Apache-2.0", role: "Offline Flash (.swf) WebAssembly player", copyright: "Copyright (C) Ruffle contributors", url: "https://ruffle.rs"),
        .init(name: "stb_vorbis", license: "Public Domain / MIT", role: "Fast in-app .ogg to .wav decoder", copyright: "Copyright (C) Sean Barrett", url: "https://github.com/nothings/stb"),
        .init(name: "ZIPFoundation", license: "MIT", role: "Fast .zip game import & save backups", copyright: "Copyright (C) Thomas Zoechling", url: "https://github.com/weichsel/ZIPFoundation")
    ]

    private var filtered: [OpenSourceLibrary] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return Self.libraries }
        return Self.libraries.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed) ||
            $0.license.localizedCaseInsensitiveContains(trimmed) ||
            $0.role.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("PocketRealm is built on open-source software. Full license texts are available from each project's repository below.")
                        .font(.caption)
                        .lineLimit(3)
                        .foregroundStyle(AppColors.secondaryText(colorScheme))
                        .listRowBackground(AppColors.card(colorScheme))
                }

                Section("Bundled Libraries (\(filtered.count))") {
                    ForEach(filtered) { lib in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(lib.name)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(AppColors.primaryText(colorScheme))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                Spacer()
                                Text(lib.license)
                                    .font(.system(size: 10, weight: .bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color.cyan.opacity(0.16), in: Capsule())
                                    .foregroundStyle(.cyan)
                                    .accessibilityLabel("License: \(lib.license)")
                            }
                            Text(lib.role)
                                .font(.caption)
                                .lineLimit(2)
                                .foregroundStyle(AppColors.primaryText(colorScheme).opacity(0.85))
                            Text(lib.copyright)
                                .font(.caption2)
                                .lineLimit(2)
                                .foregroundStyle(AppColors.secondaryText(colorScheme))
                            if let link = URL(string: lib.url) {
                                Link(lib.url, destination: link)
                                    .font(.caption2)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .foregroundStyle(.cyan)
                                    .contentShape(Rectangle())
                                    .accessibilityLabel("Open \(lib.name) repository")
                                    .accessibilityHint("Opens the repository for \(lib.name)")
                            }
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(AppColors.card(colorScheme))
                        .accessibilityElement(children: .contain)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppColors.canvas(colorScheme).ignoresSafeArea())
            .navigationTitle("Open Source Licenses")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Search libraries or licenses")
            .submitLabel(.search)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .buttonStyle(TactilePressStyle(scale: 0.94))
                        .accessibilityHint("Closes open source licenses")
                }
            }
        }
    }
}
