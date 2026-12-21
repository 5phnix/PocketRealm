#import "LibretroBridge.h"
#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <QuartzCore/QuartzCore.h>
#import <stdbool.h>
#import <stdint.h>
#import <string.h>

static __weak CALayer *g_video_layer = nil;

void zrpg_libretro_set_video_layer(void *caLayerPtr) {
    if (!caLayerPtr) {
        g_video_layer = nil;
        return;
    }
    g_video_layer = (__bridge CALayer *)caLayerPtr;
}

#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
// Minimal libretro C ABI declarations for static iOS core linking (mGBA / Snes9x / PCSX-ReARMed)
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
#ifdef __cplusplus
}
#endif

static bool g_libretro_running = false;
static int16_t g_joypad_state[16] = {0};
static NSString *g_save_dir = nil;
static unsigned g_pixel_format = 2; // 0=0RGB1555, 1=XRGB8888, 2=RGB565

static AVAudioEngine *g_audio_engine = nil;
static AVAudioPlayerNode *g_audio_player = nil;
static AVAudioFormat *g_audio_format = nil;
static uint32_t *g_rgba_scratch = NULL;
static size_t g_rgba_scratch_pixels = 0;

static void lr_setup_audio(double sampleRate) {
    if (sampleRate < 8000 || sampleRate > 96000) sampleRate = 32768.0;
    @autoreleasepool {
        AVAudioSession *session = [AVAudioSession sharedInstance];
        [session setCategory:AVAudioSessionCategoryPlayback error:nil];
        [session setActive:YES error:nil];

        g_audio_engine = [[AVAudioEngine alloc] init];
        g_audio_player = [[AVAudioPlayerNode alloc] init];
        g_audio_format = [[AVAudioFormat alloc] initStandardFormatWithSampleRate:sampleRate channels:2];
        [g_audio_engine attachNode:g_audio_player];
        [g_audio_engine connect:g_audio_player to:g_audio_engine.mainMixerNode format:g_audio_format];
        NSError *err = nil;
        if ([g_audio_engine startAndReturnError:&err]) {
            [g_audio_player play];
        } else {
            NSLog(@"[PocketRealm / libretro] AVAudioEngine failed: %@", err.localizedDescription);
        }
    }
}

static void lr_teardown_audio(void) {
    if (g_audio_player) {
        [g_audio_player stop];
        g_audio_player = nil;
    }
    if (g_audio_engine) {
        [g_audio_engine stop];
        g_audio_engine = nil;
    }
    g_audio_format = nil;
}

static bool lr_environment(unsigned cmd, void *data) {
    if (!data) return false;
    switch (cmd) {
        case 9:  // RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY
        case 31: // RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY
            if (g_save_dir) {
                *(const char **)data = g_save_dir.UTF8String;
                return true;
            }
            return false;
        case 10: // RETRO_ENVIRONMENT_SET_PIXEL_FORMAT
            g_pixel_format = *(const unsigned *)data;
            return true;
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

    const uint8_t *srcBase = (const uint8_t *)data;
    if (g_pixel_format == 1) {
        // XRGB8888 -> RGBA8888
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
        // RGB565 (mGBA default) -> RGBA8888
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
    (void)left; (void)right;
}

static size_t lr_audio_batch(const int16_t *data, size_t frames) {
    if (!data || frames == 0 || !g_audio_player || !g_audio_format) return frames;
    AVAudioPCMBuffer *buf = [[AVAudioPCMBuffer alloc] initWithPCMFormat:g_audio_format frameCapacity:(AVAudioFrameCount)frames];
    if (!buf) return frames;
    buf.frameLength = (AVAudioFrameCount)frames;
    float *left = buf.floatChannelData[0];
    float *right = buf.floatChannelData[1];
    const float inv = 1.0f / 32768.0f;
    for (size_t i = 0; i < frames; i++) {
        left[i] = data[i * 2] * inv;
        right[i] = data[i * 2 + 1] * inv;
    }
    [g_audio_player scheduleBuffer:buf completionHandler:nil];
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

    struct retro_system_av_info av;
    memset(&av, 0, sizeof(av));
    retro_get_system_av_info(&av);
    lr_setup_audio(av.timing.sample_rate);
    double targetUs = (av.timing.fps > 10.0) ? (1000000.0 / av.timing.fps) : 16666.0;

    g_libretro_running = true;
    while (g_libretro_running) {
        retro_run();
        usleep((useconds_t)targetUs);
    }

    lr_teardown_audio();
    retro_unload_game();
    retro_deinit();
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

void zrpg_libretro_send_button(int down, const char *code) {
#if defined(ZRPG_HAS_LIBRETRO) && ZRPG_HAS_LIBRETRO
    if (!code) return;
    int16_t val = down ? 1 : 0;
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
