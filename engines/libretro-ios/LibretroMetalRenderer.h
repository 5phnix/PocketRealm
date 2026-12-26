#ifndef LibretroMetalRenderer_h
#define LibretroMetalRenderer_h

#ifdef __cplusplus
extern "C" {
#endif

/// Initializes the reusable CAMetalLayer GPU pipeline on the given layer pointer.
/// Returns 0 on success, non-zero if Metal is unavailable (simulator/fallback).
int zrpg_metal_attach_layer(void *caMetalLayerPtr);

/// Uploads an RGBA8888 frame (width x height, pitch in bytes) to the GPU and presents it.
/// `shaderMode`: 0 = Crisp Nearest, 1 = Smooth, 2 = CRT Scanlines, 3 = LCD Grid.
void zrpg_metal_draw_rgba(const void *rgbaData, unsigned width, unsigned height, unsigned shaderMode);

/// Zero-copy GPU presentation from an IOSurface-backed CVPixelBufferRef (BGRA8).
void zrpg_metal_draw_pixelbuffer(void *cvPixelBufferRef, unsigned width, unsigned height, unsigned shaderMode, int flipY);

/// Releases Metal device/texture/pipeline resources.
void zrpg_metal_detach(void);

#ifdef __cplusplus
}
#endif

#endif /* LibretroMetalRenderer_h */
