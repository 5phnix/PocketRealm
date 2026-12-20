# Native Engine Scaffolds (Phase 2 — True JoiPlay Parity)

These folders hold the iOS cross-compile scaffolds for adding native non-HTML5 engines to **ZRpg Play**:

## 1. RPG Maker XP / VX / VX Ace (`mkxp-z-ios/`)
- Uses **mkxp-z** (C++ / SDL2 / OpenAL / PhysFS / MRI Ruby 3.x — **no JIT required** on iOS).
- Files included:
  - `meson-ios-arm64.ini` — Meson cross-file targeting `arm64-apple-ios` (iOS 16+).
  - `win32api_shim.rb` — Stubs common Windows-only `Win32API` DLL calls (`GetAsyncKeyState`, `MessageBox`, etc.).
- Required static deps built into `/opt/ios-deps` on macOS:
  `SDL2`, `SDL2_image`, `SDL2_ttf`, `SDL2_sound` (or OpenAL), `physfs`, `pixman`, `freetype`, `zlib`, `libogg`, `libvorbis`, `libpng`, `libjpeg-turbo`, `openssl`, and `libruby-static.a` (MRI Ruby 3.x built with `--with-static-linked-ext --disable-shared`).

## 2. Ren'Py Visual Novels (Planned)
- Embed **Ren'Py 8** (`CPython 3` + `pygame_sdl2` + `SDL2` — **no JIT required** on iOS).
- Point Ren'Py's `basedir` dynamically to the selected game folder inside `Documents/Games/<game>/`.
- Limitation: Windows-only compiled `.pyd` / `.dll` Python extensions cannot run natively on ARM64 iOS.
