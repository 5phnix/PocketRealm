# PocketRealm (iOS)

Formerly **ZRpg Play**. Join our Discord community: https://discord.gg/BgtqebFu7q

A JoiPlay-inspired **RPG Maker MV / MZ & HTML5** game runner for iOS with a **Liquid Glass** UI, **full Portrait & Landscape rotation**, and **live customizable controls**.

## Features
- **Liquid Glass UI (Concept 2)**: Deep obsidian canvas with dynamic ambient hero tint, featured hero card, horizontal **Recently Played** shelf, and floating frosted-glass pill tab bar (`Library` / `Saves` / `Settings`).
- **Rotation Support**: Play in **Portrait**, **Landscape Left**, or **Landscape Right** — switch between `Auto Rotate`, `Portrait`, and `Landscape` right inside Settings or the in-game Pause menu (`⏸`).
- **Customizable Controls**:
  - **Control Styles**: `Glass Float` (translucent overlay), `Docked Deck` (solid gamepad below game in portrait / side edges in landscape), or `Touch Only`.
  - **Directional Input**: Switch between tactile **D-Pad** and **Analog Stick**.
  - **Live Drag Editor**: Pause any game → tap **Move Controls** → drag D-Pad and A/B buttons anywhere. **Portrait and Landscape positions are saved separately.**
  - **Adjustments**: Opacity slider (`20%–100%`), Size slider (`0.7x–1.4x`), Haptic Feedback toggle, Extra Keys (`MENU` / `SHIFT` / `F5`).
- **Local HTTP Server + NW.js Shim**:
  - Built-in `Network.framework` server serving games on `http://127.0.0.1:<port>/` with range-request support and automatic `.ogg → .m4a` fallback for iOS WebKit.
  - Synchronous `fs` / `path` bridge (`/__fs/*`) so RPG Maker MV/MZ plugins work without crashing.
- **Game & Save Management**: Import `.zip` archives directly from the iOS Files app (`ZIPFoundation`). Saves are stored under **Files → On My iPhone → ZRpg Play → Saves**.

## How to Build the `.ipa`

Since iOS apps require Xcode on macOS to compile, you have two easy options:

### Option 1: Build Automatically via GitHub Actions (No Mac Needed)
1. Upload this entire `D:\ZRpg play` folder to a GitHub repository.
2. Go to the **Actions** tab → run **Build ZRpg Play IPA**.
3. Download the `ZRpgPlay-unsigned.ipa` artifact.
4. Sideload it to your iPhone using **AltStore**, **SideStore**, or **TrollStore**.

### Option 2: Build Locally on macOS
1. Install [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
2. In this folder, run:
   ```bash
   xcodegen generate
   open ZRpgPlay.xcodeproj
   ```
3. Select your signing team and iPhone in Xcode, then press **Run**.

## Adding Games
1. Zip an RPG Maker MZ, RPG Maker MV (containing `www/index.html`), or HTML5 game folder.
2. Open **ZRpg Play** → tap **`+`** → pick the `.zip` file.
3. Tap **Play**. Rotate your phone anytime or tap the top-right **`⏸`** pill to customize controls.

> **Note:** This project does not compile on Windows directly because Apple requires Xcode/iOS SDK on macOS.
