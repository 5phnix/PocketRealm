# PocketRealm (iOS)

> A sleek, Liquid Glass multi-engine RPG & visual novel runner for iPhone & iPad — formerly **ZRpg Play**.

[![Release](https://img.shields.io/github/v/release/5phnix/PocketRealm?color=38bdf8&style=flat-square)](https://github.com/5phnix/PocketRealm/releases/latest)
[![Platform](https://img.shields.io/badge/platform-iOS%2016%2B%20(arm64)-6366f1?style=flat-square)](https://github.com/5phnix/PocketRealm)
[![Discord](https://img.shields.io/badge/Discord-Join%20Community-5865F2?style=flat-square&logo=discord&logoColor=white)](https://discord.gg/BgtqebFu7q)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-Support%20PocketRealm-FF5E5B?style=flat-square&logo=ko-fi&logoColor=white)](https://ko-fi.com/5phnix)

---

## Supported Engines

| Engine | Runtime | Status |
|---|---|---|
| **RPG Maker MZ / MV** | `WKWebView` + `LocalGameServer` + `stb_vorbis` (`.ogg`/`.rpgmvo`/`.rpgmvm` decryption) | ✅ Ready |
| **RPG Maker XP / VX / VX Ace** | Native **`mkxp-z`** (`MRI Ruby 3.3` + `OpenAL Soft` + `SDL2` + `FluidSynth` + `Theora`) | ✅ Linked |
| **Ren'Py 8** | Native **`Python.framework`** (PEP 730 CPython `3.13.1`) + `pygame_sdl2` + `librenpy_core` | ✅ Linked |
| **HTML5 Games** | `WKWebView` + local HTTP server | ✅ Ready |
| **Flash (`.swf`)** | Offline bundled **Ruffle** WebAssembly (`0.8.0`) | ✅ Ready |

---

## Highlights

- **9 Customizable Controller Layouts** — `Crystal Edge` (`Arc Halo`), `Dual Pill Pro`, `Neon Frame`, `Handheld Wings`, `Zen Glass`, `Glass Float`, `JoiPlay Pad`, `Docked Deck`, and `Touch Only`
- **Universal D-Pad / Analog Stick Toggle** — works inside *every* layout, globally or per game
- **Live Layout Preview** inside **Controllers** + drag-to-reposition + custom key mapping + Bluetooth/MFi `GCController` support
- **Liquid Glass UI & Animations** — animated launch splash, sliding floating dock pill, tactile spring presses, Dark/Light mode, 5 accent themes
- **Built-In RPG Maker MV/MZ Cheat Tool** — Visual Item/Weapon/Armor giver, favorite JS cheats with search, Full Heal, Lv 99, TP Max, All Switches ON, No-Clip, God Mode, Gold & Switch/Variable editors
- **Screenshot Gallery** — snapshots saved inside `PocketRealm/Screenshots/` with one-tap share & delete
- **Easy Game Importing** — Files app `.zip`, unzipped `Games/` folder auto-scan, Wi-Fi browser upload, and direct `.zip` URL import
- **Save Backups** — one-tap `.zip` export & restore so you never lose progress when re-signing

---

## Install (Sideload)

1. **AltStore / SideStore (One-Tap Updates):** Add this source URL:
   ```
   https://raw.githubusercontent.com/5phnix/PocketRealm/main/apps.json
   ```
2. **Manual IPA:** Download **`ZRpgPlay-unsigned.ipa`** from the [latest GitHub Release](https://github.com/5phnix/PocketRealm/releases/latest) and install with **Sideloadly**, **AltStore**, **SideStore**, or **TrollStore**.
3. Open **PocketRealm → Import** and add your legally owned game `.zip`, `.swf`, ROM, or folder.
4. Saves & backups live under **Files → On My iPhone → PocketRealm → Saves / Backups**.

---

## Community & Support

- **Ko-fi (Support & Early Access):** https://ko-fi.com/5phnix
- **Discord:** https://discord.gg/BgtqebFu7q
- **Compatibility List:** [COMPATIBILITY.md](COMPATIBILITY.md)
- **Supporter Tiers:** [SUPPORT.md](SUPPORT.md)
- **Open Source Licenses:** Listed inside **PocketRealm → Settings → About → Open Source Licenses**.

Built with ❤️ by **5phnix**.
