#import "LibretroBridge.h"
#import <Foundation/Foundation.h>
#import <stdbool.h>
#import <stdint.h>
#import <string.h>

#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
// Minimal libretro C ABI declarations for static iOS core linking (mGBA / Snes9x / PCSX-ReARMed)
struct retro_game_info {
    const char *path;
    const void *data;
    size_t size;
    const char *meta;
};

typedef bool (*retro_environment_t)(unsigned cmd, void *data);
typedef void (*retro_video_refresh_t)(const void *data, unsigned width, unsigned height, size_t pitch);
typedef void (*retro_audio_sample_t)(int16_t left, int16_t right);
typedef size_t (*retro_audio_sample_batch_t)(const int16_t *data, size_t frames);
typedef void (*retro_input_poll_t)(void);
typedef int16_t (*retro_input_state_t)(unsigned port, unsigned device, unsigned index, unsigned id);

extern void retro_set_environment(retro_environment_t);
extern void retro_set_video_refresh(retro_video_refresh_t);
extern void retro_set_audio_sample(retro_audio_sample_t);
extern void retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void retro_set_input_poll(retro_input_poll_t);
extern void retro_set_input_state(retro_input_state_t);
extern void retro_init(void);
extern void retro_deinit(void);
extern bool retro_load_game(const struct retro_game_info *game);
extern void retro_unload_game(void);
extern void retro_run(void);

static bool g_libretro_running = false;
static int16_t g_joypad_state[16] = {0};
static NSString *g_save_dir = nil;

static bool lr_environment(unsigned cmd, void *data) {
    // RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY (31) | RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY (9)
    if ((cmd == 31 || cmd == 9) && data && g_save_dir) {
        *(const char **)data = g_save_dir.UTF8String;
        return true;
    }
    return false;
}

static void lr_video_refresh(const void *data, unsigned width, unsigned height, size_t pitch) {
    (void)data; (void)width; (void)height; (void)pitch;
    // Next step: upload RGB565 / XRGB8888 buffer into CAMetalLayer texture.
}

static void lr_audio_sample(int16_t left, int16_t right) {
    (void)left; (void)right;
}

static size_t lr_audio_batch(const int16_t *data, size_t frames) {
    (void)data;
    return frames;
}

static void lr_input_poll(void) {}

static int16_t lr_input_state(unsigned port, unsigned device, unsigned index, unsigned id) {
    (void)index;
    if (port == 0 && device == 1 && id < 16) {
        return g_joypad_state[id];
    }
    return 0;
}
#endif

int zrpg_libretro_run_rom(const char *romPath, const char *saveFolderPath, const char *coreHint) {
    if (!romPath || strlen(romPath) == 0) {
        NSLog(@"[PocketRealm / libretro] Invalid ROM path");
        return -1;
    }

    NSLog(@"[PocketRealm / libretro] Requested ROM: %s (core: %s, saves: %s)",
          romPath,
          coreHint ? coreHint : "auto",
          saveFolderPath ? saveFolderPath : "(default)");

#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    g_save_dir = saveFolderPath ? [NSString stringWithUTF8String:saveFolderPath] : NSTemporaryDirectory();
    retro_set_environment(lr_environment);
    retro_set_video_refresh(lr_video_refresh);
    retro_set_audio_sample(lr_audio_sample);
    retro_set_audio_sample_batch(lr_audio_batch);
    retro_set_input_poll(lr_input_poll);
    retro_set_input_state(lr_input_state);
    retro_init();

    struct retro_game_info info;
    memset(&info, 0, sizeof(info));
    info.path = romPath;
    if (!retro_load_game(&info)) {
        NSLog(@"[PocketRealm / libretro] retro_load_game failed for %s", romPath);
        retro_deinit();
        return -2;
    }

    g_libretro_running = true;
    while (g_libretro_running) {
        retro_run();
        usleep(16666); // ~60 FPS pacing until Metal vsync callback is attached
    }

    retro_unload_game();
    retro_deinit();
    return 0;
#else
    NSLog(@"[PocketRealm / libretro] No libretro core linked in this build target yet.");
    return -3;
#endif
}

void zrpg_libretro_stop(void) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    g_libretro_running = false;
#endif
    NSLog(@"[PocketRealm / libretro] Stop requested");
}

void zrpg_libretro_send_button(int down, const char *code) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    if (!code) return;
    int16_t val = down ? 1 : 0;
    // Standard RETRO_DEVICE_ID_JOYPAD_* indices
    if (strcmp(code, "KeyZ") == 0)            g_joypad_state[8] = val; // A
    else if (strcmp(code, "KeyX") == 0)       g_joypad_state[0] = val; // B
    else if (strcmp(code, "KeyA") == 0)       g_joypad_state[9] = val; // X
    else if (strcmp(code, "KeyS") == 0)       g_joypad_state[1] = val; // Y
    else if (strcmp(code, "ShiftLeft") == 0)  g_joypad_state[2] = val; // SELECT
    else if (strcmp(code, "Enter") == 0)      g_joypad_state[3] = val; // START
    else if (strcmp(code, "ArrowUp") == 0)    g_joypad_state[4] = val; // UP
    else if (strcmp(code, "ArrowDown") == 0)  g_joypad_state[5] = val; // DOWN
    else if (strcmp(code, "ArrowLeft") == 0)  g_joypad_state[6] = val; // LEFT
    else if (strcmp(code, "ArrowRight") == 0) g_joypad_state[7] = val; // RIGHT
    else if (strcmp(code, "KeyQ") == 0)       g_joypad_state[10] = val; // L
    else if (strcmp(code, "KeyW") == 0)       g_joypad_state[11] = val; // R
#else
    (void)down;
    (void)code;
#endif
}
