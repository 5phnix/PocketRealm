#ifndef LibretroBridge_h
#define LibretroBridge_h

#ifdef __cplusplus
extern "C" {
#endif

#include <stdint.h>

/// Loads a libretro ROM (GBA / GBC / GB / SNES / NES / PS1 / NDS / GC / N64 / PSP / DC) using the linked core.
/// Returns 0 on clean exit, non-zero if not linked or ROM load failed.
int zrpg_libretro_run_rom(const char *romPath, const char *saveFolderPath, const char *coreHint);

/// Stops the running libretro emulation loop and releases AVAudioEngine.
void zrpg_libretro_stop(void);

/// Forwards a virtual gamepad or GCController button event to the active libretro core (port 0 = P1).
void zrpg_libretro_send_button(int down, const char *code);
void zrpg_libretro_send_button_port(int port, int down, const char *code);

/// Updates a libretro analog stick axis pair (index 0 = left, 1 = right/C-stick, x/y in -32767..32767).
void zrpg_libretro_set_analog(int index, int x, int y);
void zrpg_libretro_set_analog_port(int port, int index, int x, int y);

/// Pauses/resumes or steps one single frame on the active libretro core.
void zrpg_libretro_set_paused(int paused);
void zrpg_libretro_step_frame(void);

/// Sets audio output gain (0.0..2.0, default 1.0).
void zrpg_libretro_set_volume(float gain);

/// Updates normalized pointer/touch coordinates (x/y in -32767..32767) for NDS bottom screen / lightgun.
void zrpg_libretro_set_pointer(int down, int x, int y);

/// Registers the CAMetalLayer (or CALayer fallback) host that receives rendered libretro video frames.
void zrpg_libretro_set_video_layer(void *caLayerPtr);

/// Sets GPU shader mode: 0 = Crisp Nearest, 1 = Smooth, 2 = CRT Scanlines, 3 = LCD Grid.
void zrpg_libretro_set_shader_mode(unsigned mode);

/// Sets emulation speed multiplier (1.0 = normal, 2.0/3.0/4.0 = fast-forward).
void zrpg_libretro_set_speed(double multiplier);

/// Enables or disables live rewind (pops recent serialized states from the ring buffer).
void zrpg_libretro_set_rewinding(int active);

/// Queues a cheat code on the emulation thread.
void zrpg_libretro_set_cheat(unsigned index, int enabled, const char *code);

/// Clears all active cheats on the emulation thread.
void zrpg_libretro_reset_cheats(void);

/// Returns a UTF-8 JSON array of core options exposed by the active core:
/// `[{"key":..., "desc":..., "value":..., "values":[...]}]`.
const char *zrpg_libretro_get_options_json(void);

/// Updates a core option value and flags `GET_VARIABLE_UPDATE`.
void zrpg_libretro_set_option(const char *key, const char *value);

/// Sets internal 3D resolution scale (1 = 1x Native, 2 = 2x HD, 3 = 3x FHD, 4 = 4x 4K) across cores.
void zrpg_libretro_set_resolution_scale(int scale);

typedef void (*zrpg_rumble_callback_t)(int port, int effect, uint16_t strength);

/// Registers a callback invoked when the active core triggers controller/device rumble.
void zrpg_libretro_set_rumble_callback(zrpg_rumble_callback_t cb);

typedef void (*zrpg_ra_unlock_callback_t)(const char *title, const char *desc, unsigned points);

/// Configures RetroAchievements runtime credentials & unlock banner callback.
void zrpg_libretro_set_ra_credentials(const char *username, const char *apiToken);
void zrpg_libretro_set_ra_callback(zrpg_ra_unlock_callback_t cb);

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
