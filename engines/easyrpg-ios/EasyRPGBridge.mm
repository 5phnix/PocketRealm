#import "EasyRPGBridge.h"
#import <Foundation/Foundation.h>
#import <string.h>

#if defined(ZRPG_HAS_EASYRPG) && ZRPG_HAS_EASYRPG
#include <SDL.h>
extern "C" int easyrpg_main(int argc, char *argv[]);
#endif

int zrpg_easyrpg_run_game(const char *gameFolderPath, const char *saveFolderPath) {
    if (!gameFolderPath || strlen(gameFolderPath) == 0) {
        NSLog(@"[PocketRealm / EasyRPG] Invalid game folder path");
        return -1;
    }

    NSLog(@"[PocketRealm / EasyRPG] Launching: %s (saves: %s)",
          gameFolderPath,
          saveFolderPath ? saveFolderPath : "(default)");

#if defined(ZRPG_HAS_EASYRPG) && ZRPG_HAS_EASYRPG
    const char *args[] = {
        "easyrpg-player",
        "--project-path", gameFolderPath,
        "--save-path", saveFolderPath ? saveFolderPath : gameFolderPath
    };
    return easyrpg_main(5, (char **)args);
#else
    NSLog(@"[PocketRealm / EasyRPG] Not linked in this build target yet.");
    return -3;
#endif
}

void zrpg_easyrpg_stop(void) {
#if defined(ZRPG_HAS_EASYRPG) && ZRPG_HAS_EASYRPG
    SDL_Event quitEv;
    memset(&quitEv, 0, sizeof(quitEv));
    quitEv.type = SDL_QUIT;
    SDL_PushEvent(&quitEv);
#endif
    NSLog(@"[PocketRealm / EasyRPG] Stop requested");
}

void zrpg_easyrpg_send_key(int down, const char *code) {
#if defined(ZRPG_HAS_EASYRPG) && ZRPG_HAS_EASYRPG
    if (!code) return;
    SDL_Scancode sc = SDL_SCANCODE_UNKNOWN;
    if (strcmp(code, "ArrowUp") == 0)     sc = SDL_SCANCODE_UP;
    else if (strcmp(code, "ArrowDown") == 0)   sc = SDL_SCANCODE_DOWN;
    else if (strcmp(code, "ArrowLeft") == 0)   sc = SDL_SCANCODE_LEFT;
    else if (strcmp(code, "ArrowRight") == 0)  sc = SDL_SCANCODE_RIGHT;
    else if (strcmp(code, "Enter") == 0)       sc = SDL_SCANCODE_RETURN;
    else if (strcmp(code, "Escape") == 0)      sc = SDL_SCANCODE_ESCAPE;
    else if (strcmp(code, "Space") == 0)       sc = SDL_SCANCODE_SPACE;
    else if (strcmp(code, "ShiftLeft") == 0)   sc = SDL_SCANCODE_LSHIFT;
    else if (strcmp(code, "KeyZ") == 0)        sc = SDL_SCANCODE_Z;
    else if (strcmp(code, "KeyX") == 0)        sc = SDL_SCANCODE_X;
    if (sc == SDL_SCANCODE_UNKNOWN) return;

    SDL_Event ev;
    memset(&ev, 0, sizeof(ev));
    ev.type = down ? SDL_KEYDOWN : SDL_KEYUP;
    ev.key.state = down ? SDL_PRESSED : SDL_RELEASED;
    ev.key.keysym.scancode = sc;
    ev.key.keysym.sym = SDL_GetKeyFromScancode(sc);
    SDL_PushEvent(&ev);
#else
    (void)down;
    (void)code;
#endif
}
