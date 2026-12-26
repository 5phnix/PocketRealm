#import "LibretroBridge.h"
#import "CoreRegistry.h"
#import "LibretroMetalRenderer.h"
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#import <OpenGLES/EAGL.h>
#import <OpenGLES/ES3/gl.h>
#import <OpenGLES/ES3/glext.h>
#import <CoreVideo/CoreVideo.h>

extern "C" void zrpg_engine_log(const char *msg);
static void lr_log(NSString *msg) {
    NSLog(@"%@", msg);
    zrpg_engine_log(msg.UTF8String);
}
#import <dlfcn.h>
#import <stdbool.h>
#import <stdint.h>
#import <stdlib.h>
#import <string.h>
#import <unistd.h>
#import <pthread.h>
#include <stdatomic.h>
#if defined(ZRPG_HAS_RCHEEVOS) && ZRPG_HAS_RCHEEVOS
#include <rc_client.h>
#endif

static __weak CALayer *g_video_layer = nil;
static bool g_use_metal = false;
static unsigned g_shader_mode = 0;

void zrpg_libretro_set_shader_mode(unsigned mode) {
    g_shader_mode = mode;
}

void zrpg_libretro_set_video_layer(void *caLayerPtr) {
    if (!caLayerPtr) {
        if (g_use_metal) {
            zrpg_metal_detach();
            g_use_metal = false;
        }
        g_video_layer = nil;
        return;
    }
    g_video_layer = (__bridge CALayer *)caLayerPtr;
    g_use_metal = (zrpg_metal_attach_layer(caLayerPtr) == 0);
}

#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
extern "C" {
uint32_t encoding_crc32(uint32_t crc, const uint8_t *data, size_t length) {
    uint32_t c = ~crc;
    for (size_t i = 0; i < length; i++) {
        c ^= data[i];
        for (int j = 0; j < 8; j++) {
            c = (c >> 1) ^ (0xEDB88320u & (uint32_t)(-(int32_t)(c & 1)));
        }
    }
    return ~c;
}
uint32_t encoding_crc32_ogg(uint32_t crc, const uint8_t *data, size_t length) {
    uint32_t c = crc;
    for (size_t i = 0; i < length; i++) {
        c ^= ((uint32_t)data[i]) << 24;
        for (int j = 0; j < 8; j++) {
            c = (c & 0x80000000u) ? ((c << 1) ^ 0x04C11DB7u) : (c << 1);
        }
    }
    return c;
}
}
// Minimal libretro C ABI declarations for static iOS core linking
struct retro_game_info {
    const char *path;
    const void *data;
    size_t size;
    const char *meta;
};

struct retro_game_timing {
    double fps;
    double sample_rate;
};

struct retro_game_geometry {
    unsigned base_width;
    unsigned base_height;
    unsigned max_width;
    unsigned max_height;
    float aspect_ratio;
};

struct retro_system_av_info {
    struct retro_game_geometry geometry;
    struct retro_game_timing timing;
};

typedef bool (*retro_environment_t)(unsigned cmd, void *data);
typedef void (*retro_video_refresh_t)(const void *data, unsigned width, unsigned height, size_t pitch);
typedef void (*retro_audio_sample_t)(int16_t left, int16_t right);
typedef size_t (*retro_audio_sample_batch_t)(const int16_t *data, size_t frames);
typedef void (*retro_input_poll_t)(void);
typedef int16_t (*retro_input_state_t)(unsigned port, unsigned device, unsigned index, unsigned id);

#ifdef __cplusplus
extern "C" {
#endif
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
extern void retro_get_system_av_info(struct retro_system_av_info *info);
extern void retro_run(void);
extern size_t retro_serialize_size(void);
extern bool retro_serialize(void *data, size_t size);
extern bool retro_unserialize(const void *data, size_t size);
extern void retro_reset(void);
extern void retro_cheat_reset(void);
extern void retro_cheat_set(unsigned index, bool enabled, const char *code);
#if defined(ZRPG_HAS_SNES9X) && ZRPG_HAS_SNES9X
extern void snes9x_retro_set_environment(retro_environment_t);
extern void snes9x_retro_set_video_refresh(retro_video_refresh_t);
extern void snes9x_retro_set_audio_sample(retro_audio_sample_t);
extern void snes9x_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void snes9x_retro_set_input_poll(retro_input_poll_t);
extern void snes9x_retro_set_input_state(retro_input_state_t);
extern void snes9x_retro_init(void);
extern void snes9x_retro_deinit(void);
extern bool snes9x_retro_load_game(const struct retro_game_info *game);
extern void snes9x_retro_unload_game(void);
extern void snes9x_retro_get_system_av_info(struct retro_system_av_info *info);
extern void snes9x_retro_run(void);
extern size_t snes9x_retro_serialize_size(void);
extern bool snes9x_retro_serialize(void *data, size_t size);
extern bool snes9x_retro_unserialize(const void *data, size_t size);
extern void snes9x_retro_reset(void);
extern void snes9x_retro_cheat_reset(void);
extern void snes9x_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_FCEUMM) && ZRPG_HAS_FCEUMM
extern void fceumm_retro_set_environment(retro_environment_t);
extern void fceumm_retro_set_video_refresh(retro_video_refresh_t);
extern void fceumm_retro_set_audio_sample(retro_audio_sample_t);
extern void fceumm_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void fceumm_retro_set_input_poll(retro_input_poll_t);
extern void fceumm_retro_set_input_state(retro_input_state_t);
extern void fceumm_retro_init(void);
extern void fceumm_retro_deinit(void);
extern bool fceumm_retro_load_game(const struct retro_game_info *game);
extern void fceumm_retro_unload_game(void);
extern void fceumm_retro_get_system_av_info(struct retro_system_av_info *info);
extern void fceumm_retro_run(void);
extern size_t fceumm_retro_serialize_size(void);
extern bool fceumm_retro_serialize(void *data, size_t size);
extern bool fceumm_retro_unserialize(const void *data, size_t size);
extern void fceumm_retro_reset(void);
extern void fceumm_retro_cheat_reset(void);
extern void fceumm_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_MGBA) && ZRPG_HAS_MGBA
extern void mgba_retro_set_environment(retro_environment_t);
extern void mgba_retro_set_video_refresh(retro_video_refresh_t);
extern void mgba_retro_set_audio_sample(retro_audio_sample_t);
extern void mgba_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void mgba_retro_set_input_poll(retro_input_poll_t);
extern void mgba_retro_set_input_state(retro_input_state_t);
extern void mgba_retro_init(void);
extern void mgba_retro_deinit(void);
extern bool mgba_retro_load_game(const struct retro_game_info *game);
extern void mgba_retro_unload_game(void);
extern void mgba_retro_get_system_av_info(struct retro_system_av_info *info);
extern void mgba_retro_run(void);
extern size_t mgba_retro_serialize_size(void);
extern bool mgba_retro_serialize(void *data, size_t size);
extern bool mgba_retro_unserialize(const void *data, size_t size);
extern void mgba_retro_reset(void);
extern void mgba_retro_cheat_reset(void);
extern void mgba_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_GENPLUS) && ZRPG_HAS_GENPLUS
extern void genplus_retro_set_environment(retro_environment_t);
extern void genplus_retro_set_video_refresh(retro_video_refresh_t);
extern void genplus_retro_set_audio_sample(retro_audio_sample_t);
extern void genplus_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void genplus_retro_set_input_poll(retro_input_poll_t);
extern void genplus_retro_set_input_state(retro_input_state_t);
extern void genplus_retro_init(void);
extern void genplus_retro_deinit(void);
extern bool genplus_retro_load_game(const struct retro_game_info *game);
extern void genplus_retro_unload_game(void);
extern void genplus_retro_get_system_av_info(struct retro_system_av_info *info);
extern void genplus_retro_run(void);
extern size_t genplus_retro_serialize_size(void);
extern bool genplus_retro_serialize(void *data, size_t size);
extern bool genplus_retro_unserialize(const void *data, size_t size);
extern void genplus_retro_reset(void);
extern void genplus_retro_cheat_reset(void);
extern void genplus_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_MELONDS) && ZRPG_HAS_MELONDS
extern void melonds_retro_set_environment(retro_environment_t);
extern void melonds_retro_set_video_refresh(retro_video_refresh_t);
extern void melonds_retro_set_audio_sample(retro_audio_sample_t);
extern void melonds_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void melonds_retro_set_input_poll(retro_input_poll_t);
extern void melonds_retro_set_input_state(retro_input_state_t);
extern void melonds_retro_init(void);
extern void melonds_retro_deinit(void);
extern bool melonds_retro_load_game(const struct retro_game_info *game);
extern void melonds_retro_unload_game(void);
extern void melonds_retro_get_system_av_info(struct retro_system_av_info *info);
extern void melonds_retro_run(void);
extern size_t melonds_retro_serialize_size(void);
extern bool melonds_retro_serialize(void *data, size_t size);
extern bool melonds_retro_unserialize(const void *data, size_t size);
extern void melonds_retro_reset(void);
extern void melonds_retro_cheat_reset(void);
extern void melonds_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_DOLPHIN) && ZRPG_HAS_DOLPHIN
extern void dolphin_retro_set_environment(retro_environment_t);
extern void dolphin_retro_set_video_refresh(retro_video_refresh_t);
extern void dolphin_retro_set_audio_sample(retro_audio_sample_t);
extern void dolphin_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void dolphin_retro_set_input_poll(retro_input_poll_t);
extern void dolphin_retro_set_input_state(retro_input_state_t);
extern void dolphin_retro_init(void);
extern void dolphin_retro_deinit(void);
extern bool dolphin_retro_load_game(const struct retro_game_info *game);
extern void dolphin_retro_unload_game(void);
extern void dolphin_retro_get_system_av_info(struct retro_system_av_info *info);
extern void dolphin_retro_run(void);
extern size_t dolphin_retro_serialize_size(void);
extern bool dolphin_retro_serialize(void *data, size_t size);
extern bool dolphin_retro_unserialize(const void *data, size_t size);
extern void dolphin_retro_reset(void);
extern void dolphin_retro_cheat_reset(void);
extern void dolphin_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_MUPEN64) && ZRPG_HAS_MUPEN64
extern void mupen64_retro_set_environment(retro_environment_t);
extern void mupen64_retro_set_video_refresh(retro_video_refresh_t);
extern void mupen64_retro_set_audio_sample(retro_audio_sample_t);
extern void mupen64_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void mupen64_retro_set_input_poll(retro_input_poll_t);
extern void mupen64_retro_set_input_state(retro_input_state_t);
extern void mupen64_retro_init(void);
extern void mupen64_retro_deinit(void);
extern bool mupen64_retro_load_game(const struct retro_game_info *game);
extern void mupen64_retro_unload_game(void);
extern void mupen64_retro_get_system_av_info(struct retro_system_av_info *info);
extern void mupen64_retro_run(void);
extern size_t mupen64_retro_serialize_size(void);
extern bool mupen64_retro_serialize(void *data, size_t size);
extern bool mupen64_retro_unserialize(const void *data, size_t size);
extern void mupen64_retro_reset(void);
extern void mupen64_retro_cheat_reset(void);
extern void mupen64_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_PPSSPP) && ZRPG_HAS_PPSSPP
extern void ppsspp_retro_set_environment(retro_environment_t);
extern void ppsspp_retro_set_video_refresh(retro_video_refresh_t);
extern void ppsspp_retro_set_audio_sample(retro_audio_sample_t);
extern void ppsspp_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void ppsspp_retro_set_input_poll(retro_input_poll_t);
extern void ppsspp_retro_set_input_state(retro_input_state_t);
extern void ppsspp_retro_init(void);
extern void ppsspp_retro_deinit(void);
extern bool ppsspp_retro_load_game(const struct retro_game_info *game);
extern void ppsspp_retro_unload_game(void);
extern void ppsspp_retro_get_system_av_info(struct retro_system_av_info *info);
extern void ppsspp_retro_run(void);
extern size_t ppsspp_retro_serialize_size(void);
extern bool ppsspp_retro_serialize(void *data, size_t size);
extern bool ppsspp_retro_unserialize(const void *data, size_t size);
extern void ppsspp_retro_reset(void);
extern void ppsspp_retro_cheat_reset(void);
extern void ppsspp_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_FLYCAST) && ZRPG_HAS_FLYCAST
extern void flycast_retro_set_environment(retro_environment_t);
extern void flycast_retro_set_video_refresh(retro_video_refresh_t);
extern void flycast_retro_set_audio_sample(retro_audio_sample_t);
extern void flycast_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void flycast_retro_set_input_poll(retro_input_poll_t);
extern void flycast_retro_set_input_state(retro_input_state_t);
extern void flycast_retro_init(void);
extern void flycast_retro_deinit(void);
extern bool flycast_retro_load_game(const struct retro_game_info *game);
extern void flycast_retro_unload_game(void);
extern void flycast_retro_get_system_av_info(struct retro_system_av_info *info);
extern void flycast_retro_run(void);
extern size_t flycast_retro_serialize_size(void);
extern bool flycast_retro_serialize(void *data, size_t size);
extern bool flycast_retro_unserialize(const void *data, size_t size);
extern void flycast_retro_reset(void);
extern void flycast_retro_cheat_reset(void);
extern void flycast_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_PLAY) && ZRPG_HAS_PLAY
extern void play_retro_set_environment(retro_environment_t);
extern void play_retro_set_video_refresh(retro_video_refresh_t);
extern void play_retro_set_audio_sample(retro_audio_sample_t);
extern void play_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void play_retro_set_input_poll(retro_input_poll_t);
extern void play_retro_set_input_state(retro_input_state_t);
extern void play_retro_init(void);
extern void play_retro_deinit(void);
extern bool play_retro_load_game(const struct retro_game_info *game);
extern void play_retro_unload_game(void);
extern void play_retro_get_system_av_info(struct retro_system_av_info *info);
extern void play_retro_run(void);
extern size_t play_retro_serialize_size(void);
extern bool play_retro_serialize(void *data, size_t size);
extern bool play_retro_unserialize(const void *data, size_t size);
extern void play_retro_reset(void);
extern void play_retro_cheat_reset(void);
extern void play_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_CITRA) && ZRPG_HAS_CITRA
extern void citra_retro_set_environment(retro_environment_t);
extern void citra_retro_set_video_refresh(retro_video_refresh_t);
extern void citra_retro_set_audio_sample(retro_audio_sample_t);
extern void citra_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void citra_retro_set_input_poll(retro_input_poll_t);
extern void citra_retro_set_input_state(retro_input_state_t);
extern void citra_retro_init(void);
extern void citra_retro_deinit(void);
extern bool citra_retro_load_game(const struct retro_game_info *game);
extern void citra_retro_unload_game(void);
extern void citra_retro_get_system_av_info(struct retro_system_av_info *info);
extern void citra_retro_run(void);
extern size_t citra_retro_serialize_size(void);
extern bool citra_retro_serialize(void *data, size_t size);
extern bool citra_retro_unserialize(const void *data, size_t size);
extern void citra_retro_reset(void);
extern void citra_retro_cheat_reset(void);
extern void citra_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_YABAUSE) && ZRPG_HAS_YABAUSE
extern void yabause_retro_set_environment(retro_environment_t);
extern void yabause_retro_set_video_refresh(retro_video_refresh_t);
extern void yabause_retro_set_audio_sample(retro_audio_sample_t);
extern void yabause_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void yabause_retro_set_input_poll(retro_input_poll_t);
extern void yabause_retro_set_input_state(retro_input_state_t);
extern void yabause_retro_init(void);
extern void yabause_retro_deinit(void);
extern bool yabause_retro_load_game(const struct retro_game_info *game);
extern void yabause_retro_unload_game(void);
extern void yabause_retro_get_system_av_info(struct retro_system_av_info *info);
extern void yabause_retro_run(void);
extern size_t yabause_retro_serialize_size(void);
extern bool yabause_retro_serialize(void *data, size_t size);
extern bool yabause_retro_unserialize(const void *data, size_t size);
extern void yabause_retro_reset(void);
extern void yabause_retro_cheat_reset(void);
extern void yabause_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_FBNEO) && ZRPG_HAS_FBNEO
extern void fbneo_retro_set_environment(retro_environment_t);
extern void fbneo_retro_set_video_refresh(retro_video_refresh_t);
extern void fbneo_retro_set_audio_sample(retro_audio_sample_t);
extern void fbneo_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void fbneo_retro_set_input_poll(retro_input_poll_t);
extern void fbneo_retro_set_input_state(retro_input_state_t);
extern void fbneo_retro_init(void);
extern void fbneo_retro_deinit(void);
extern bool fbneo_retro_load_game(const struct retro_game_info *game);
extern void fbneo_retro_unload_game(void);
extern void fbneo_retro_get_system_av_info(struct retro_system_av_info *info);
extern void fbneo_retro_run(void);
extern size_t fbneo_retro_serialize_size(void);
extern bool fbneo_retro_serialize(void *data, size_t size);
extern bool fbneo_retro_unserialize(const void *data, size_t size);
extern void fbneo_retro_reset(void);
extern void fbneo_retro_cheat_reset(void);
extern void fbneo_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_DOSBOX) && ZRPG_HAS_DOSBOX
extern void dosbox_retro_set_environment(retro_environment_t);
extern void dosbox_retro_set_video_refresh(retro_video_refresh_t);
extern void dosbox_retro_set_audio_sample(retro_audio_sample_t);
extern void dosbox_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void dosbox_retro_set_input_poll(retro_input_poll_t);
extern void dosbox_retro_set_input_state(retro_input_state_t);
extern void dosbox_retro_init(void);
extern void dosbox_retro_deinit(void);
extern bool dosbox_retro_load_game(const struct retro_game_info *game);
extern void dosbox_retro_unload_game(void);
extern void dosbox_retro_get_system_av_info(struct retro_system_av_info *info);
extern void dosbox_retro_run(void);
extern size_t dosbox_retro_serialize_size(void);
extern bool dosbox_retro_serialize(void *data, size_t size);
extern bool dosbox_retro_unserialize(const void *data, size_t size);
extern void dosbox_retro_reset(void);
extern void dosbox_retro_cheat_reset(void);
extern void dosbox_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#if defined(ZRPG_HAS_PCE) && ZRPG_HAS_PCE
extern void pce_retro_set_environment(retro_environment_t);
extern void pce_retro_set_video_refresh(retro_video_refresh_t);
extern void pce_retro_set_audio_sample(retro_audio_sample_t);
extern void pce_retro_set_audio_sample_batch(retro_audio_sample_batch_t);
extern void pce_retro_set_input_poll(retro_input_poll_t);
extern void pce_retro_set_input_state(retro_input_state_t);
extern void pce_retro_init(void);
extern void pce_retro_deinit(void);
extern bool pce_retro_load_game(const struct retro_game_info *game);
extern void pce_retro_unload_game(void);
extern void pce_retro_get_system_av_info(struct retro_system_av_info *info);
extern void pce_retro_run(void);
extern size_t pce_retro_serialize_size(void);
extern bool pce_retro_serialize(void *data, size_t size);
extern bool pce_retro_unserialize(const void *data, size_t size);
extern void pce_retro_reset(void);
extern void pce_retro_cheat_reset(void);
extern void pce_retro_cheat_set(unsigned index, bool enabled, const char *code);
#endif
#ifdef __cplusplus
}
#endif

static LibretroCoreAPI select_core(const char *coreHint, const char *romPath) {
    NSString *hint = coreHint ? [NSString stringWithUTF8String:coreHint].lowercaseString : @"";
    NSString *ext = romPath ? [NSString stringWithUTF8String:romPath].pathExtension.lowercaseString : @"";
#if defined(ZRPG_HAS_DOLPHIN) && ZRPG_HAS_DOLPHIN
    if ([hint isEqualToString:@"dolphin"] || [ext isEqualToString:@"rvz"] || [ext isEqualToString:@"gcm"] || [ext isEqualToString:@"ciso"] || [ext isEqualToString:@"gcz"] || [ext isEqualToString:@"wbfs"] || [ext isEqualToString:@"wad"]) {
        return (LibretroCoreAPI){
            "dolphin", "Dolphin (GameCube)",
            dolphin_retro_set_environment, dolphin_retro_set_video_refresh,
            dolphin_retro_set_audio_sample, dolphin_retro_set_audio_sample_batch,
            dolphin_retro_set_input_poll, dolphin_retro_set_input_state,
            dolphin_retro_init, dolphin_retro_deinit,
            (bool (*)(const void *))dolphin_retro_load_game, dolphin_retro_unload_game,
            (void (*)(void *))dolphin_retro_get_system_av_info, dolphin_retro_run,
            dolphin_retro_serialize_size, dolphin_retro_serialize, dolphin_retro_unserialize, dolphin_retro_reset,
            dolphin_retro_cheat_reset, dolphin_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_MUPEN64) && ZRPG_HAS_MUPEN64
    if ([hint isEqualToString:@"mupen64"] || [ext isEqualToString:@"n64"] || [ext isEqualToString:@"z64"] || [ext isEqualToString:@"v64"]) {
        return (LibretroCoreAPI){
            "mupen64", "Mupen64Plus-Next (N64)",
            mupen64_retro_set_environment, mupen64_retro_set_video_refresh,
            mupen64_retro_set_audio_sample, mupen64_retro_set_audio_sample_batch,
            mupen64_retro_set_input_poll, mupen64_retro_set_input_state,
            mupen64_retro_init, mupen64_retro_deinit,
            (bool (*)(const void *))mupen64_retro_load_game, mupen64_retro_unload_game,
            (void (*)(void *))mupen64_retro_get_system_av_info, mupen64_retro_run,
            mupen64_retro_serialize_size, mupen64_retro_serialize, mupen64_retro_unserialize, mupen64_retro_reset,
            mupen64_retro_cheat_reset, mupen64_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_PPSSPP) && ZRPG_HAS_PPSSPP
    if ([hint isEqualToString:@"ppsspp"] || [ext isEqualToString:@"cso"]) {
        return (LibretroCoreAPI){
            "ppsspp", "PPSSPP (PSP)",
            ppsspp_retro_set_environment, ppsspp_retro_set_video_refresh,
            ppsspp_retro_set_audio_sample, ppsspp_retro_set_audio_sample_batch,
            ppsspp_retro_set_input_poll, ppsspp_retro_set_input_state,
            ppsspp_retro_init, ppsspp_retro_deinit,
            (bool (*)(const void *))ppsspp_retro_load_game, ppsspp_retro_unload_game,
            (void (*)(void *))ppsspp_retro_get_system_av_info, ppsspp_retro_run,
            ppsspp_retro_serialize_size, ppsspp_retro_serialize, ppsspp_retro_unserialize, ppsspp_retro_reset,
            ppsspp_retro_cheat_reset, ppsspp_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_FLYCAST) && ZRPG_HAS_FLYCAST
    if ([hint isEqualToString:@"flycast"] || [ext isEqualToString:@"cdi"] || [ext isEqualToString:@"gdi"]) {
        return (LibretroCoreAPI){
            "flycast", "Flycast (Dreamcast)",
            flycast_retro_set_environment, flycast_retro_set_video_refresh,
            flycast_retro_set_audio_sample, flycast_retro_set_audio_sample_batch,
            flycast_retro_set_input_poll, flycast_retro_set_input_state,
            flycast_retro_init, flycast_retro_deinit,
            (bool (*)(const void *))flycast_retro_load_game, flycast_retro_unload_game,
            (void (*)(void *))flycast_retro_get_system_av_info, flycast_retro_run,
            flycast_retro_serialize_size, flycast_retro_serialize, flycast_retro_unserialize, flycast_retro_reset,
            flycast_retro_cheat_reset, flycast_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_PLAY) && ZRPG_HAS_PLAY
    if ([hint isEqualToString:@"play"]) {
        return (LibretroCoreAPI){
            "play", "Play! (PS2)",
            play_retro_set_environment, play_retro_set_video_refresh,
            play_retro_set_audio_sample, play_retro_set_audio_sample_batch,
            play_retro_set_input_poll, play_retro_set_input_state,
            play_retro_init, play_retro_deinit,
            (bool (*)(const void *))play_retro_load_game, play_retro_unload_game,
            (void (*)(void *))play_retro_get_system_av_info, play_retro_run,
            play_retro_serialize_size, play_retro_serialize, play_retro_unserialize, play_retro_reset,
            play_retro_cheat_reset, play_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_CITRA) && ZRPG_HAS_CITRA
    if ([hint isEqualToString:@"citra"] || [ext isEqualToString:@"3ds"] || [ext isEqualToString:@"cci"]) {
        return (LibretroCoreAPI){
            "citra", "Citra (3DS)",
            citra_retro_set_environment, citra_retro_set_video_refresh,
            citra_retro_set_audio_sample, citra_retro_set_audio_sample_batch,
            citra_retro_set_input_poll, citra_retro_set_input_state,
            citra_retro_init, citra_retro_deinit,
            (bool (*)(const void *))citra_retro_load_game, citra_retro_unload_game,
            (void (*)(void *))citra_retro_get_system_av_info, citra_retro_run,
            citra_retro_serialize_size, citra_retro_serialize, citra_retro_unserialize, citra_retro_reset,
            citra_retro_cheat_reset, citra_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_YABAUSE) && ZRPG_HAS_YABAUSE
    if ([hint isEqualToString:@"yabause"]) {
        return (LibretroCoreAPI){
            "yabause", "Yabause (Saturn)",
            yabause_retro_set_environment, yabause_retro_set_video_refresh,
            yabause_retro_set_audio_sample, yabause_retro_set_audio_sample_batch,
            yabause_retro_set_input_poll, yabause_retro_set_input_state,
            yabause_retro_init, yabause_retro_deinit,
            (bool (*)(const void *))yabause_retro_load_game, yabause_retro_unload_game,
            (void (*)(void *))yabause_retro_get_system_av_info, yabause_retro_run,
            yabause_retro_serialize_size, yabause_retro_serialize, yabause_retro_unserialize, yabause_retro_reset,
            yabause_retro_cheat_reset, yabause_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_FBNEO) && ZRPG_HAS_FBNEO
    if ([hint isEqualToString:@"fbneo"]) {
        return (LibretroCoreAPI){
            "fbneo", "FinalBurn Neo (Arcade)",
            fbneo_retro_set_environment, fbneo_retro_set_video_refresh,
            fbneo_retro_set_audio_sample, fbneo_retro_set_audio_sample_batch,
            fbneo_retro_set_input_poll, fbneo_retro_set_input_state,
            fbneo_retro_init, fbneo_retro_deinit,
            (bool (*)(const void *))fbneo_retro_load_game, fbneo_retro_unload_game,
            (void (*)(void *))fbneo_retro_get_system_av_info, fbneo_retro_run,
            fbneo_retro_serialize_size, fbneo_retro_serialize, fbneo_retro_unserialize, fbneo_retro_reset,
            fbneo_retro_cheat_reset, fbneo_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_DOSBOX) && ZRPG_HAS_DOSBOX
    if ([hint isEqualToString:@"dosbox"] || [ext isEqualToString:@"dosz"]) {
        return (LibretroCoreAPI){
            "dosbox", "DOSBox Pure (DOS)",
            dosbox_retro_set_environment, dosbox_retro_set_video_refresh,
            dosbox_retro_set_audio_sample, dosbox_retro_set_audio_sample_batch,
            dosbox_retro_set_input_poll, dosbox_retro_set_input_state,
            dosbox_retro_init, dosbox_retro_deinit,
            (bool (*)(const void *))dosbox_retro_load_game, dosbox_retro_unload_game,
            (void (*)(void *))dosbox_retro_get_system_av_info, dosbox_retro_run,
            dosbox_retro_serialize_size, dosbox_retro_serialize, dosbox_retro_unserialize, dosbox_retro_reset,
            dosbox_retro_cheat_reset, dosbox_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_PCE) && ZRPG_HAS_PCE
    if ([hint isEqualToString:@"pce"] || [ext isEqualToString:@"pce"]) {
        return (LibretroCoreAPI){
            "pce", "Beetle PCE Fast",
            pce_retro_set_environment, pce_retro_set_video_refresh,
            pce_retro_set_audio_sample, pce_retro_set_audio_sample_batch,
            pce_retro_set_input_poll, pce_retro_set_input_state,
            pce_retro_init, pce_retro_deinit,
            (bool (*)(const void *))pce_retro_load_game, pce_retro_unload_game,
            (void (*)(void *))pce_retro_get_system_av_info, pce_retro_run,
            pce_retro_serialize_size, pce_retro_serialize, pce_retro_unserialize, pce_retro_reset,
            pce_retro_cheat_reset, pce_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_SNES9X) && ZRPG_HAS_SNES9X
    if ([hint isEqualToString:@"snes9x"] || [ext isEqualToString:@"sfc"] || [ext isEqualToString:@"smc"]) {
        return (LibretroCoreAPI){
            "snes9x", "Snes9x (SNES)",
            snes9x_retro_set_environment, snes9x_retro_set_video_refresh,
            snes9x_retro_set_audio_sample, snes9x_retro_set_audio_sample_batch,
            snes9x_retro_set_input_poll, snes9x_retro_set_input_state,
            snes9x_retro_init, snes9x_retro_deinit,
            (bool (*)(const void *))snes9x_retro_load_game, snes9x_retro_unload_game,
            (void (*)(void *))snes9x_retro_get_system_av_info, snes9x_retro_run,
            snes9x_retro_serialize_size, snes9x_retro_serialize, snes9x_retro_unserialize, snes9x_retro_reset,
            snes9x_retro_cheat_reset, snes9x_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_FCEUMM) && ZRPG_HAS_FCEUMM
    if ([hint isEqualToString:@"fceumm"] || [ext isEqualToString:@"nes"]) {
        return (LibretroCoreAPI){
            "fceumm", "FCEUmm (NES)",
            fceumm_retro_set_environment, fceumm_retro_set_video_refresh,
            fceumm_retro_set_audio_sample, fceumm_retro_set_audio_sample_batch,
            fceumm_retro_set_input_poll, fceumm_retro_set_input_state,
            fceumm_retro_init, fceumm_retro_deinit,
            (bool (*)(const void *))fceumm_retro_load_game, fceumm_retro_unload_game,
            (void (*)(void *))fceumm_retro_get_system_av_info, fceumm_retro_run,
            fceumm_retro_serialize_size, fceumm_retro_serialize, fceumm_retro_unserialize, fceumm_retro_reset,
            fceumm_retro_cheat_reset, fceumm_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_GENPLUS) && ZRPG_HAS_GENPLUS
    if ([hint isEqualToString:@"genplus"] || [ext isEqualToString:@"md"] || [ext isEqualToString:@"gen"] || [ext isEqualToString:@"smd"] || [ext isEqualToString:@"sms"] || [ext isEqualToString:@"gg"]) {
        return (LibretroCoreAPI){
            "genplus", "Genesis Plus GX (Genesis/SMS/GG)",
            genplus_retro_set_environment, genplus_retro_set_video_refresh,
            genplus_retro_set_audio_sample, genplus_retro_set_audio_sample_batch,
            genplus_retro_set_input_poll, genplus_retro_set_input_state,
            genplus_retro_init, genplus_retro_deinit,
            (bool (*)(const void *))genplus_retro_load_game, genplus_retro_unload_game,
            (void (*)(void *))genplus_retro_get_system_av_info, genplus_retro_run,
            genplus_retro_serialize_size, genplus_retro_serialize, genplus_retro_unserialize, genplus_retro_reset,
            genplus_retro_cheat_reset, genplus_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_MELONDS) && ZRPG_HAS_MELONDS
    if ([hint isEqualToString:@"melonds"] || [ext isEqualToString:@"nds"]) {
        return (LibretroCoreAPI){
            "melonds", "melonDS (Nintendo DS)",
            melonds_retro_set_environment, melonds_retro_set_video_refresh,
            melonds_retro_set_audio_sample, melonds_retro_set_audio_sample_batch,
            melonds_retro_set_input_poll, melonds_retro_set_input_state,
            melonds_retro_init, melonds_retro_deinit,
            (bool (*)(const void *))melonds_retro_load_game, melonds_retro_unload_game,
            (void (*)(void *))melonds_retro_get_system_av_info, melonds_retro_run,
            melonds_retro_serialize_size, melonds_retro_serialize, melonds_retro_unserialize, melonds_retro_reset,
            melonds_retro_cheat_reset, melonds_retro_cheat_set
        };
    }
#endif
#if defined(ZRPG_HAS_MGBA) && ZRPG_HAS_MGBA
    if ([ext isEqualToString:@"gba"] || [ext isEqualToString:@"gbc"] || [ext isEqualToString:@"gb"] ||
        ([hint isEqualToString:@"mgba"] && ![ext isEqualToString:@"sfc"] && ![ext isEqualToString:@"smc"] && ![ext isEqualToString:@"nes"] && ![ext isEqualToString:@"nds"] && ![ext isEqualToString:@"md"] && ![ext isEqualToString:@"gen"] && ![ext isEqualToString:@"smd"] && ![ext isEqualToString:@"sms"] && ![ext isEqualToString:@"gg"])) {
        return (LibretroCoreAPI){
            "mgba", "mGBA (GBA/GBC/GB)",
            mgba_retro_set_environment, mgba_retro_set_video_refresh,
            mgba_retro_set_audio_sample, mgba_retro_set_audio_sample_batch,
            mgba_retro_set_input_poll, mgba_retro_set_input_state,
            mgba_retro_init, mgba_retro_deinit,
            (bool (*)(const void *))mgba_retro_load_game, mgba_retro_unload_game,
            (void (*)(void *))mgba_retro_get_system_av_info, mgba_retro_run,
            mgba_retro_serialize_size, mgba_retro_serialize, mgba_retro_unserialize, mgba_retro_reset,
            mgba_retro_cheat_reset, mgba_retro_cheat_set
        };
    }
#endif
    (void)hint; (void)ext;
    return (LibretroCoreAPI){
        "pcsx_rearmed", "PCSX-ReARMed (PS1)",
        retro_set_environment, retro_set_video_refresh,
        retro_set_audio_sample, retro_set_audio_sample_batch,
        retro_set_input_poll, retro_set_input_state,
        retro_init, retro_deinit,
        (bool (*)(const void *))retro_load_game, retro_unload_game,
        (void (*)(void *))retro_get_system_av_info, retro_run,
        retro_serialize_size, retro_serialize, retro_unserialize, retro_reset,
        retro_cheat_reset, retro_cheat_set
    };
}

static bool g_libretro_running = false;
static int16_t g_joypad_state[2][16] = {{0}, {0}};
static int16_t g_analog_state[2][2][2] = {{{0, 0}, {0, 0}}, {{0, 0}, {0, 0}}};
static _Atomic bool g_paused = false;
static _Atomic bool g_step_once = false;
static _Atomic float g_audio_gain = 1.0f;
static _Atomic bool g_pointer_down = false;
static _Atomic int16_t g_pointer_x = 0;
static _Atomic int16_t g_pointer_y = 0;
static NSString *g_save_dir = nil;
static NSString *g_system_dir = nil;
static _Atomic double g_speed_multiplier = 1.0;
static _Atomic bool g_rewinding = false;
static _Atomic int g_pending_save_slot = -1;
static _Atomic int g_pending_load_slot = -1;
static _Atomic bool g_pending_reset = false;
static _Atomic bool g_pending_cheat_reset = false;
static NSMutableArray<NSDictionary *> *g_pending_cheats = nil;
static NSLock *g_cheat_lock = nil;

// Core Options (RETRO_ENVIRONMENT_SET_VARIABLES / GET_VARIABLE / SET_CORE_OPTIONS[_V2])
struct lr_retro_variable { const char *key; const char *value; };
struct lr_core_option_value { const char *value; const char *label; };
struct lr_core_option_def {
    const char *key;
    const char *desc;
    const char *info;
    struct lr_core_option_value values[128];
    const char *default_value;
};
struct lr_core_option_v2_def {
    const char *key;
    const char *desc;
    const char *desc_categorized;
    const char *info;
    const char *info_categorized;
    const char *category_key;
    struct lr_core_option_value values[128];
    const char *default_value;
};
static NSMutableDictionary<NSString *, NSString *> *g_core_vars = nil;
static NSMutableArray<NSDictionary *> *g_core_var_defs = nil;
static NSLock *g_core_vars_lock = nil;
static _Atomic bool g_core_vars_dirty = false;

// Rumble interface
struct lr_rumble_interface {
    bool (*set_rumble_state)(unsigned port, unsigned effect, uint16_t strength);
};
static zrpg_rumble_callback_t g_rumble_cb = NULL;
static zrpg_ra_unlock_callback_t g_ra_cb = NULL;
static NSString *g_ra_user = nil;
static NSString *g_ra_token = nil;
static bool lr_set_rumble_state(unsigned port, unsigned effect, uint16_t strength) {
    if (g_rumble_cb) {
        g_rumble_cb((int)port, (int)effect, strength);
    }
    return true;
}
static unsigned g_pixel_format = 2; // 0=0RGB1555, 1=XRGB8888, 2=RGB565

// Lock-free stereo float ring buffer for smooth, zero-crackle PS1 / Retro audio
#define LR_RING_FRAMES 16384
static float g_ring_left[LR_RING_FRAMES];
static float g_ring_right[LR_RING_FRAMES];
static _Atomic uint32_t g_ring_write = 0;
static _Atomic uint32_t g_ring_read = 0;

static AVAudioEngine *g_audio_engine = nil;
static AVAudioSourceNode *g_audio_source = nil;
static uint32_t *g_rgba_scratch = NULL;
static size_t g_rgba_scratch_pixels = 0;
static unsigned g_last_video_w = 0;
static unsigned g_last_video_h = 0;

// Libretro HW_RENDER (OpenGL ES 3.0 offscreen FBO -> Metal blit)
typedef void (*retro_hw_context_reset_t)(void);
typedef uintptr_t (*retro_hw_get_current_framebuffer_t)(void);
typedef void (*(*retro_hw_get_proc_address_t)(const char *sym))(void);

struct retro_hw_render_callback {
    unsigned context_type;
    retro_hw_context_reset_t context_reset;
    retro_hw_get_current_framebuffer_t get_current_framebuffer;
    retro_hw_get_proc_address_t get_proc_address;
    bool depth;
    bool stencil;
    bool bottom_left_origin;
    unsigned version_major;
    unsigned version_minor;
    bool cache_context;
    retro_hw_context_reset_t context_destroy;
    bool debug_context;
};

static struct retro_hw_render_callback g_hw_cb = {0};
static bool g_hw_render_requested = false;
static EAGLContext *g_gl_ctx = nil;
static GLuint g_hw_fbo = 0;
static GLuint g_hw_color_rb = 0;
static GLuint g_hw_depth_rb = 0;
static unsigned g_hw_fb_w = 0;
static unsigned g_hw_fb_h = 0;
static CVOpenGLESTextureCacheRef g_hw_tex_cache = NULL;
static CVPixelBufferRef g_hw_pixel_buffer = NULL;
static CVOpenGLESTextureRef g_hw_cv_tex = NULL;

static uintptr_t lr_hw_get_current_framebuffer(void) {
    return (uintptr_t)g_hw_fbo;
}

static void (*lr_hw_get_proc_address(const char *sym))(void) {
    if (!sym) return NULL;
    return (void (*)(void))dlsym(RTLD_DEFAULT, sym);
}

static void lr_hw_ensure_fbo(unsigned w, unsigned h) {
    if (w == 0) w = 640;
    if (h == 0) h = 480;
    if (!g_gl_ctx) {
        g_gl_ctx = [[EAGLContext alloc] initWithAPI:kEAGLRenderingAPIOpenGLES3];
    }
    if (!g_gl_ctx) return;
    [EAGLContext setCurrentContext:g_gl_ctx];
    if (g_hw_fbo && g_hw_fb_w == w && g_hw_fb_h == h) return;

    if (g_hw_cv_tex) { CFRelease(g_hw_cv_tex); g_hw_cv_tex = NULL; }
    if (g_hw_pixel_buffer) { CVPixelBufferRelease(g_hw_pixel_buffer); g_hw_pixel_buffer = NULL; }
    if (g_hw_depth_rb) { glDeleteRenderbuffers(1, &g_hw_depth_rb); g_hw_depth_rb = 0; }
    if (g_hw_color_rb) { glDeleteRenderbuffers(1, &g_hw_color_rb); g_hw_color_rb = 0; }
    if (g_hw_fbo) { glDeleteFramebuffers(1, &g_hw_fbo); g_hw_fbo = 0; }

    glGenFramebuffers(1, &g_hw_fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, g_hw_fbo);

    if (!g_hw_tex_cache) {
        CVOpenGLESTextureCacheCreate(kCFAllocatorDefault, NULL, g_gl_ctx, NULL, &g_hw_tex_cache);
    }
    if (g_hw_tex_cache) {
        NSDictionary *attrs = @{
            (id)kCVPixelBufferIOSurfacePropertiesKey : @{},
            (id)kCVPixelBufferOpenGLESCompatibilityKey : @YES,
            (id)kCVPixelBufferMetalCompatibilityKey : @YES
        };
        CVPixelBufferCreate(kCFAllocatorDefault, w, h, kCVPixelFormatType_32BGRA, (__bridge CFDictionaryRef)attrs, &g_hw_pixel_buffer);
        if (g_hw_pixel_buffer) {
            CVOpenGLESTextureCacheCreateTextureFromImage(
                kCFAllocatorDefault, g_hw_tex_cache, g_hw_pixel_buffer, NULL,
                GL_TEXTURE_2D, GL_RGBA, (GLsizei)w, (GLsizei)h, GL_BGRA, GL_UNSIGNED_BYTE, 0, &g_hw_cv_tex);
        }
    }

    if (g_hw_cv_tex) {
        GLuint texName = CVOpenGLESTextureGetName(g_hw_cv_tex);
        glBindTexture(GL_TEXTURE_2D, texName);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
        glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, texName, 0);
        glBindTexture(GL_TEXTURE_2D, 0);
    } else {
        glGenRenderbuffers(1, &g_hw_color_rb);
        glBindRenderbuffer(GL_RENDERBUFFER, g_hw_color_rb);
        glRenderbufferStorage(GL_RENDERBUFFER, GL_RGBA8, (GLsizei)w, (GLsizei)h);
        glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_RENDERBUFFER, g_hw_color_rb);
    }

    if (g_hw_cb.depth || g_hw_cb.stencil) {
        glGenRenderbuffers(1, &g_hw_depth_rb);
        glBindRenderbuffer(GL_RENDERBUFFER, g_hw_depth_rb);
        glRenderbufferStorage(GL_RENDERBUFFER, g_hw_cb.stencil ? GL_DEPTH24_STENCIL8 : GL_DEPTH_COMPONENT24, (GLsizei)w, (GLsizei)h);
        glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_RENDERBUFFER, g_hw_depth_rb);
        if (g_hw_cb.stencil) {
            glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_STENCIL_ATTACHMENT, GL_RENDERBUFFER, g_hw_depth_rb);
        }
    }
    g_hw_fb_w = w;
    g_hw_fb_h = h;
}

static void lr_hw_teardown(void) {
    if (g_gl_ctx) {
        [EAGLContext setCurrentContext:g_gl_ctx];
        if (g_hw_cb.context_destroy) g_hw_cb.context_destroy();
        if (g_hw_cv_tex) { CFRelease(g_hw_cv_tex); g_hw_cv_tex = NULL; }
        if (g_hw_pixel_buffer) { CVPixelBufferRelease(g_hw_pixel_buffer); g_hw_pixel_buffer = NULL; }
        if (g_hw_tex_cache) { CFRelease(g_hw_tex_cache); g_hw_tex_cache = NULL; }
        if (g_hw_depth_rb) { glDeleteRenderbuffers(1, &g_hw_depth_rb); g_hw_depth_rb = 0; }
        if (g_hw_color_rb) { glDeleteRenderbuffers(1, &g_hw_color_rb); g_hw_color_rb = 0; }
        if (g_hw_fbo) { glDeleteFramebuffers(1, &g_hw_fbo); g_hw_fbo = 0; }
        [EAGLContext setCurrentContext:nil];
        g_gl_ctx = nil;
    }
    g_hw_fb_w = 0;
    g_hw_fb_h = 0;
    g_hw_render_requested = false;
    memset(&g_hw_cb, 0, sizeof(g_hw_cb));
}

static void lr_setup_audio(double sampleRate) {
    if (sampleRate < 8000 || sampleRate > 96000) sampleRate = 44100.0;
    g_ring_write = 0;
    g_ring_read = 0;
    @autoreleasepool {
        AVAudioSession *session = [AVAudioSession sharedInstance];
        [session setCategory:AVAudioSessionCategoryPlayback error:nil];
        [session setActive:YES error:nil];

        g_audio_engine = [[AVAudioEngine alloc] init];
        AVAudioFormat *format = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:sampleRate channels:2];
        g_audio_source = [[AVAudioSourceNode alloc] initWithFormat:format renderBlock:^OSStatus(BOOL *isSilence, const AudioTimeStamp *timestamp, AVAudioFrameCount frameCount, AudioBufferList *outputData) {
            (void)timestamp;
            float *outL = (float *)outputData->mBuffers[0].mData;
            float *outR = outputData->mNumberBuffers > 1 ? (float *)outputData->mBuffers[1].mData : NULL;
            uint32_t r = g_ring_read;
            uint32_t w = g_ring_write;
            uint32_t avail = w - r;
            if (avail == 0) {
                *isSilence = YES;
                memset(outL, 0, frameCount * sizeof(float));
                if (outR) memset(outR, 0, frameCount * sizeof(float));
                return noErr;
            }
            *isSilence = NO;
            for (AVAudioFrameCount i = 0; i < frameCount; i++) {
                if (avail > 0) {
                    uint32_t idx = r & (LR_RING_FRAMES - 1);
                    outL[i] = g_ring_left[idx];
                    if (outR) outR[i] = g_ring_right[idx];
                    r++;
                    avail--;
                } else {
                    outL[i] = 0.0f;
                    if (outR) outR[i] = 0.0f;
                }
            }
            g_ring_read = r;
            return noErr;
        }];

        [g_audio_engine attachNode:g_audio_source];
        [g_audio_engine connect:g_audio_source to:g_audio_engine.mainMixerNode format:format];
        NSError *err = nil;
        if (![g_audio_engine startAndReturnError:&err]) {
            NSLog(@"[PocketRealm / libretro] AVAudioEngine failed: %@", err.localizedDescription);
        }
    }
}

static void lr_teardown_audio(void) {
    if (g_audio_engine) {
        [g_audio_engine stop];
        g_audio_engine = nil;
    }
    g_audio_source = nil;
    g_ring_write = 0;
    g_ring_read = 0;
}

static bool lr_environment(unsigned cmd, void *data) {
    if (!data) return false;
    switch (cmd) {
        case 9:  // RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY
            if (g_system_dir) {
                *(const char **)data = g_system_dir.UTF8String;
                return true;
            }
            return false;
        case 31: // RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY
            if (g_save_dir) {
                *(const char **)data = g_save_dir.UTF8String;
                return true;
            }
            return false;
        case 10: // RETRO_ENVIRONMENT_SET_PIXEL_FORMAT
            g_pixel_format = *(const unsigned *)data;
            return true;
        case 14: { // RETRO_ENVIRONMENT_SET_HW_RENDER
            struct retro_hw_render_callback *cb = (struct retro_hw_render_callback *)data;
            if (cb->context_type == 4 || cb->context_type == 2 || cb->context_type == 5) {
                cb->get_current_framebuffer = lr_hw_get_current_framebuffer;
                cb->get_proc_address = lr_hw_get_proc_address;
                g_hw_cb = *cb;
                g_hw_render_requested = true;
                return true;
            }
            return false;
        }
        case 15: { // RETRO_ENVIRONMENT_GET_VARIABLE
            struct lr_retro_variable *var = (struct lr_retro_variable *)data;
            if (!var->key) return false;
            [g_core_vars_lock lock];
            NSString *val = g_core_vars[[NSString stringWithUTF8String:var->key]];
            [g_core_vars_lock unlock];
            if (val) {
                var->value = val.UTF8String;
                return true;
            }
            var->value = NULL;
            return false;
        }
        case 16: { // RETRO_ENVIRONMENT_SET_VARIABLES
            const struct lr_retro_variable *vars = (const struct lr_retro_variable *)data;
            [g_core_vars_lock lock];
            if (!g_core_vars) g_core_vars = [NSMutableDictionary dictionary];
            if (!g_core_var_defs) g_core_var_defs = [NSMutableArray array];
            [g_core_var_defs removeAllObjects];
            for (const struct lr_retro_variable *v = vars; v && v->key; v++) {
                NSString *key = [NSString stringWithUTF8String:v->key];
                NSString *raw = v->value ? [NSString stringWithUTF8String:v->value] : @"";
                NSArray *parts = [raw componentsSeparatedByString:@"; "];
                NSString *desc = parts.count > 0 ? parts[0] : key;
                NSArray *vals = parts.count > 1 ? [parts[1] componentsSeparatedByString:@"|"] : @[];
                NSString *defVal = vals.count > 0 ? vals[0] : @"";
                if (!g_core_vars[key]) g_core_vars[key] = defVal;
                [g_core_var_defs addObject:@{@"key": key, @"desc": desc, @"values": vals}];
            }
            [g_core_vars_lock unlock];
            return true;
        }
        case 17: { // RETRO_ENVIRONMENT_GET_VARIABLE_UPDATE
            bool dirty = atomic_exchange(&g_core_vars_dirty, false);
            *(bool *)data = dirty;
            return true;
        }
        case 23: { // RETRO_ENVIRONMENT_GET_RUMBLE_INTERFACE
            struct lr_rumble_interface *ri = (struct lr_rumble_interface *)data;
            ri->set_rumble_state = lr_set_rumble_state;
            return true;
        }
        case 53: { // RETRO_ENVIRONMENT_SET_CORE_OPTIONS
            const struct lr_core_option_def *defs = (const struct lr_core_option_def *)data;
            [g_core_vars_lock lock];
            if (!g_core_vars) g_core_vars = [NSMutableDictionary dictionary];
            if (!g_core_var_defs) g_core_var_defs = [NSMutableArray array];
            [g_core_var_defs removeAllObjects];
            for (const struct lr_core_option_def *d = defs; d && d->key; d++) {
                NSString *key = [NSString stringWithUTF8String:d->key];
                NSString *desc = d->desc ? [NSString stringWithUTF8String:d->desc] : key;
                NSMutableArray *vals = [NSMutableArray array];
                for (int i = 0; i < 128 && d->values[i].value; i++) {
                    [vals addObject:[NSString stringWithUTF8String:d->values[i].value]];
                }
                NSString *defVal = d->default_value ? [NSString stringWithUTF8String:d->default_value] : (vals.firstObject ?: @"");
                if (!g_core_vars[key]) g_core_vars[key] = defVal;
                [g_core_var_defs addObject:@{@"key": key, @"desc": desc, @"values": vals}];
            }
            [g_core_vars_lock unlock];
            return true;
        }
        case 67: { // RETRO_ENVIRONMENT_SET_CORE_OPTIONS_V2
            const struct lr_core_option_v2_def *const *ptr = (const struct lr_core_option_v2_def *const *)data;
            // v2 struct passes retro_core_options_v2 { categories, definitions }
            // definitions is at offset sizeof(void*)
            const struct lr_core_option_v2_def *defs = ptr[1];
            [g_core_vars_lock lock];
            if (!g_core_vars) g_core_vars = [NSMutableDictionary dictionary];
            if (!g_core_var_defs) g_core_var_defs = [NSMutableArray array];
            [g_core_var_defs removeAllObjects];
            for (const struct lr_core_option_v2_def *d = defs; d && d->key; d++) {
                NSString *key = [NSString stringWithUTF8String:d->key];
                NSString *desc = d->desc ? [NSString stringWithUTF8String:d->desc] : key;
                NSMutableArray *vals = [NSMutableArray array];
                for (int i = 0; i < 128 && d->values[i].value; i++) {
                    [vals addObject:[NSString stringWithUTF8String:d->values[i].value]];
                }
                NSString *defVal = d->default_value ? [NSString stringWithUTF8String:d->default_value] : (vals.firstObject ?: @"");
                if (!g_core_vars[key]) g_core_vars[key] = defVal;
                [g_core_var_defs addObject:@{@"key": key, @"desc": desc, @"values": vals}];
            }
            [g_core_vars_lock unlock];
            return true;
        }
        default:
            return false;
    }
}

static void lr_video_refresh(const void *data, unsigned width, unsigned height, size_t pitch) {
    if (!data || width == 0 || height == 0 || !g_video_layer) return;

    size_t pixelCount = (size_t)width * (size_t)height;
    if (pixelCount > g_rgba_scratch_pixels) {
        free(g_rgba_scratch);
        g_rgba_scratch = (uint32_t *)malloc(pixelCount * sizeof(uint32_t));
        g_rgba_scratch_pixels = pixelCount;
    }
    if (!g_rgba_scratch) return;
    g_last_video_w = width;
    g_last_video_h = height;

    if (data == (const void *)(uintptr_t)-1 && g_hw_render_requested && g_gl_ctx) {
        [EAGLContext setCurrentContext:g_gl_ctx];
        if (g_hw_pixel_buffer && g_hw_cv_tex && g_use_metal && g_hw_fb_w == width && g_hw_fb_h == height) {
            static unsigned s_hw_frames = 0;
            static CFAbsoluteTime s_hw_t0 = 0;
            if (s_hw_frames == 0) {
                s_hw_t0 = CFAbsoluteTimeGetCurrent();
                lr_log([NSString stringWithFormat:@"[libretro-hw] First IOSurface Metal frame %ux%u (flip=%d)", width, height, (int)g_hw_cb.bottom_left_origin]);
            } else if ((s_hw_frames % 120) == 0) {
                CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
                double dt = now - s_hw_t0;
                double fps = dt > 0.01 ? (120.0 / dt) : 0.0;
                s_hw_t0 = now;
                lr_log([NSString stringWithFormat:@"[libretro-hw] %ux%u @ %.1f FPS", width, height, fps]);
            }
            s_hw_frames++;
            glFlush();
            zrpg_metal_draw_pixelbuffer(g_hw_pixel_buffer, width, height, g_shader_mode, g_hw_cb.bottom_left_origin ? 1 : 0);
            return;
        }
        if (g_hw_fb_w != width || g_hw_fb_h != height) {
            lr_hw_ensure_fbo(width, height);
            return;
        }
        glBindFramebuffer(GL_FRAMEBUFFER, g_hw_fbo);
        glReadPixels(0, 0, (GLsizei)width, (GLsizei)height, GL_RGBA, GL_UNSIGNED_BYTE, g_rgba_scratch);
        if (g_hw_cb.bottom_left_origin) {
            for (unsigned y = 0; y < height / 2; y++) {
                uint32_t *top = g_rgba_scratch + (size_t)y * width;
                uint32_t *bot = g_rgba_scratch + (size_t)(height - 1 - y) * width;
                for (unsigned x = 0; x < width; x++) {
                    uint32_t tmp = top[x];
                    top[x] = bot[x];
                    bot[x] = tmp;
                }
            }
        }
        if (g_use_metal) {
            zrpg_metal_draw_rgba(g_rgba_scratch, width, height, g_shader_mode);
        }
        lr_hw_ensure_fbo(width, height);
        return;
    }

    const uint8_t *srcBase = (const uint8_t *)data;
    if (g_pixel_format == 1) {
        for (unsigned y = 0; y < height; y++) {
            const uint32_t *row = (const uint32_t *)(srcBase + y * pitch);
            uint32_t *dst = g_rgba_scratch + (size_t)y * width;
            for (unsigned x = 0; x < width; x++) {
                uint32_t p = row[x];
                uint8_t r = (p >> 16) & 0xFF;
                uint8_t g = (p >> 8) & 0xFF;
                uint8_t b = p & 0xFF;
                dst[x] = (uint32_t)r | ((uint32_t)g << 8) | ((uint32_t)b << 16) | 0xFF000000u;
            }
        }
    } else {
        for (unsigned y = 0; y < height; y++) {
            const uint16_t *row = (const uint16_t *)(srcBase + y * pitch);
            uint32_t *dst = g_rgba_scratch + (size_t)y * width;
            for (unsigned x = 0; x < width; x++) {
                uint16_t p = row[x];
                uint8_t r = ((p >> 11) & 0x1F) * 255 / 31;
                uint8_t g = ((p >> 5) & 0x3F) * 255 / 63;
                uint8_t b = (p & 0x1F) * 255 / 31;
                dst[x] = (uint32_t)r | ((uint32_t)g << 8) | ((uint32_t)b << 16) | 0xFF000000u;
            }
        }
    }

    if (g_use_metal) {
        zrpg_metal_draw_rgba(g_rgba_scratch, width, height, g_shader_mode);
        return;
    }

    NSData *frameBytes = [NSData dataWithBytes:g_rgba_scratch length:pixelCount * 4];
    CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)frameBytes);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGImageRef cgImg = CGImageCreate(width, height, 8, 32, width * 4, cs,
                                     kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big,
                                     provider, NULL, false, kCGRenderingIntentDefault);
    CGColorSpaceRelease(cs);
    CGDataProviderRelease(provider);

    if (cgImg) {
        CALayer *layer = g_video_layer;
        dispatch_async(dispatch_get_main_queue(), ^{
            layer.contentsGravity = kCAGravityResizeAspect;
            layer.magnificationFilter = kCAFilterNearest;
            layer.contents = (__bridge id)cgImg;
            CGImageRelease(cgImg);
        });
    }
}

static void lr_audio_sample(int16_t left, int16_t right) {
    uint32_t w = g_ring_write;
    uint32_t r = g_ring_read;
    if ((w - r) < LR_RING_FRAMES) {
        uint32_t idx = w & (LR_RING_FRAMES - 1);
        const float inv = (1.0f / 32768.0f) * g_audio_gain;
        g_ring_left[idx] = left * inv;
        g_ring_right[idx] = right * inv;
        g_ring_write = w + 1;
    }
}

static size_t lr_audio_batch(const int16_t *data, size_t frames) {
    if (!data || frames == 0) return frames;
    uint32_t w = g_ring_write;
    uint32_t r = g_ring_read;
    const float inv = (1.0f / 32768.0f) * g_audio_gain;
    for (size_t i = 0; i < frames; i++) {
        if ((w - r) >= LR_RING_FRAMES) break;
        uint32_t idx = w & (LR_RING_FRAMES - 1);
        g_ring_left[idx] = data[i * 2] * inv;
        g_ring_right[idx] = data[i * 2 + 1] * inv;
        w++;
    }
    g_ring_write = w;
    return frames;
}

static void lr_input_poll(void) {}

static int16_t lr_input_state(unsigned port, unsigned device, unsigned index, unsigned id) {
    if (port < 2 && device == 1) { // RETRO_DEVICE_JOYPAD
        if (id == 256) { // RETRO_DEVICE_ID_JOYPAD_MASK
            int16_t mask = 0;
            for (int i = 0; i < 16; i++) {
                if (g_joypad_state[port][i]) mask |= (1 << i);
            }
            return mask;
        }
        if (id < 16) return g_joypad_state[port][id];
    }
    if (port < 2 && device == 5 && index < 2 && id < 2) { // RETRO_DEVICE_ANALOG
        return g_analog_state[port][index][id];
    }
    if (port == 0 && device == 6 && index == 0) { // RETRO_DEVICE_POINTER
        if (id == 0) return g_pointer_x;
        if (id == 1) return g_pointer_y;
        if (id == 2) return g_pointer_down ? 1 : 0;
    }
    return 0;
}
#endif

int zrpg_libretro_run_rom(const char *romPath, const char *saveFolderPath, const char *coreHint) {
    if (!romPath || strlen(romPath) == 0) {
        NSLog(@"[PocketRealm / libretro] Invalid ROM path");
        return -1;
    }

    NSLog(@"[PocketRealm / libretro] Launching ROM: %s (core: %s, saves: %s)",
          romPath,
          coreHint ? coreHint : "auto",
          saveFolderPath ? saveFolderPath : "(default)");

#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    LibretroCoreAPI core = select_core(coreHint, romPath);
    lr_log([NSString stringWithFormat:@"[libretro] Launching %s with %s (metal=%d)",
            [NSString stringWithUTF8String:romPath].lastPathComponent.UTF8String,
            core.displayName,
            (int)g_use_metal]);

    g_save_dir = saveFolderPath ? [NSString stringWithUTF8String:saveFolderPath] : NSTemporaryDirectory();
    NSString *docsDir = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *biosDir = [docsDir stringByAppendingPathComponent:@"BIOS"];
    [[NSFileManager defaultManager] createDirectoryAtPath:biosDir withIntermediateDirectories:YES attributes:nil error:nil];
    NSString *bundledDolphinSys = [[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:@"dolphin-emu/Sys"];
    NSString *dstDolphinDir = [biosDir stringByAppendingPathComponent:@"dolphin-emu"];
    NSString *dstDolphinSys = [dstDolphinDir stringByAppendingPathComponent:@"Sys"];
    if ([[NSFileManager defaultManager] fileExistsAtPath:bundledDolphinSys] &&
        ![[NSFileManager defaultManager] fileExistsAtPath:dstDolphinSys]) {
        [[NSFileManager defaultManager] createDirectoryAtPath:dstDolphinDir withIntermediateDirectories:YES attributes:nil error:nil];
        [[NSFileManager defaultManager] copyItemAtPath:bundledDolphinSys toPath:dstDolphinSys error:nil];
    }
    NSString *bundledPPSSPP = [[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:@"PPSSPP"];
    NSString *dstPPSSPP = [biosDir stringByAppendingPathComponent:@"PPSSPP"];
    if ([[NSFileManager defaultManager] fileExistsAtPath:bundledPPSSPP] &&
        ![[NSFileManager defaultManager] fileExistsAtPath:dstPPSSPP]) {
        [[NSFileManager defaultManager] copyItemAtPath:bundledPPSSPP toPath:dstPPSSPP error:nil];
    }
    g_system_dir = biosDir;
    core.set_environment(lr_environment);
    core.set_video_refresh(lr_video_refresh);
    core.set_audio_sample(lr_audio_sample);
    core.set_audio_sample_batch(lr_audio_batch);
    core.set_input_poll(lr_input_poll);
    core.set_input_state(lr_input_state);
    core.init();

    struct retro_game_info info;
    memset(&info, 0, sizeof(info));
    info.path = romPath;
    if (!core.load_game(&info)) {
        NSLog(@"[PocketRealm / libretro] load_game failed for %s", romPath);
        core.deinit();
        return -2;
    }

    struct retro_system_av_info av;
    memset(&av, 0, sizeof(av));
    core.get_system_av_info(&av);
    if (g_hw_render_requested) {
        lr_hw_ensure_fbo(av.geometry.base_width, av.geometry.base_height);
        if (g_hw_cb.context_reset) {
            [EAGLContext setCurrentContext:g_gl_ctx];
            g_hw_cb.context_reset();
        }
    }
    lr_setup_audio(av.timing.sample_rate);
    double framePeriod = (av.timing.fps > 10.0) ? (1.0 / av.timing.fps) : (1.0 / 60.0);
    pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE, 0);

    g_libretro_running = true;
    g_pending_save_slot = -1;
    g_pending_load_slot = -1;
    g_pending_reset = false;
    g_rewinding = false;
    if (!g_core_vars_lock) g_core_vars_lock = [[NSLock alloc] init];
    if (!g_cheat_lock) g_cheat_lock = [[NSLock alloc] init];
    if (!g_pending_cheats) g_pending_cheats = [NSMutableArray array];
    NSMutableArray<NSData *> *rewindRing = [NSMutableArray array];
    size_t rewindTotalBytes = 0;
    const size_t kMaxRewindBytes = 48 * 1024 * 1024;
    const NSUInteger kMaxRewindSnapshots = 120;
    uint64_t frameCounter = 0;

    CFTimeInterval nextFrameTime = CACurrentMediaTime();
    while (g_libretro_running) {
        if (g_pending_reset) {
            g_pending_reset = false;
            if (core.reset) core.reset();
        }
        if (g_pending_cheat_reset) {
            g_pending_cheat_reset = false;
            if (core.cheat_reset) core.cheat_reset();
        }
        [g_cheat_lock lock];
        NSArray *cheatsToApply = g_pending_cheats.count > 0 ? [g_pending_cheats copy] : nil;
        [g_pending_cheats removeAllObjects];
        [g_cheat_lock unlock];
        if (cheatsToApply && core.cheat_set) {
            for (NSDictionary *ch in cheatsToApply) {
                unsigned idx = [ch[@"index"] unsignedIntValue];
                bool en = [ch[@"enabled"] boolValue];
                NSString *code = ch[@"code"];
                core.cheat_set(idx, en, code.UTF8String);
            }
        }
        int loadSlot = g_pending_load_slot;
        if (loadSlot >= 0) {
            g_pending_load_slot = -1;
            NSString *path = [g_save_dir stringByAppendingPathComponent:[NSString stringWithFormat:@"state_slot_%d.state", loadSlot]];
            NSData *stateData = [NSData dataWithContentsOfFile:path];
            if (stateData && core.unserialize) {
                core.unserialize(stateData.bytes, (size_t)stateData.length);
            }
        }
        if (g_paused && !atomic_exchange(&g_step_once, false)) {
            usleep(16000);
            nextFrameTime = CACurrentMediaTime();
            continue;
        }
        if (g_rewinding && rewindRing.count > 0 && core.unserialize) {
            NSData *snap = rewindRing.lastObject;
            [rewindRing removeLastObject];
            rewindTotalBytes -= snap.length;
            core.unserialize(snap.bytes, (size_t)snap.length);
            core.run();
        } else {
            core.run();
            frameCounter++;
            if ((frameCounter % 4) == 0 && core.serialize_size && core.serialize) {
                size_t sz = core.serialize_size();
                if (sz > 0 && sz <= 8 * 1024 * 1024) {
                    void *buf = malloc(sz);
                    if (buf && core.serialize(buf, sz)) {
                        NSData *snap = [NSData dataWithBytesNoCopy:buf length:sz freeWhenDone:YES];
                        [rewindRing addObject:snap];
                        rewindTotalBytes += sz;
                        while (rewindRing.count > kMaxRewindSnapshots || rewindTotalBytes > kMaxRewindBytes) {
                            NSData *oldest = rewindRing.firstObject;
                            [rewindRing removeObjectAtIndex:0];
                            rewindTotalBytes -= oldest.length;
                        }
                    } else {
                        free(buf);
                    }
                }
            }
        }
        int saveSlot = g_pending_save_slot;
        if (saveSlot >= 0) {
            g_pending_save_slot = -1;
            size_t sz = core.serialize_size ? core.serialize_size() : 0;
            if (sz > 0 && core.serialize) {
                void *buf = malloc(sz);
                if (buf && core.serialize(buf, sz)) {
                    NSString *path = [g_save_dir stringByAppendingPathComponent:[NSString stringWithFormat:@"state_slot_%d.state", saveSlot]];
                    [[NSData dataWithBytesNoCopy:buf length:sz freeWhenDone:YES] writeToFile:path atomically:YES];
                    if (g_rgba_scratch && g_last_video_w > 0 && g_last_video_h > 0) {
                        size_t thumbBytes = (size_t)g_last_video_w * (size_t)g_last_video_h * 4;
                        NSData *rgbaData = [NSData dataWithBytes:g_rgba_scratch length:thumbBytes];
                        CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)rgbaData);
                        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
                        CGImageRef cgImg = CGImageCreate(g_last_video_w, g_last_video_h, 8, 32, g_last_video_w * 4, cs,
                                                         kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big,
                                                         provider, NULL, false, kCGRenderingIntentDefault);
                        if (cgImg) {
                            UIImage *uiImg = [UIImage imageWithCGImage:cgImg];
                            NSData *png = UIImagePNGRepresentation(uiImg);
                            if (png) {
                                NSString *pngPath = [g_save_dir stringByAppendingPathComponent:[NSString stringWithFormat:@"state_slot_%d.png", saveSlot]];
                                [png writeToFile:pngPath atomically:YES];
                            }
                            CGImageRelease(cgImg);
                        }
                        CGColorSpaceRelease(cs);
                        CGDataProviderRelease(provider);
                    }
                } else {
                    free(buf);
                }
            }
        }
        double spd = g_speed_multiplier;
        if (spd < 1.0) spd = 1.0;
        double effectivePeriod = framePeriod / spd;
        nextFrameTime += effectivePeriod;
        CFTimeInterval now = CACurrentMediaTime();
        CFTimeInterval remaining = nextFrameTime - now;
        if (remaining > 0.0005) {
            usleep((useconds_t)(remaining * 1000000.0));
        } else if (remaining < -effectivePeriod * 3.0) {
            nextFrameTime = now; // Prevent spiral of death on heavy scenes
        }
    }

    lr_teardown_audio();
    lr_hw_teardown();
    core.unload_game();
    core.deinit();
    if (g_rgba_scratch) {
        free(g_rgba_scratch);
        g_rgba_scratch = NULL;
        g_rgba_scratch_pixels = 0;
    }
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

void zrpg_libretro_send_button_port(int port, int down, const char *code) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    if (!code || port < 0 || port > 1) return;
    int16_t val = down ? 1 : 0;
    if (strcmp(code, "KeyZ") == 0)            g_joypad_state[port][8] = val;  // A / Circle
    else if (strcmp(code, "KeyX") == 0)       g_joypad_state[port][0] = val;  // B / Cross
    else if (strcmp(code, "KeyA") == 0)       g_joypad_state[port][9] = val;  // X / Triangle
    else if (strcmp(code, "KeyS") == 0)       g_joypad_state[port][1] = val;  // Y / Square
    else if (strcmp(code, "ShiftLeft") == 0)  g_joypad_state[port][2] = val;  // SELECT
    else if (strcmp(code, "Enter") == 0)      g_joypad_state[port][3] = val;  // START
    else if (strcmp(code, "ArrowUp") == 0)    g_joypad_state[port][4] = val;  // UP
    else if (strcmp(code, "ArrowDown") == 0)  g_joypad_state[port][5] = val;  // DOWN
    else if (strcmp(code, "ArrowLeft") == 0)  g_joypad_state[port][6] = val;  // LEFT
    else if (strcmp(code, "ArrowRight") == 0) g_joypad_state[port][7] = val;  // RIGHT
    else if (strcmp(code, "KeyQ") == 0)       g_joypad_state[port][10] = val; // L1
    else if (strcmp(code, "KeyW") == 0)       g_joypad_state[port][11] = val; // R1
    else if (strcmp(code, "KeyE") == 0)       g_joypad_state[port][12] = val; // L2
    else if (strcmp(code, "KeyR") == 0)       g_joypad_state[port][13] = val; // R2
#else
    (void)port; (void)down; (void)code;
#endif
}

void zrpg_libretro_send_button(int down, const char *code) {
    zrpg_libretro_send_button_port(0, down, code);
}

void zrpg_libretro_set_analog_port(int port, int index, int x, int y) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    if (port < 0 || port > 1 || index < 0 || index > 1) return;
    g_analog_state[port][index][0] = (int16_t)(x < -32767 ? -32767 : (x > 32767 ? 32767 : x));
    g_analog_state[port][index][1] = (int16_t)(y < -32767 ? -32767 : (y > 32767 ? 32767 : y));
#else
    (void)port; (void)index; (void)x; (void)y;
#endif
}

void zrpg_libretro_set_analog(int index, int x, int y) {
    zrpg_libretro_set_analog_port(0, index, x, y);
}

void zrpg_libretro_set_paused(int paused) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    g_paused = (paused != 0);
#else
    (void)paused;
#endif
}

void zrpg_libretro_step_frame(void) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    g_paused = true;
    g_step_once = true;
#endif
}

void zrpg_libretro_set_volume(float gain) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    g_audio_gain = gain < 0.0f ? 0.0f : (gain > 2.0f ? 2.0f : gain);
#else
    (void)gain;
#endif
}

void zrpg_libretro_set_speed(double multiplier) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    g_speed_multiplier = multiplier < 1.0 ? 1.0 : (multiplier > 4.0 ? 4.0 : multiplier);
#else
    (void)multiplier;
#endif
}

int zrpg_libretro_save_state(int slot) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    if (!g_libretro_running || slot < 0) return -1;
    g_pending_save_slot = slot;
    return 0;
#else
    (void)slot;
    return -1;
#endif
}

int zrpg_libretro_load_state(int slot) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    if (!g_libretro_running || slot < 0) return -1;
    g_pending_load_slot = slot;
    return 0;
#else
    (void)slot;
    return -1;
#endif
}

void zrpg_libretro_reset(void) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    g_pending_reset = true;
#endif
}

void zrpg_libretro_set_pointer(int down, int x, int y) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    g_pointer_down = (down != 0);
    g_pointer_x = (int16_t)(x < -32767 ? -32767 : (x > 32767 ? 32767 : x));
    g_pointer_y = (int16_t)(y < -32767 ? -32767 : (y > 32767 ? 32767 : y));
#else
    (void)down; (void)x; (void)y;
#endif
}

void zrpg_libretro_set_rewinding(int active) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    g_rewinding = (active != 0);
#else
    (void)active;
#endif
}

void zrpg_libretro_set_cheat(unsigned index, int enabled, const char *code) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    if (!code) return;
    if (!g_cheat_lock) g_cheat_lock = [[NSLock alloc] init];
    if (!g_pending_cheats) g_pending_cheats = [NSMutableArray array];
    [g_cheat_lock lock];
    [g_pending_cheats addObject:@{
        @"index": @(index),
        @"enabled": @(enabled != 0),
        @"code": [NSString stringWithUTF8String:code] ?: @""
    }];
    [g_cheat_lock unlock];
#else
    (void)index; (void)enabled; (void)code;
#endif
}

void zrpg_libretro_reset_cheats(void) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    g_pending_cheat_reset = true;
#endif
}

const char *zrpg_libretro_get_options_json(void) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    static NSString *g_cached_json = @"[]";
    [g_core_vars_lock lock];
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *def in g_core_var_defs) {
        NSString *key = def[@"key"];
        NSString *val = g_core_vars[key] ?: @"";
        [out addObject:@{
            @"key": key,
            @"desc": def[@"desc"] ?: key,
            @"value": val,
            @"values": def[@"values"] ?: @[]
        }];
    }
    [g_core_vars_lock unlock];
    NSData *data = [NSJSONSerialization dataWithJSONObject:out options:0 error:nil];
    if (data) {
        g_cached_json = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] ?: @"[]";
    }
    return g_cached_json.UTF8String;
#else
    return "[]";
#endif
}

void zrpg_libretro_set_option(const char *key, const char *value) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    if (!key || !value) return;
    if (!g_core_vars_lock) g_core_vars_lock = [[NSLock alloc] init];
    [g_core_vars_lock lock];
    if (!g_core_vars) g_core_vars = [NSMutableDictionary dictionary];
    g_core_vars[[NSString stringWithUTF8String:key]] = [NSString stringWithUTF8String:value];
    [g_core_vars_lock unlock];
    g_core_vars_dirty = true;
#else
    (void)key; (void)value;
#endif
}

void zrpg_libretro_set_resolution_scale(int scale) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    int s = scale < 1 ? 1 : (scale > 4 ? 4 : scale);
    if (!g_core_vars_lock) g_core_vars_lock = [[NSLock alloc] init];
    [g_core_vars_lock lock];
    if (!g_core_vars) g_core_vars = [NSMutableDictionary dictionary];
    NSString *dolphinVal = s == 1 ? @"1x (640x528)" : (s == 2 ? @"2x (1280x1056)" : (s == 3 ? @"3x (1920x1584)" : @"4x (2560x2112)"));
    NSString *pspVal = s == 1 ? @"480x272" : (s == 2 ? @"960x544" : (s == 3 ? @"1440x816" : @"1920x1080"));
    NSString *n64Wide = s == 1 ? @"640x360" : (s == 2 ? @"960x540" : (s == 3 ? @"1280x720" : @"1920x1080"));
    NSString *n64Std = s == 1 ? @"640x480" : (s == 2 ? @"960x720" : (s == 3 ? @"1280x960" : @"1920x1440"));
    NSString *dcVal = s == 1 ? @"640x480" : (s == 2 ? @"1280x960" : @"1920x1440");
    NSString *xVal = [NSString stringWithFormat:@"%dx", s];
    g_core_vars[@"dolphin_efb_scale"] = dolphinVal;
    g_core_vars[@"ppsspp_internal_resolution"] = pspVal;
    g_core_vars[@"mupen64plus-169screensize"] = n64Wide;
    g_core_vars[@"mupen64plus-43screensize"] = n64Std;
    g_core_vars[@"pcsx_rearmed_neon_enhancement_enable"] = s > 1 ? @"enabled" : @"disabled";
    g_core_vars[@"flycast_internal_resolution"] = dcVal;
    g_core_vars[@"citra_resolution_factor"] = xVal;
    g_core_vars[@"play_resolution"] = xVal;
    g_core_vars[@"melonds_opengl_resolution"] = xVal;
    [g_core_vars_lock unlock];
    g_core_vars_dirty = true;
#else
    (void)scale;
#endif
}

void zrpg_libretro_set_rumble_callback(zrpg_rumble_callback_t cb) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    g_rumble_cb = cb;
#else
    (void)cb;
#endif
}

void zrpg_libretro_set_ra_credentials(const char *username, const char *apiToken) {
    g_ra_user = username ? [NSString stringWithUTF8String:username] : nil;
    g_ra_token = apiToken ? [NSString stringWithUTF8String:apiToken] : nil;
}

void zrpg_libretro_set_ra_callback(zrpg_ra_unlock_callback_t cb) {
    g_ra_cb = cb;
}
