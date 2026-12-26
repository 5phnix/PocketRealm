# Changelog — ZRpg Play (iOS)

All notable changes to **ZRpg Play / PocketRealm** are documented in this file.

## v3.2.0 (2026-12-26)
- **New Linked Console Engines**: **GameCube & Wii** (`Dolphin`, `.rvz`/`.gcm`/`.wbfs` + CoreMotion tilt/shake), **PS2** (`Play!`), **N64** (`Mupen64Plus-Next`), **PSP** (`PPSSPP`), and **Sega Saturn** (`Yabause`), plus **1-Tap StikJIT / StikDebug** support.
- **In-Game Quality & Resolution**: **1x / 2x HD / 3x FHD / 4x 4K** Internal Resolution picker, Retina `CAMetalLayer` drawable scaling, **Sharp Bilinear**, **CRT Vignette**, **LCD Grid**, **HD xBR**, and **DMG Green** Metal shaders, plus **Aspect Ratio** (`Fit` / `Fill` / `4:3` / `16:9` / `Integer`) and **Audio Volume (`0%–200%`)**.
- **Gameplay & Controls**: **Core Options UI**, **Hold-to-Rewind**, **Frame Step**, **10 Save Slots** with PNG thumbnails, **Auto-Save & 1-Tap Resume**, **Libretro Cheats** + online `libretro-database` fetcher, **CoreHaptics Rumble**, **AirPlay / HDMI TV Console Mode**, **Wi-Fi Netplay (2P)**, **Physical Controller Button Remapper**, **Button Size** & **Deadzone/Sensitivity** sliders, and **14+ Hardware Skins**.
- **Library & Cloud**: **BIOS Manager**, **Full `.zip` Backup/Restore**, **Per-Game `.srm`/`.sav` Import/Export**, **Multi-Disc `.m3u` Builder**, **2-Way WebDAV Sync**, **iCloud / Mirror Sync**, **Scan Folder** ROM & boxart auto-detection, **Grid/List** view toggle, and **Orphan Save Cleaner**.

## v3.1.0 (2026-12-22)
- **Built-In `Discover` Tab** (`DiscoverView.swift` + live `games-catalog.json`): Browse 100% legal free indie RPGs, horror games & VNs with search, genre filters, official creator links, and 1-tap `.zip` install support.
- **Hardware `CAMetalLayer` GPU Shader Renderer** (`LibretroMetalRenderer.mm`): Reusable `MTLTexture` + inline MSL shaders (`Crisp`, `Smooth`, `CRT Scanlines`, `LCD Grid`) + lock-free **`AVAudioSourceNode` ring-buffer audio** for zero-crackle PS1 sound.
- **Multi-Core Prep & `EasyRPG` RTP Folder**: Added `CoreRegistry.h`, `prefix_core_symbols.sh`, `build-snes-nes-ios.yml` (`Snes9x` + `FCEUmm`), and auto-created `Documents/RTP/` folder.
- **Real iPhone Safe-Area & Cover Fixes**: Pinned **Import**, **Settings**, and **Saves** headers safely below the Dynamic Island; fixed Library 1:1 cover cropping; added fullscreen screenshot viewer & live Bluetooth controller battery %.
- **Save State Slots (`1 / 2 / 3`), PS1 Disc Switcher (`.m3u`), & In-App Update Checker**: Pick save slots in the Pause Menu, switch multi-disc PS1 games (e.g. *Final Fantasy VII*), and get automatic update banners via `UpdateChecker.swift`.
- **Polish Pass**: Dynamic versions in **About** & **Settings**, **Check for Updates** row, **24** OSS licenses, expanded **Quick Keys**, **Ko-fi** button in **About**, **Detected Controls** + PS1 BIOS tips in **Game Details**, **Theme** swatch labels, and **Saves** file sizes/dates.

## v3.0.0 (2026-12-22)
- **PlayStation 1 (PSX) Engine Live (`PCSX-ReARMed`, no-JIT `arm64-apple-ios`)**:
  - Cross-compiled `libpcsx_rearmed_ios.a` (1.8 MB, `HAVE_DYNAREC=0`, `DRC_DISABLE`, `GPU_NEON`, `libchdr` for `.chd`, `LzmaDecOpt.S`, `zstd`) — runs on standard sideloaded iPhones with zero JIT required.
  - Statically linked into the device IPA via `-force_load libpcsx_rearmed_ios.a` (`ZRPG_HAS_LIBRETRO=1`) alongside **`mkxp-z`** and **`Ren'Py 8`**.
  - Added `extern "C"` C ABI bindings, `CGImage` → `CALayer` nearest-neighbor video rendering, `AVAudioEngine` stereo PCM audio playback, and **`Launch Game (PS1)`**.
- **Final Fantasy VII & Multi-Disc Ready**:
  - Dedicated **`.psx`** engine category (`Dual Pill Pro` default skin) supporting `.chd`, `.pbp`, `.m3u` multi-disc playlists, `.cue`, `.bin`, and `.iso`.
  - Auto-created **`Files → On My iPhone → PocketRealm → BIOS/`** folder for optional `scph5501.bin` / `scph1001.bin`.
  - Added **`L2` / `R2`** shoulder button slots to `GamepadSlot` and the PS1 button profile.

## v2.8.0 (2026-12-21)
- **Settings UI Polish & `Assign Skin` Screen**:
  - Updated **Adventurer Card** with gold vertical stat bars & unlockable **Milestones & Badges** (*First Quest*, *Collector 5+*, *Multi-Engine*, *Curator*, *1h+ Played*).
  - Added colorful small icon logos on every **Settings** row + compact **`🌙 / ☀️ / ◐`** Appearance pill toggle.
  - Added **`Assign Skin`** screen (`AssignSkinView.swift`) with per-engine dropdown switcher, Portrait/Landscape tabs, 2-column skin preview grid, and **`.json` skin importer**.
- **Custom Game Collections**: Create/delete folders (`Horror RPGs`, `Visual Novels`, `GBA Classics`, `+ New Folder`), filter by folder, and assign games via long-press context menu.
- **Per-Game Speed & Mute Memory + Direct Retro ROM Import + Shareable Mapping Profiles**: Saves `preferredSpeed` / `startMuted`, imports `.gba`/`.gbc`/`.gb`/`.sfc`/`.smc`/`.nes`/`.nds`/`.iso`/`.cue`/`.chd`, and exports/imports `.json` button configs.
- **`mGBA` libretro Frontend + Linking Fix**: Wired `CGImage` → `CALayer` nearest-neighbor video + `AVAudioEngine` stereo PCM audio in `LibretroBridge.mm` and fixed `libmgba-static.a` linking in `build-ipa.yml`.
- **Discord Welcome Pop-Up**: Optional on-launch pop-up with **`Join Discord Server`**, **`Maybe Later`**, and **`Don't Show Again`**.
- **Monetization & Community Setup**: Live **Ko-fi** link (`https://ko-fi.com/5phnix`), **GitHub Sponsors** (`FUNDING.yml`), **AltStore / SideStore** feeds (`apps.json` & `apps-beta.json`), `COMPATIBILITY.md`, and `SUPPORT.md`.

## v2.7.0 (2026-12-21)
- **EasyRPG Player (RPG Maker 2000 / 2003) Scaffolding**:
  - Added `.rpgMaker2k` engine detection (`RPG_RT.ldb` / `RPG_RT.lmt`), `KeyMappingDetector` profile, `engines/easyrpg-ios/EasyRPGBridge.h` & `.mm`, and `.github/workflows/build-easyrpg-ios.yml` (`liblcf` ARM64 cross-compile).
- **Retro Consoles (libretro) Scaffolding**:
  - Added `.retro` engine detection (`.gba`, `.gbc`, `.gb`, `.sfc`, `.smc`, `.nes`, `.nds`, `.iso`, `.cue`, `.chd`), `KeyMappingDetector` console profile, `engines/libretro-ios/LibretroBridge.h` & `.mm`, and `.github/workflows/build-libretro-ios.yml` (`mGBA` ARM64 static core).
- **Export Diagnostic Report (Debug Log)**:
  - Replaced plain log copy with one-tap **Report** copy + **Share Sheet** button containing app version, iOS/device info, game engine, layout, detected key profile, active bindings, and recent error/404 logs (ready to send on Discord).
- **Interactive iPhone Smoke-Test Guide** (`SmokeTestGuideView.swift`):
  - Built-in persistent checklist under **Settings → About → iPhone Smoke-Test Guide** to verify encrypted MV/MZ, auto-mapped keys, layouts, Quick Save/Load, auto-backups, `mkxp-z`, `Ren'Py 8`, and Diagnostic Reports.

## v2.6.0 (2026-12-21)
- **Quick Save & Quick Load (Pause Menu)**: One-tap **Quick Save** & **Quick Load** (Slot 1) for RPG Maker MV / MZ web games with toast feedback.
- **Auto-Backup Saves on Exit**: Automatically writes timestamped `.zip` backups into `Documents/PocketRealm/Backups/<game>/` (keeps newest 5 per game); toggleable in **Settings → General**.
- **Custom Cover Picker & Game Renaming**: Pick any photo from Photos via `PhotosPicker` or rename any game right inside `GameDetailsSheet`.
- **Action Button Labels (`OK / ESC / RUN / SKIP`)**: Added `showActionLabels` toggle in the Pause Menu and wired `displayLabel(showActionNames:)` across all controller layouts.
- **True CRT Scanlines & Retro Pixel Scaling**: Upgraded `ScreenFilter` with real horizontal CRT scanlines (`Canvas`) and injected CSS `image-rendering: pixelated` / `contrast` / `saturate` into `WKWebView`.
- **Per-Game Favorite Cheats**: Scoped saved JS cheats by `gameId` with a **`This Game` / `All Games`** switcher (backward-compatible with existing global favorites).

## v2.5.1 (2026-12-21)
- **Fixed Default RPG Maker Key Mapping**: Corrected `rpgMakerPreset` so **A = `ENTER`**, **B = `ESCAPE`**, **X = `SHIFT`**, **Y = `CTRL`**, **L1 = `PAGE_UP`**, **R1 = `PAGE_DOWN`**, **START = `SPACE`**, **SELECT = `F5`** (previously `A` was `CTRL` and `B` was `SHIFT`, which didn't work in menus or dialogue).
- **Automatic Per-Game Key Mapping Detection (`KeyMappingDetector.swift`)**:
  - **RPG Maker MV/MZ**: Reads `js/plugins.js` and scans enabled plugins for `Input.keyMapper[keyCode] = 'action'` overrides, action/ABS plugins, and VN plugins.
  - **RPG Maker XP / VX / VX Ace**: Automatically detects RGSS1 (`Z/X/A/S/Q/W`) vs RGSS2/3 (`Enter/Esc/Shift/Q/W`).
  - **Ren'Py 8**: Automatically applies Visual Novel advance/skip/rollback bindings.
  - **HTML5 / Flash**: Scans `index.html` for WASD/action key listeners.
  - Added cached per-game profile detection, launch toast (`Keys: …`), Pause Menu **`Auto-Detect Game Keys`** toggle, and an **`Auto-Detect`** button inside **Gamepad Mapping**.

## v2.5.0 (2026-12-21)
- **Wired `GameDetailsSheet` & Favorites in `LibraryView`**: Long-press any card for **Game Details & Gallery** or **Favorite/Unfavorite**; gold star badge on favorited cards, Favorites pinned to top, and a **`★ Favorites`** filter pill.
- **Library Empty-State Quick Start + Discord Help**: 3-step import guide & direct Discord button right in the empty state.
- **Wired Direct Touch Forwarding (`DragGesture`)**: Native `mkxp-z` and `Ren'Py 8` screens now forward normalized touch coordinates directly to `SDL_FINGER*` events.
- **Backup All Saves & Screenshots (`.zip`)**: One-tap full backup & share sheet in **Settings → About**.
- **Decrypted Asset Disk Cache (`PocketRealmDecryptCache`)**: Caches decrypted `.rpgmvp` / `.rpgmvo` / `.rpgmvm` assets for much faster repeat game launches.
- **Haptic Strength Picker**: Added `Light / Medium / Heavy` selector inside **Controllers**.
- **Privacy Policy & Support Tip Jar**: Added [PrivacyPolicyView.swift](ZRpgPlay/Sources/Views/PrivacyPolicyView.swift) and [TipJarView.swift](ZRpgPlay/Sources/Views/TipJarView.swift) under **Settings → About**.

## v2.4.0 (2026-12-21)
- **Direct Touch Forwarding for Native Engines**: Added `zrpg_mkxpz_send_touch` & `zrpg_renpy_send_touch` (`SDL_FINGER*`) in `MKXPZBridge.mm` & `RenPyBridge.mm`.
- **Live Controller Layout Preview Card** (`LayoutPreviewCard.swift`): Miniature live visual preview of all 9 layouts right inside **Controllers** (updates instantly with D-Pad / Analog Stick & accent theme).
- **Favorites, `GameDetailsSheet`, & `mkxp.json` Quick Editor**: Star favorite games, open detailed game info + Screenshot Gallery, and tweak `smoothScaling` / `frameSkip` / `30/60 FPS` per XP/VX/VXA game.
- **Screen Filter Toggle**: Added `Off / Crisp / Smooth / CRT` screen filter inside the in-game **Pause Menu**.
- **Polished `README.md`**: Added release/platform/Discord badges, supported engines table, highlights, and install guide.

## v2.3.0 (2026-12-21)
- **Native Ren'Py 8 Visual Novel Engine Linked (`ZRPG_HAS_RENPY=1`)**:
  - Cross-compiled official PEP 730 **`Python.framework` (CPython `3.13.1`)**, **`libpygame_sdl2_core.a` (25/28 modules incl. `surface.c`)**, and **`librenpy_core.a`** (`renpysound_core.c`, `core.c`, `ttgsubtable.c`, `ftsupport.c`, `IMG_savepng.c`) for `arm64-apple-ios`.
  - Embedded `Python.framework` inside `ZRpgPlay.app/Frameworks/` and wired `RenPyBridge.mm` + `Launch Game (Ren'Py 8)` + `SDL_PushEvent` key forwarding (pairs automatically with **`Zen Glass`** layout!).

## v2.2.1 (2026-12-21)
- **Fixed `Error: Header is wrong @ rpg_core.js:9230` on encrypted RPG Maker MV games**:
  - When a missing `.rpgmvm` / `.rpgmvo` / `.rpgmvp` file is requested, `LocalGameServer` now resolves sibling `.rpgmvo` audio (decrypting & transcoding via `stb_vorbis`) and wraps fallback/transcoded bytes with the valid 16-byte RPGMV header + XOR key so `Decrypter.decryptArrayBuffer()` never throws.
- **Fixed Controller Layout Picker Staying Stuck on `Crystal Edge`**:
  - Picking any layout chip in **Controllers** or the in-game **Pause Menu** now disables `autoLayoutByEngine` automatically so your chosen layout switches immediately and sticks.

## v2.2.0 (2026-12-20)
- **Auto Layout Per Engine**: Automatically selects the best layout (`Zen Glass` for Ren'Py, `Crystal Edge` for RPG Maker MV/MZ/XP, `Glass Float` for Flash/HTML5) when a game doesn't have custom settings (toggleable in Pause Menu).
- **Auto-Generated `mkxp.json` for RPG Maker XP / VX / VX Ace**: `NativeEngineBridge.ensureMKXPConfig` writes an iPhone-tuned `mkxp.json` (`rgssVersion`, `fixedAspectRatio`, `smoothScaling`, `vsync`, `fixedFramerate: 60`) before launching `mkxp-z`.
- **Screenshot Gallery** (`ScreenshotGalleryView.swift`): Snapshots are saved to `Documents/PocketRealm/Screenshots/<game>/` as well as Photos — browse, share, and delete them right from the Pause Menu.
- **Cheat Tool Polish**: Added search bar for Saved Favorite Cheats, tactile press animations, **`TP Max`**, and **`All Switches ON`** one-tap cheats.

## v2.1.0 (2026-12-20)
- **Full Rebrand to `PocketRealm`**:
  - Renamed app display name (`CFBundleDisplayName` / `DISPLAY_NAME`) and bundle ID (`com.pocketrealm.app`).
  - Replaced **AppIcon.png** with a new 1024×1024 Liquid Glass **PocketRealm** portal-crystal emblem.
  - Updated **AnimatedSplashView**, **LibraryView**, **ImportView**, **SavesView**, **SettingsView**, **AboutView**, **OpenSourceLicensesView**, **WiFiUploadServer**, and **README.md** to **PocketRealm**.
  - Renamed GitHub repository to **`5phnix/PocketRealm`** and added the **Discord Community** link (`https://discord.gg/BgtqebFu7q`) inside **About** and **Settings**.
  - Preserved internal storage keys (`zrpg.*`) so existing imported games, playtime, and saved cheats carry over seamlessly.

## v2.0.0-alpha8 (2026-12-20)
- **Added `About Me & App` Screen** (`AboutView.swift`): Animated glowing app badge, creator profile (`5phnix`), GitHub link, supported engines grid, and quick link to licenses.
- **Added `Open Source Licenses` Screen** (`OpenSourceLicensesView.swift`): Searchable list of all 18 bundled open-source libraries (`mkxp-z`, `Ruby 3.3`, `SDL2`, `OpenAL Soft`, `FluidSynth`, `Ruffle`, `stb_vorbis`, `ZIPFoundation`, and more) with license badges & links.
- **Settings & Import Card Animations**: Applied `TactilePressStyle` across **Settings** rows and the **Import Files** card.

## v2.0.0-alpha7 (2026-12-20)
- **Smooth App Launch & Button Animations**:
  - Added **`AnimatedSplashView`**: Liquid Glass launch reveal with glowing theme aura, spring-in controller badge, expanding pulse ring, wordmark fade-up, and smooth crossfade into the library.
  - Added **`TactilePressStyle` & `GlowPressStyle`** (`MotionStyles.swift`): Springy scale + subtle glow/haptic feedback on buttons, chips, and primary launch CTAs.
  - Upgraded **`RootTabView` floating dock** with `matchedGeometryEffect` so the active gradient pill glides fluidly between **Games**, **Import**, and **Settings** with smooth tab crossfade + vertical rise transitions.

## v2.0.0-alpha6 (2026-12-20)
- **All 9 Controller Layouts Included (Choose Any!)**:
  - **`Crystal Edge`** (`Arc Halo` curved thumb arc + split corner pills)
  - **`Dual Pill Pro`** (tilted 2×2 frosted cluster + split corner pills)
  - **`Neon Frame`** (color-coded diamond rings + single unified top-right pill)
  - **`Handheld Wings`** (Switch/Backbone curved frosted side grip panels)
  - **`Zen Glass`** (ultra-minimal ghost controls for visual novels & horror)
  - Plus **`Glass Float`**, **`JoiPlay Pad`**, **`Docked Deck`**, and **`Touch Only`**.
- **D-Pad / Analog Stick Works in Every Layout**: Every layout uses `directionalControl`, so players can switch between D-Pad and Analog Stick independently inside any style.
- **Scrollable Layout Chip Picker**: Replaced crowded segmented pickers with crisp horizontal chips in both **Controllers** and the in-game **Pause Menu**, and enabled **Move Controls** drag-to-reposition on all floating layouts.

## v2.0.0-alpha5 (2026-12-20)
- **New `Crystal Edge` (`Arc Halo`) Controller Layout**:
  - Split frosted Liquid Glass corner pill toolbars (`Exit / Rotate / Keyboard` left, `Cheats / Map / Speed / Pause` right) keeping the center 4:3 game screen 100% open.
  - Ergonomic curved right-thumb arc with color-coded frosted glass rings (`OK` cyan, `X` coral, `SP` amber, `D` violet) plus `L1 · OK` / `R1 · BACK` pill shoulders and `CTRL / SHIFT / R` micro-pills.
- **`VirtualGamepadView` → SDL2 Event Forwarding**:
  - Added `zrpg_mkxpz_send_key` (`SDL_PushEvent`) in `MKXPZBridge.mm` so D-Pad, Stick, Crystal Edge, JoiPlay Pad, and Bluetooth `GCController` inputs control RPG Maker XP / VX / VX Ace games natively.
- **Ren'Py 8 iOS ARM64 Workflow**: Upgraded `build-renpy-ios.yml` with `zlib`, `libpng`, `freetype`, `SDL2`, `SDL2_image`, `SDL2_ttf`, and official PEP 730 CPython `3.13.1` (`arm64-apple-ios`).

## v2.0.0-alpha4 (2026-12-20)
- **Full `mkxp-z` Native Engine Linked (RPG Maker XP / VX / VX Ace)**:
  - Cross-compiled **`libmkxp-z.a` (40 MB)** and all **19 static `arm64-apple-ios` dependencies** (`MRI Ruby 3.3`, `OpenAL Soft 1.23.1`, `SDL2`, `SDL2_image`, `SDL2_ttf`, `SDL2_sound`, `FluidSynth`, `libtheora`, `theoraplay`, `uchardet`, `pixman`, `freetype`, `PhysFS`, `libvorbis`, `libogg`, `zlib`) in `build-mkxpz-ios.yml`.
  - Renamed `mkxp-z`'s entry point to `mkxpz_main` so it embeds cleanly inside SwiftUI (`@main`) with zero symbol collision.
  - Wired `engines/mkxp-z-ios/MKXPZBridge.mm` + `MKXPZBridge.h` into `ZRpgPlay` (`ZRpgPlay-Bridging-Header.h` + `project.yml`) and linked all static archives + iOS system frameworks into the device IPA (`ZRPG_HAS_MKXPZ=1`).
  - Updated `NativeEngineBridge.swift` and `GamePlayerView.swift` with a live **Launch Game (mkxp-z)** button and status feedback on iPhone builds.

## v2.0.0-alpha3 (2026-12-20)
- **Cheat Tool Upgrade**:
  - **Visual Item / Weapon / Armor Giver**: Load and search live `$dataItems`, `$dataWeapons`, and `$dataArmors` by name, pick quantity (`+1 / +5 / +10 / +99`), and give directly without writing JavaScript.
  - **Saved Favorite Cheats**: Name and pin custom JS cheat buttons to `UserDefaults` so they persist across game sessions for one-tap execution.
- **Expanded `mkxp-z` iOS ARM64 Cross-Compile CI**: Added **`libvorbis`**, **`freetype`**, and **`pixman`** static iOS library builds to `.github/workflows/build-mkxpz-ios.yml`.

## v2.0.0-alpha2 (2026-12-20)
- **Built-In RPG Maker MV/MZ Cheat Tool (`⏸` → `🪄` or JoiPlay Toolbar)**:
  - **Quick Cheats**: Full Heal Party, Level 99, Instant Save Menu, Instant Load Menu.
  - **Toggles**: Walk Through Walls (No-Clip), Disable Random Encounters, God Mode (auto-refill HP/MP).
  - **Gold Editor**: `+1K`, `+10K`, `+100K`, or set any exact amount.
  - **Move Speed**: Normal (`4`), Fast (`5`), Turbo (`6`).
  - **Switches & Variables Editor**: Toggle any Switch ID ON/OFF and set any Variable ID value.
  - **Custom JS Command Runner**: Execute one-line MV/MZ commands right in the sheet with live output.

## v2.0.0-alpha1 (2026-12-20)
- **Native Engine Detection (RPG Maker XP/VX/VX Ace & Ren'Py)**:
  - Added `GameEngine.rpgMakerXP` (`XP`) and `GameEngine.renpy` (`RENPY`) with automatic detection of `Game.ini` / `Data/System.rxdata|rvdata|rvdata2` / `Game.rgss*` and `renpy/` + `game/` folders, plus `Game.ini` title parsing.
  - Added `NativeEngineBridge` launch handler so XP/VX/VXA and Ren'Py games show a clear native-engine status view instead of failing with `index.html not found`.
- **Real `mkxp-z` iOS ARM64 Cross-Compile CI Workflow**: Upgraded `.github/workflows/build-mkxpz-ios.yml` to cross-compile `zlib`, `libogg`, `PhysFS`, and `SDL2` static libraries for `arm64-apple-ios` on `macos-15` and upload `mkxpz-ios-deps-arm64.tar.gz`.
- **Added Ren'Py 8 iOS Workflow Scaffold**: Added `.github/workflows/build-renpy-ios.yml` (`workflow_dispatch`).

## v1.9.0 (2026-12-20)
- **Offline Ruffle Flash Player (`0.8.0`)**: Bundled `ruffle.js` and its WebAssembly binaries directly inside the app and served them from `/__ruffle/` in `LocalGameServer` so Flash (`.swf`) games run **100% offline** with zero internet required.

## v1.8.0 (2026-12-20)
- **Control Mapping Presets**: Added one-tap **`RPG Maker`**, **`Action`**, and **`Visual Novel`** presets at the top of **Gamepad Mapping** (`GamepadMappingView`).
- **Light Mode Card & Text Contrast Polish**: Added adaptive `AppColors` palette across **RootTabView**, **Games (`LibraryView`)**, and **Settings (`SettingsView`)** so Light Mode displays clean white cards, soft borders, and sharp readable typography.

## v1.7.0 (2026-12-20)
- **Added JoiPlay-Style 6-Button + Shoulder Layout (`JoiPlay Pad`)**:
  - New `JoiPlay` control style featuring `L1` (`ENTER`) / `R1` (`ESCAPE`) shoulder buttons, D-Pad/Stick on the left, 6 remappable circular buttons (`BUTTON_X / Y / A / B / START / SELECT`) on the right, and a collapsible **top-center quick toolbar** (`Exit`, `Rotate`, `Keyboard`, `Map Keys`, `Speed`).
- **Added Custom Gamepad Mapping Editor (`GamepadMappingView`)**:
  - Remap any button (`BUTTON_L1`, `R1`, `X`, `Y`, `A`, `B`, `START`, `SELECT`) to any RPG Maker / PC key (`ENTER`, `ESCAPE`, `SPACE`, `Z`, `X`, `C`, `D`, `R`, `Q`, `W`, `E`, `A`, `S`, `SHIFT_LEFT`, `CTRL_LEFT`, `TAB`, `PAGE_UP`, `PAGE_DOWN`, `F5`, `F9`, `F12`).
  - Add/remove buttons, reset to defaults, and live-syncs to **both** on-screen buttons and Bluetooth/MFi `GCController` gamepads.
- **Accessible Everywhere**: Open via **Controllers → Edit Button Mapping**, Pause menu (`⏸` → **Map Keys**), or the JoiPlay top toolbar.

## v1.6.6 (2026-12-20)
- **Added `Copy` Button to Debug Log**: One-tap copy of all captured JS errors and `404` entries straight to the clipboard (with `"Copied!"` confirmation).

## v1.6.5 (2026-12-20)
- **Fixed iOS `.m4a` → `.ogg` Audio Resolution** (fixes silent audio & black-screen preloader hangs in *Married in Red* and other PC RPG Maker MV games):
  - When iOS WebKit requests `.m4a` and only `.ogg` exists on disk, `LocalGameServer` now finds the sibling `.ogg` (case-insensitive) and transcodes it to `.wav` via `stb_vorbis` + disk cache.
  - Added encrypted audio decryption fallback (`.rpgmvo` / `.rpgmvm`).
  - Added minimal silent `.wav` fallback for genuinely missing unused `audio/*` SFX so plugins like `SRD_PreloaderCore` never hang.
  - Added raw-path lookup fallback for filenames containing literal `%` characters (e.g. `$rodywalkingwine5%(5).png`).

## v1.6.4 (2026-12-20)
- **Fixed Black Screen / Server Queue Stalling**: Switched `LocalGameServer`'s `DispatchQueue` to **concurrent** so large `.ogg` audio decodes never block parallel `img/`, `js/`, and `data/` asset loading.
- **Added Live In-Game Debug Log (`⏸` → `Log`)**: Captures JavaScript errors, unhandled rejections, `console.error`, and HTTP `404` missing assets right on screen for instant troubleshooting.

## v1.6.3 (2026-12-20)
- **Fixed `Loading Error: Failed to load: img/layers/*.png`** (fixes *Married in Red* map loading):
  - Added deep case-insensitive path resolution across **every** folder segment (`img/Layers/...` → `img/layers/...`).
  - Added on-the-fly **RPG Maker MV/MZ encrypted PNG decryption** (`.rpgmvp` / `.png_` using `System.json`'s `encryptionKey`).
  - Added a `1×1` transparent PNG fallback for missing optional `img/*.png` layer assets so a single missing file never blocks gameplay.

## v1.6.2 (2026-12-20)
- **Fixed RPG Maker MV `Community_Basic.js` / `YEP_CoreEngine.js` Crash** (fixes *Married in Red* and similar MV games): Upgraded `nw_shim.js` with full Proxy-backed `nw.Window`, `nw.App`, `nw.Screen`, `nw.Shell`, `nw.Menu`, `Buffer`, safe `window.resizeTo/resizeBy/moveTo/moveBy` stubs, and safe fallback stubs for optional desktop modules (e.g. `greenworks`).
- **Improved Error Readability**: Added safe padding and touch scrolling to `#ErrorPrinter` so any future game error message is fully visible.

## v1.6.1 (2026-12-20)
- **Fixed Files / `+` Import Button Not Opening**: Replaced duplicate stacked `.fileImporter` and `.alert` modifiers in `ImportView` with a single unified `ImportPickerMode` `.fileImporter` and `ImportAlertMode` `.alert` (SwiftUI only allows one `.fileImporter` per view hierarchy level).

## v1.6.0 (2026-12-20)
- **Flash (`.swf`) Support via Ruffle WASM**: Added `GameEngine.flash` (`SWF`), direct `.swf` import in the **Import** tab, MIME support in `LocalGameServer`, and auto-generated fullscreen Ruffle player wrapper.
- **Adaptive Appearance Base**: Updated `RootTabView` base canvas and bottom scrim to adapt cleanly to Light and Dark appearance modes.
- **Auto-Release GitHub Workflow**: Pushing any `v*` tag now automatically builds and publishes a GitHub Release with `ZRpgPlay-unsigned.ipa` and `ZRpgPlay-Simulator.zip` attached.
- **`mkxp-z` CI Scaffold**: Added manual `.github/workflows/build-mkxpz-ios.yml` workflow verifying Phase 2 cross-compile files.

## v1.5.0 (2026-12-20)
- **`.ogg → .wav` Disk Cache**: Caches decoded Vorbis `.wav` files in `Caches/ZRpgOggCache/` so looping BGM and repeated SFX play instantly with lower CPU/battery usage.
- **Custom Cover Art Picker**: Long-press any game card → **Change Cover** to pick any image from your iPhone Photos library (`PhotosPicker`).
- **In-Game `1x–4x` Speed, Dialogue `Skip` & Screenshot**: Added `1x / 2x / 3x / 4x` speed cycling, one-tap `Skip` toggle (holds `Control`), and **Screenshot** capture saved straight to Photos (`NSPhotoLibraryAddUsageDescription`).
- **Direct `.zip` URL Import**: Paste any direct `.zip` link in **Import → Import URL** to download and extract straight inside the app.
- **Appearance Toggle**: Switch between **System / Dark / Light** in **Settings**.

## v1.4.0 (2026-12-20)
- **Native `.ogg` Vorbis Audio Decoder**: Integrated public-domain `stb_vorbis.c` + `OggDecoder.c` via Swift/C bridging header so `.ogg`-only RPG Maker MZ audio plays natively on iOS WebKit.
- **Save Backup Restore (`.zip`)**: Added **Restore** button next to **Backup** in **Import → Save Backups**.
- **Engine Filter Pills (`All / MZ / MV / HTML5`)**: Added compact gradient filter pills below the search bar in **Games**.
- **Playtime & Last Played on Game Cards**: Shown under each cover card with a toggle inside the **Theme** sheet.
- **Native Engine Scaffolds (`engines/`)**: Added `mkxp-z` (`meson-ios-arm64.ini`, `win32api_shim.rb`) and Ren'Py architecture notes for future Phase 2 support.

## v1.3.0 (2026-12-20)
- **WiFi Wireless Upload Server**: Toggle **WiFi Upload** in the **Import** tab to open `http://<iphone-ip>:8080` in a PC browser and transfer `.zip` games wirelessly.
- **In-Game Quick Keyboard Drawer**: Added **`⏸` → Keys** overlay (`ESC / TAB / Q / W / F5 / F9 / F12 / CTRL / SHIFT / Z / X / SPACE / ENTER`).
- **Continue Playing Banner & Rename Game**: Quick-resume banner at the top of **Games**, plus long-press → **Rename** on any card.
- **Case-Insensitive Asset Lookup**: Fallback resolver inside `LocalGameServer` for games/mods with mismatched filename casing.
- **Fixed `Games` Tab Icon**: Replaced invalid SF Symbol `rocket.fill` with `gamecontroller.fill` so all 3 tabs render cleanly.

## v1.2.0 (2026-12-20)
- **Fixed Full-Screen `Info.plist` Bug**: Moved `Info.plist` keys into `project.yml` `info.properties` so XcodeGen preserves `UILaunchStoryboardName`, `UISupportedInterfaceOrientations`, `UIFileSharingEnabled`, and `NSAppTransportSecurity` (eliminating top/bottom black letterbox bars).
- **Manic EMU-Style UI Redesign**:
  - Branded dark launch screen (`ZRPG PLAY`).
  - Expanding gradient pill floating dock (`Games` / `Import` / `Settings`).
  - Dedicated **Import** hub, **Theme** customization sheet (`5` color presets, `2–5` games per row, corner radius, hide title/badge, sort), **Controllers** sheet, and **Adventurer Card** in Settings.
- **CI Browser Simulator Build**: Added `build-simulator` job generating `ZRpgPlay-Simulator.zip` for **Appetize.io** testing.

## v1.1.0 (2026-12-19)
- **Real Cover Art Extraction**: Auto-detects `img/titles1/` from `data/System.json` (or `icon/icon.png`) with blurred ambient background.
- **Unzipped Folder Auto-Scan**: Pull-to-refresh or tap `↻` to scan `Files → ZRpg Play → Games`.
- **Save Backup Export (`.zip`)**: One-tap `ShareLink` `.zip` backup.
- **Physical Controller Support**: Bluetooth / MFi / Backbone / Xbox / PlayStation support via `GCController`.
- **Per-Game Settings & In-Game Tools**: Custom per-game controls/orientation, `1x / 2x` speed toggle, Mute toggle, and Auto-Fade idle controls.
- **Search & Playtime Tracking**: Live search bar and playtime tracking.

## v1.0.0 (2026-12-19)
- Initial **ZRpg Play** iOS release (`WKWebView` + `Network.framework` local HTTP server + NW.js/Node sync `fs` bridge + `.zip` importer via `ZIPFoundation`).
- Full **Portrait & Landscape** rotation support with live customizable controls (`Glass Float` / `Docked Deck` / `Touch Only`, `D-Pad` / `Analog Stick`, drag-to-reposition editor, opacity, scale, haptics).
- Liquid Glass 1024×1024 app icon & GitHub Actions macOS `.ipa` workflow.
