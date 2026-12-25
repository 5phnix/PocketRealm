#ifndef CoreRegistry_h
#define CoreRegistry_h

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Function-pointer table for multi-core libretro static linking.
/// Prefixing each core's symbols (`pcsx_retro_*`, `mgba_retro_*`, `snes9x_retro_*`, `fceumm_retro_*`)
/// lets multiple console cores coexist inside a single iOS IPA with zero duplicate symbols.
typedef struct LibretroCoreAPI {
    const char *id;
    const char *displayName;
    void (*set_environment)(bool (*)(unsigned, void *));
    void (*set_video_refresh)(void (*)(const void *, unsigned, unsigned, size_t));
    void (*set_audio_sample)(void (*)(int16_t, int16_t));
    void (*set_audio_sample_batch)(size_t (*)(const int16_t *, size_t));
    void (*set_input_poll)(void (*)(void));
    void (*set_input_state)(int16_t (*)(unsigned, unsigned, unsigned, unsigned));
    void (*init)(void);
    void (*deinit)(void);
    bool (*load_game)(const void *gameInfo);
    void (*unload_game)(void);
    void (*get_system_av_info)(void *avInfo);
    void (*run)(void);
    size_t (*serialize_size)(void);
    bool (*serialize)(void *data, size_t size);
    bool (*unserialize)(const void *data, size_t size);
    void (*reset)(void);
    void (*cheat_reset)(void);
    void (*cheat_set)(unsigned index, bool enabled, const char *code);
} LibretroCoreAPI;

#ifdef __cplusplus
}
#endif

#endif /* CoreRegistry_h */
