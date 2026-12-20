#import "MKXPZBridge.h"
#import <Foundation/Foundation.h>

// Objective-C++ entry bridge for embedding mkxp-z static library inside ZRpg Play.
// Once libmkxp-z.a is linked into the app target, replace the stub below with the
// real mkxp-z `rgss_main` / SDL_UIKitRunApp invocation.

int zrpg_mkxpz_run_game(const char *gameFolderPath, const char *saveFolderPath) {
    NSLog(@"[ZRpg Play / mkxp-z] Ready to launch: %s (saves: %s)",
          gameFolderPath ? gameFolderPath : "(null)",
          saveFolderPath ? saveFolderPath : "(null)");
    return 0;
}

void zrpg_mkxpz_stop(void) {
    NSLog(@"[ZRpg Play / mkxp-z] Stop requested");
}
