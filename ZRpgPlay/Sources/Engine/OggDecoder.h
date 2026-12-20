#ifndef OggDecoder_h
#define OggDecoder_h

#include <stdint.h>
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Decodes an Ogg Vorbis memory buffer into a 16-bit PCM WAV buffer.
/// Caller must free the returned buffer with `zrpg_free_wav`.
/// Returns NULL on error.
uint8_t *zrpg_decode_ogg_to_wav(const uint8_t *ogg_data, size_t ogg_len, size_t *out_wav_len);

/// Frees a WAV buffer returned by `zrpg_decode_ogg_to_wav`.
void zrpg_free_wav(uint8_t *wav_data);

#ifdef __cplusplus
}
#endif

#endif /* OggDecoder_h */
