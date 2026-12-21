# PocketRealm Game Compatibility List

Help grow this list! Run any game in **PocketRealm**, open **Pause → Debug Log → Report**, and share your report on Discord: https://discord.gg/BgtqebFu7q

| Status | Meaning |
| --- | --- |
| ✅ Playable | Launches, audio & controls work cleanly |
| 🟡 Minor Issues | Playable with small glitches (missing optional SFX, visual quirks) |
| ❌ Broken | Crashes or fails to start |

## Supported Engines

| Engine | Backend | Status in v2.7.0 |
| --- | --- | --- |
| RPG Maker MZ | WKWebView + `LocalGameServer` + `stb_vorbis` | ✅ Ready |
| RPG Maker MV (incl. encrypted) | WKWebView + XOR decrypter + `LocalGameServer` | ✅ Ready |
| RPG Maker XP / VX / VX Ace | Native `mkxp-z` (`arm64-apple-ios`) | ✅ Linked in IPA |
| Ren'Py 8 | Native `CPython 3.13` + `pygame_sdl2` | ✅ Linked in IPA |
| HTML5 Web | WKWebView | ✅ Ready |
| Flash (`.swf`) | Offline Ruffle WASM | ✅ Ready |
| RPG Maker 2000 / 2003 | EasyRPG Player (`liblcf`) | 🚧 CI build in progress |
| GBA / GBC / GB / SNES / NES / PS1 | libretro (`mGBA` first) | 🚧 CI build in progress |

## Tested Games

| Game | Engine | Status | Notes |
| --- | --- | --- | --- |
| *Married in Red* | RPG Maker MV | 🟡 Minor Issues | Playable; share v2.7.0 report if any missing `.m4a`/plugin SFX appear |
| *Submit your test!* | Any | — | Post your **Diagnostic Report** in Discord |
