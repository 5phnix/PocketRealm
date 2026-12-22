#!/usr/bin/env bash
set -euo pipefail
# Generates a symbol-prefixed static libretro core so multiple cores
# (PCSX-ReARMed, Snes9x, FCEUmm, mGBA) can link into one iOS IPA without duplicate symbols.
# Usage: ./prefix_core_symbols.sh <input.a> <prefix> <output.a>
IN_LIB="$1"
PREFIX="$2"
OUT_LIB="$3"

MAP_FILE="$(mktemp)"
trap 'rm -f "$MAP_FILE"' EXIT

for sym in retro_set_environment retro_set_video_refresh retro_set_audio_sample \
           retro_set_audio_sample_batch retro_set_input_poll retro_set_input_state \
           retro_init retro_deinit retro_api_version retro_get_system_info \
           retro_get_system_av_info retro_set_controller_port_device retro_reset \
           retro_run retro_serialize_size retro_serialize retro_unserialize \
           retro_cheat_reset retro_cheat_set retro_load_game retro_load_game_special \
           retro_unload_game retro_get_region retro_get_memory_data retro_get_memory_size; do
  echo "_${sym} _${PREFIX}_${sym}" >> "$MAP_FILE"
done

if command -v llvm-objcopy >/dev/null 2>&1; then
  llvm-objcopy --redefine-syms="$MAP_FILE" "$IN_LIB" "$OUT_LIB"
elif command -v objcopy >/dev/null 2>&1; then
  objcopy --redefine-syms="$MAP_FILE" "$IN_LIB" "$OUT_LIB"
else
  echo "ERROR: install llvm (brew install llvm) for llvm-objcopy"
  exit 1
fi
echo "Prefixed $IN_LIB -> $OUT_LIB using prefix '$PREFIX'"
