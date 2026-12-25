# PocketRealm (iOS)

> A free, ad-free, Apple-Native multi-engine game runner for iPhone & iPad — play **GameCube**, **Wii**, **PS2**, **Dreamcast**, **PSP**, **N64**, **PS1**, **Nintendo DS**, **SNES**, **NES**, **GBA / GBC / GB**, **Sega Genesis**, **RPG Maker MV/MZ/XP/VX/VXA/2000/2003**, **Ren'Py 8**, **HTML5**, and **Flash (`.swf`)**.

[![Release](https://img.shields.io/github/v/release/5phnix/PocketRealm?color=38bdf8&style=flat-square)](https://github.com/5phnix/PocketRealm/releases/latest)
[![Platform](https://img.shields.io/badge/platform-iOS%2016%2B%20(arm64%20%7C%20No--JIT)-6366f1?style=flat-square)](https://github.com/5phnix/PocketRealm)
[![Discord](https://img.shields.io/badge/Discord-Join%20Community-5865F2?style=flat-square&logo=discord&logoColor=white)](https://discord.gg/BgtqebFu7q)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-Support%20PocketRealm-FF5E5B?style=flat-square&logo=ko-fi&logoColor=white)](https://ko-fi.com/5phnix)

---

## Screenshots (Real iPhone)

| Library & Collections | Easy Import | Settings & Badges | Live Gameplay |
| :---: | :---: | :---: | :---: |
| ![Library](docs/screenshots/library.jpg) | ![Import](docs/screenshots/import.jpg) | ![Settings](docs/screenshots/settings.jpg) | ![Gameplay](docs/screenshots/gameplay.jpg) |

---

## Supported Engines (All Zero-JIT ARM64)

| Engine | Runtime | Status |
|---|---|---|
| **PlayStation 1 (PSX)** | Native **`PCSX-ReARMed`** (no-JIT `arm64-apple-ios`, `.chd`/`.pbp`/`.m3u`/`.cue`/`.bin`/`.iso` + optional `BIOS/`) | ✅ Linked |
| **GameCube & Wii** | Native **`Dolphin`** (`arm64-apple-ios`, GLES3 `HW_RENDER`, `.rvz`/`.gcm`/`.wbfs` + CoreMotion tilt/shake, 1-Tap StikJIT) | ✅ Linked |
| **Nintendo 64 (N64)** | Native **`Mupen64Plus-Next`** (`arm64-apple-ios`, GLES3, `.n64`/`.z64`/`.v64`, 1-Tap StikJIT) | ✅ Linked |
| **PlayStation Portable (PSP)** | Native **`PPSSPP`** (`arm64-apple-ios`, GLES3, `.cso`/`.iso`, 1-Tap StikJIT) | ✅ Linked |
| **Dreamcast** | Native **`Flycast`** (`arm64-apple-ios`, GLES3, `.cdi`/`.gdi`/`.iso`, 1-Tap StikJIT) | 🛠 CI Ready |
| **PlayStation 2 (PS2)** | Native **`Play!`** (`arm64-apple-ios`, GLES3, `.iso`/`.chd`, 1-Tap StikJIT) | 🛠 CI Ready |
| **Nintendo DS (NDS)** | Native **`melonDS`** (no-JIT `arm64-apple-ios`, `.nds`, touch lower screen + dual-screen layout) | ✅ Linked |
| **Game Boy Advance / Color / GB** | Native **`mGBA`** (`arm64-apple-ios`, `.gba`/`.gbc`/`.gb`) | ✅ Linked |
| **Super Nintendo (SNES)** | Native **`Snes9x`** (`arm64-apple-ios`, `.sfc`/`.smc`) | ✅ Linked |
| **Nintendo (NES)** | Native **`FCEUmm`** (`arm64-apple-ios`, `.nes`) | ✅ Linked |
| **Sega Genesis / Mega Drive** | Native **`Genesis Plus GX`** (`arm64-apple-ios`, `.md`/`.gen`/`.smd`/`.sms`/`.gg`) | ✅ Linked |
| **RPG Maker XP / VX / VX Ace** | Native **`mkxp-z`** (`MRI Ruby 3.3` + `OpenAL Soft` + `SDL2` + `FluidSynth` + `Theora`) | ✅ Linked |
| **RPG Maker 2000 / 2003** | Native **`EasyRPG Player`** (`inih` + `liblcf` `arm64-apple-ios`) | ✅ Linked |
| **Ren'Py 8** | Native **`Python.framework`** (CPython `3.13.1`) + `pygame_sdl2` + `librenpy_core` | ✅ Linked |
| **RPG Maker MZ / MV** | `WKWebView` + `LocalGameServer` + `stb_vorbis` (encrypted `.rpgmvp`/`.rpgmvo`/`.rpgmvm` + `.ogg`) | ✅ Ready |
| **HTML5 & Flash (`.swf`)** | Local HTTP server + offline bundled **Ruffle** WebAssembly | ✅ Ready |

---

## Highlights

- **14+ Hardware & Glass Controller Skins** (`GameCube Indigo`, `Wii Classic`, `PS2 DualShock 2`, `Dreamcast Pearl`, `N64 Charcoal`, `PSP Piano Black`, `PS1 DualShock`, `GBA Indigo`, `SNES Lavender`, `NDS Onyx`, plus glass skins)
- **Core Options, Live Rewind, Cheats & Real Rumble** — tweak internal resolution/widescreen live, hold-to-rewind, GameShark/Action Replay/CWCheat codes, and `CoreHaptics` vibration
- **AirPlay / HDMI TV Console Mode & Auto-Save/Resume** — render full-screen on TV while using your iPhone as a controller, with automatic save-on-exit & visual slot thumbnails
- **BIOS Manager, Full `.zip` Backup/Restore, iCloud Sync & RetroAchievements** — manage optional BIOS files, sync saves, and connect RetroAchievements
- **Universal D-Pad / Analog Stick Toggle** + **`L1 / R1 / L2 / R2`** + **Automatic Per-Game Key Detection** + Bluetooth/MFi `GCController` support
- **Shareable `.json` Controller Profiles** — export & import button layouts with the Discord community
- **Custom Game Collections & Adventurer Card Badges** — organize into folders (*Horror RPGs*, *Visual Novels*, *GBA Classics*) & unlock milestones
- **Built-In RPG Maker MV/MZ Cheat Tool** — Visual Item/Weapon/Armor giver, per-game favorite cheats, Full Heal, Lv 99, TP Max, No-Clip, God Mode, Gold & Switch/Variable editors
- **Quick Save/Load, Auto-Backups & CRT Scanlines** — timestamped `.zip` save backups + true horizontal scanlines & pixel scaling
- **One-Tap Diagnostic Report** — share exact plugin/404/mapping logs straight to Discord for fast fixes

---

## Install (Sideload)

1. **AltStore / SideStore (Recommended — 1-Tap Updates):**
   Add this source URL inside **Browse → Sources → `+`**:
   ```
   https://raw.githubusercontent.com/5phnix/PocketRealm/main/apps.json
   ```
2. **Manual IPA:** Download **`ZRpgPlay-unsigned.ipa`** from the [latest GitHub Release](https://github.com/5phnix/PocketRealm/releases/latest) and install with **Sideloadly**, **AltStore**, **SideStore**, or **TrollStore**.
3. Open **PocketRealm → Import** and add your legally owned game `.zip`, `.swf`, ROM/disc image, or folder.
4. Saves, backups & optional PS1 BIOS live under **Files → On My iPhone → PocketRealm → Saves / Backups / BIOS**.

---

## Community & Support

- **Discord:** https://discord.gg/BgtqebFu7q
- **Ko-fi (Support & Early Access):** https://ko-fi.com/5phnix
- **Compatibility List:** [COMPATIBILITY.md](COMPATIBILITY.md)
- **Supporter Tiers:** [SUPPORT.md](SUPPORT.md)
- **Open Source Licenses:** Inside **PocketRealm → Settings → About → Open Source Licenses**.

Built with ❤️ by **5phnix**.
