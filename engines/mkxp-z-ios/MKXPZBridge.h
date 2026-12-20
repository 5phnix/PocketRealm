#ifndef MKXPZBridge_h
#define MKXPZBridge_h

#ifdef __cplusplus
extern "C" {
#endif

/// Launches an RPG Maker XP / VX / VX Ace game located at `gameFolderPath`.
/// Returns 0 on clean exit, non-zero on error.
int zrpg_mkxpz_run_game(const char *gameFolderPath, const char *saveFolderPath);

/// Requests the running mkxp-z loop to exit back to the ZRpg Play library.
void zrpg_mkxpz_stop(void);

/// Forwards a virtual gamepad or GCController key event into mkxp-z via SDL_PushEvent.
/// `code` matches Web KeyboardEvent.code (e.g. "ArrowUp", "Enter", "Escape", "KeyZ", "ShiftLeft").
void zrpg_mkxpz_send_key(int down, const char *code);

#ifdef __cplusplus
}
#endif

#endif /* MKXPZBridge_h */
