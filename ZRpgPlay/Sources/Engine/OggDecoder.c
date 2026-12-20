#include "OggDecoder.h"
#include <stdlib.h>
#include <string.h>

#define STB_VORBIS_HEADER_ONLY
#include "stb_vorbis.c"

static void write_le32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFF);
    p[1] = (uint8_t)((v >> 8) & 0xFF);
    p[2] = (uint8_t)((v >> 16) & 0xFF);
    p[3] = (uint8_t)((v >> 24) & 0xFF);
}

static void write_le16(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v & 0xFF);
    p[1] = (uint8_t)((v >> 8) & 0xFF);
}

uint8_t *zrpg_decode_ogg_to_wav(const uint8_t *ogg_data, size_t ogg_len, size_t *out_wav_len) {
    if (!ogg_data || ogg_len == 0 || !out_wav_len) return NULL;
    *out_wav_len = 0;

    int channels = 0;
    int sample_rate = 0;
    short *pcm = NULL;
    int samples = stb_vorbis_decode_memory(ogg_data, (int)ogg_len, &channels, &sample_rate, &pcm);
    if (samples <= 0 || !pcm || channels <= 0 || sample_rate <= 0) {
        if (pcm) free(pcm);
        return NULL;
    }

    uint32_t data_bytes = (uint32_t)samples * (uint32_t)channels * 2u;
    size_t wav_size = 44u + (size_t)data_bytes;
    uint8_t *wav = (uint8_t *)malloc(wav_size);
    if (!wav) {
        free(pcm);
        return NULL;
    }

    uint32_t byte_rate = (uint32_t)sample_rate * (uint32_t)channels * 2u;
    uint16_t block_align = (uint16_t)(channels * 2);

    memcpy(wav + 0, "RIFF", 4);
    write_le32(wav + 4, (uint32_t)(wav_size - 8u));
    memcpy(wav + 8, "WAVE", 4);
    memcpy(wav + 12, "fmt ", 4);
    write_le32(wav + 16, 16u);
    write_le16(wav + 20, 1u); // PCM
    write_le16(wav + 22, (uint16_t)channels);
    write_le32(wav + 24, (uint32_t)sample_rate);
    write_le32(wav + 28, byte_rate);
    write_le16(wav + 32, block_align);
    write_le16(wav + 34, 16u); // bits per sample
    memcpy(wav + 36, "data", 4);
    write_le32(wav + 40, data_bytes);
    memcpy(wav + 44, pcm, data_bytes);

    free(pcm);
    *out_wav_len = wav_size;
    return wav;
}

void zrpg_free_wav(uint8_t *wav_data) {
    if (wav_data) free(wav_data);
}
