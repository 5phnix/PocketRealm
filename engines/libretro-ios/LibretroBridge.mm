#import "LibretroBridge.h"
#import <Foundation/Foundation.h>
#import <string.h>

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
    // Future hook: initialize retro_set_* callbacks and call retro_load_game().
    NSLog(@"[PocketRealm / libretro] Frontend hook active.");
    return 0;
#else
    NSLog(@"[PocketRealm / libretro] No libretro core linked in this build target yet.");
    return -3;
#endif
}

void zrpg_libretro_stop(void) {
    NSLog(@"[PocketRealm / libretro] Stop requested");
}

void zrpg_libretro_send_button(int down, const char *code) {
    (void)down;
    (void)code;
}
