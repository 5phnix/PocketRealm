#ifndef MKXPZBridge_h
#define MKXPZBridge_h

#import <Foundation/Foundation.h>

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

/// Forwards a direct normalized touch (0.0...1.0) event into mkxp-z via SDL_FINGER* / SDL_MOUSEBUTTONDOWN.
/// `phase`: 0 = down, 1 = move, 2 = up.
void zrpg_mkxpz_send_touch(int phase, float x, float y);

/// Evaluates a Ruby snippet on the running mkxp-z RGSS thread and delivers the result on the main queue.
void zrpg_mkxpz_eval_ruby(const char *script, void (^ _Nullable completion)(NSString * _Nullable result, BOOL isError));

#ifdef __cplusplus
}
#endif

#endif /* MKXPZBridge_h */
