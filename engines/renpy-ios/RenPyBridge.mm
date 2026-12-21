#import "RenPyBridge.h"
#import <Foundation/Foundation.h>
#import <string.h>

#if defined(ZRPG_HAS_RENPY) && ZRPG_HAS_RENPY
#include <Python.h>
#include <SDL.h>

static SDL_Scancode renpy_scancode_for_code(const char *code) {
    if (!code) return SDL_SCANCODE_UNKNOWN;
    if (strcmp(code, "ArrowUp") == 0)     return SDL_SCANCODE_UP;
    if (strcmp(code, "ArrowDown") == 0)   return SDL_SCANCODE_DOWN;
    if (strcmp(code, "ArrowLeft") == 0)   return SDL_SCANCODE_LEFT;
    if (strcmp(code, "ArrowRight") == 0)  return SDL_SCANCODE_RIGHT;
    if (strcmp(code, "Enter") == 0)       return SDL_SCANCODE_RETURN;
    if (strcmp(code, "Escape") == 0)      return SDL_SCANCODE_ESCAPE;
    if (strcmp(code, "Space") == 0)       return SDL_SCANCODE_SPACE;
    if (strcmp(code, "ControlLeft") == 0) return SDL_SCANCODE_LCTRL;
    if (strcmp(code, "ShiftLeft") == 0)   return SDL_SCANCODE_LSHIFT;
    if (strcmp(code, "PageUp") == 0)      return SDL_SCANCODE_PAGEUP;
    if (strcmp(code, "PageDown") == 0)    return SDL_SCANCODE_PAGEDOWN;
    if (strncmp(code, "Key", 3) == 0 && code[3] >= 'A' && code[3] <= 'Z' && code[4] == '\0') {
        return (SDL_Scancode)(SDL_SCANCODE_A + (code[3] - 'A'));
    }
    return SDL_SCANCODE_UNKNOWN;
}
#endif

int zrpg_renpy_run_game(const char *gameFolderPath, const char *saveFolderPath) {
    if (!gameFolderPath || strlen(gameFolderPath) == 0) {
        NSLog(@"[PocketRealm / Ren'Py] Invalid game folder path");
        return -1;
    }

    NSLog(@"[PocketRealm / Ren'Py] Launching: %s (saves: %s)",
          gameFolderPath,
          saveFolderPath ? saveFolderPath : "(default)");

#if defined(ZRPG_HAS_RENPY) && ZRPG_HAS_RENPY
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *gamePath = [NSString stringWithUTF8String:gameFolderPath];
    if (![fm changeCurrentDirectoryPath:gamePath]) {
        NSLog(@"[PocketRealm / Ren'Py] Failed to chdir to %@", gamePath);
        return -2;
    }

    if (!Py_IsInitialized()) {
        Py_Initialize();
    }

    NSString *bootScript = [NSString stringWithFormat:
        @"import sys, os\n"
        @"base = r'''%@'''\n"
        @"if base not in sys.path: sys.path.insert(0, base)\n"
        @"os.environ['RENPY_SAVE_DIRECTORY'] = r'''%@'''\n"
        @"os.environ['RENPY_MOBILE_PLATFORM'] = 'ios'\n"
        @"import renpy.bootstrap\n"
        @"renpy.bootstrap.bootstrap(base)\n",
        gamePath,
        saveFolderPath ? [NSString stringWithUTF8String:saveFolderPath] : [gamePath stringByAppendingPathComponent:@"Saves"]
    ];

    int rc = PyRun_SimpleString(bootScript.UTF8String);
    NSLog(@"[PocketRealm / Ren'Py] Exited with code %d", rc);
    return rc;
#else
    NSLog(@"[PocketRealm / Ren'Py] Not linked in this build target yet.");
    return -3;
#endif
}

void zrpg_renpy_stop(void) {
#if defined(ZRPG_HAS_RENPY) && ZRPG_HAS_RENPY
    SDL_Event quitEv;
    memset(&quitEv, 0, sizeof(quitEv));
    quitEv.type = SDL_QUIT;
    SDL_PushEvent(&quitEv);
#endif
    NSLog(@"[PocketRealm / Ren'Py] Stop requested");
}

void zrpg_renpy_send_key(int down, const char *code) {
#if defined(ZRPG_HAS_RENPY) && ZRPG_HAS_RENPY
    SDL_Scancode sc = renpy_scancode_for_code(code);
    if (sc == SDL_SCANCODE_UNKNOWN) return;
    SDL_Event ev;
    memset(&ev, 0, sizeof(ev));
    ev.type = down ? SDL_KEYDOWN : SDL_KEYUP;
    ev.key.state = down ? SDL_PRESSED : SDL_RELEASED;
    ev.key.repeat = 0;
    ev.key.keysym.scancode = sc;
    ev.key.keysym.sym = SDL_GetKeyFromScancode(sc);
    ev.key.keysym.mod = KMOD_NONE;
    SDL_PushEvent(&ev);
#else
    (void)down;
    (void)code;
#endif
}

void zrpg_renpy_send_touch(int phase, float x, float y) {
#if defined(ZRPG_HAS_RENPY) && ZRPG_HAS_RENPY
    SDL_Event ev;
    memset(&ev, 0, sizeof(ev));
    if (phase == 0) ev.type = SDL_FINGERDOWN;
    else if (phase == 1) ev.type = SDL_FINGERMOTION;
    else ev.type = SDL_FINGERUP;
    ev.tfinger.touchId = 0;
    ev.tfinger.fingerId = 0;
    ev.tfinger.x = x;
    ev.tfinger.y = y;
    ev.tfinger.pressure = (phase == 2) ? 0.0f : 1.0f;
    SDL_PushEvent(&ev);
#else
    (void)phase; (void)x; (void)y;
#endif
}
