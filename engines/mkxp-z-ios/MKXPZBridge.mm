#import "MKXPZBridge.h"
#import <Foundation/Foundation.h>

#if defined(ZRPG_HAS_MKXPZ) && ZRPG_HAS_MKXPZ
extern "C" int mkxpz_main(int argc, char *argv[]);
#endif

static volatile BOOL gMKXPZStopRequested = NO;

int zrpg_mkxpz_run_game(const char *gameFolderPath, const char *saveFolderPath) {
    if (!gameFolderPath || strlen(gameFolderPath) == 0) {
        NSLog(@"[ZRpg Play / mkxp-z] Invalid game folder path");
        return -1;
    }

    gMKXPZStopRequested = NO;
    NSLog(@"[ZRpg Play / mkxp-z] Launching: %s (saves: %s)",
          gameFolderPath,
          saveFolderPath ? saveFolderPath : "(default)");

#if defined(ZRPG_HAS_MKXPZ) && ZRPG_HAS_MKXPZ
    // Ensure mkxp-z boots inside the selected game folder (workdir_current=true)
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *gamePath = [NSString stringWithUTF8String:gameFolderPath];
    if (![fm changeCurrentDirectoryPath:gamePath]) {
        NSLog(@"[ZRpg Play / mkxp-z] Failed to chdir to %@", gamePath);
        return -2;
    }

    char *argv[] = { (char *)"mkxp-z", nullptr };
    int rc = mkxpz_main(1, argv);
    NSLog(@"[ZRpg Play / mkxp-z] Exited with code %d", rc);
    return rc;
#else
    NSLog(@"[ZRpg Play / mkxp-z] Not linked in this build target (e.g. iOS Simulator).");
    return -3;
#endif
}

void zrpg_mkxpz_stop(void) {
    gMKXPZStopRequested = YES;
    NSLog(@"[ZRpg Play / mkxp-z] Stop requested");
}
