#ifndef LibretroBridge_h
#define LibretroBridge_h

#ifdef __cplusplus
extern "C" {
#endif

/// Loads a libretro ROM (GBA / GBC / GB / SNES / NES / PS1 / NDS) using the linked core.
/// Returns 0 on clean exit, non-zero if not linked or ROM load failed.
int zrpg_libretro_run_rom(const char *romPath, const char *saveFolderPath, const char *coreHint);

/// Stops the running libretro emulation loop and releases AVAudioEngine.
void zrpg_libretro_stop(void);

/// Forwards a virtual gamepad or GCController button event to the active libretro core.
void zrpg_libretro_send_button(int down, const char *code);

/// Updates a libretro analog stick axis pair (index 0 = left, 1 = right/C-stick, x/y in -32767..32767).
void zrpg_libretro_set_analog(int index, int x, int y);

/// Registers the CAMetalLayer (or CALayer fallback) host that receives rendered libretro video frames.
void zrpg_libretro_set_video_layer(void *caLayerPtr);

/// Sets GPU shader mode: 0 = Crisp Nearest, 1 = Smooth, 2 = CRT Scanlines, 3 = LCD Grid.
void zrpg_libretro_set_shader_mode(unsigned mode);

/// Sets emulation speed multiplier (1.0 = normal, 2.0/3.0/4.0 = fast-forward).
void zrpg_libretro_set_speed(double multiplier);

/// Queues a Quick Save state into `slot` (1..4) on the emulation thread.
int zrpg_libretro_save_state(int slot);

/// Queues a Quick Load state from `slot` (1..4) on the emulation thread.
int zrpg_libretro_load_state(int slot);

/// Queues a soft reset on the emulation thread.
void zrpg_libretro_reset(void);

#ifdef __cplusplus
}
#endif

#endif /* LibretroBridge_h */
