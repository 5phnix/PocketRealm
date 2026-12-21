#ifndef RenPyBridge_h
#define RenPyBridge_h

#ifdef __cplusplus
extern "C" {
#endif

/// Launches a Ren'Py 8 visual novel located at `gameFolderPath`.
/// Returns 0 on clean exit, non-zero on error.
int zrpg_renpy_run_game(const char *gameFolderPath, const char *saveFolderPath);

/// Requests the running Ren'Py SDL2 loop to exit back to PocketRealm.
void zrpg_renpy_stop(void);

/// Forwards a virtual gamepad or GCController key event into Ren'Py via SDL_PushEvent.
void zrpg_renpy_send_key(int down, const char *code);

/// Forwards a direct normalized touch (0.0...1.0) event into Ren'Py via SDL_FINGER*.
/// `phase`: 0 = down, 1 = move, 2 = up.
void zrpg_renpy_send_touch(int phase, float x, float y);

#ifdef __cplusplus
}
#endif

#endif /* RenPyBridge_h */
