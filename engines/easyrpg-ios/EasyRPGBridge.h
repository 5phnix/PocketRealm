#ifndef EasyRPGBridge_h
#define EasyRPGBridge_h

#ifdef __cplusplus
extern "C" {
#endif

/// Launches an RPG Maker 2000 / 2003 game via EasyRPG Player at `gameFolderPath`.
/// Returns 0 on clean exit, non-zero on error.
int zrpg_easyrpg_run_game(const char *gameFolderPath, const char *saveFolderPath);

/// Requests the running EasyRPG Player loop to stop and return to PocketRealm.
void zrpg_easyrpg_stop(void);

/// Forwards a virtual gamepad or GCController key event into EasyRPG Player.
void zrpg_easyrpg_send_key(int down, const char *code);

#ifdef __cplusplus
}
#endif

#endif /* EasyRPGBridge_h */
