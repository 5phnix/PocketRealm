#import "LibretroMetalRenderer.h"
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CoreVideo/CoreVideo.h>
#import <simd/simd.h>

static NSString *const kLibretroMSLSource = @""
"#include <metal_stdlib>\n"
"using namespace metal;\n"
"struct VSOut { float4 pos [[position]]; float2 uv; };\n"
"vertex VSOut lr_vs(uint vid [[vertex_id]], constant uint &flipY [[buffer(0)]]) {\n"
"    const float2 pos[4] = { {-1,-1}, {1,-1}, {-1,1}, {1,1} };\n"
"    const float2 uv[4]  = { {0,1},   {1,1},  {0,0},  {1,0} };\n"
"    VSOut o; o.pos = float4(pos[vid], 0.0, 1.0);\n"
"    float2 t = uv[vid];\n"
"    if (flipY != 0) t.y = 1.0 - t.y;\n"
"    o.uv = t;\n"
"    return o;\n"
"}\n"
"fragment float4 lr_fs(VSOut in [[stage_in]],\n"
"                      texture2d<float> tex [[texture(0)]],\n"
"                      constant uint &shaderMode [[buffer(0)]]) {\n"
"    constexpr sampler nearestS(coord::normalized, filter::nearest, address::clamp_to_edge);\n"
"    constexpr sampler linearS(coord::normalized, filter::linear, address::clamp_to_edge);\n"
"    float4 c = (shaderMode == 1) ? tex.sample(linearS, in.uv) : tex.sample(nearestS, in.uv);\n"
"    if (shaderMode == 2) {\n"
"        float scan = 0.86 + 0.14 * sin(in.uv.y * float(tex.get_height()) * 3.14159265);\n"
"        float2 d = in.uv - 0.5;\n"
"        float vig = 1.0 - dot(d, d) * 0.45;\n"
"        c.rgb *= scan * clamp(vig, 0.72, 1.0);\n"
"        c.rgb *= scan;\n"
"    } else if (shaderMode == 3) {\n"
"        float gx = smoothstep(0.0, 0.18, fract(in.uv.x * float(tex.get_width())));\n"
"        float gy = smoothstep(0.0, 0.18, fract(in.uv.y * float(tex.get_height())));\n"
"        c.rgb *= (0.82 + 0.18 * (gx * gy));\n"
"    } else if (shaderMode == 4) {\n"
"        float2 texel = float2(1.0 / float(tex.get_width()), 1.0 / float(tex.get_height()));\n"
"        float4 n = tex.sample(nearestS, in.uv + float2(0, -texel.y));\n"
"        float4 s = tex.sample(nearestS, in.uv + float2(0,  texel.y));\n"
"        float4 e = tex.sample(nearestS, in.uv + float2( texel.x, 0));\n"
"        float4 w = tex.sample(nearestS, in.uv + float2(-texel.x, 0));\n"
"        float4 avg = (n + s + e + w) * 0.25;\n"
"        float diff = length(c.rgb - avg.rgb);\n"
"        c.rgb = mix(c.rgb, tex.sample(linearS, in.uv).rgb, smoothstep(0.08, 0.35, diff));\n"
"    } else if (shaderMode == 5) {\n"
"        float lum = dot(c.rgb, float3(0.299, 0.587, 0.114));\n"
"        float3 dark = float3(0.06, 0.22, 0.06);\n"
"        float3 light = float3(0.61, 0.74, 0.06);\n"
"        c.rgb = mix(dark, light, lum);\n"
"    } else if (shaderMode == 6) {\n"
"        float2 texSize = float2(tex.get_width(), tex.get_height());\n"
"        float2 pix = in.uv * texSize;\n"
"        float2 fl = floor(pix) + 0.5;\n"
"        float2 fr = clamp((fract(pix) - 0.5) * 2.5 + 0.5, 0.0, 1.0) - 0.5;\n"
"        c = tex.sample(linearS, (fl + fr) / texSize);\n"
"    }\n"
"    return c;\n"
"}\n";

#if __has_feature(objc_arc)
static __weak CAMetalLayer *g_metalLayer = nil;
#else
static CAMetalLayer *g_metalLayer = nil;
#endif
static id<MTLDevice> g_device = nil;
static id<MTLCommandQueue> g_queue = nil;
static id<MTLRenderPipelineState> g_pipeline = nil;
static id<MTLTexture> g_texture = nil;
static CVMetalTextureCacheRef g_metalTexCache = NULL;
static unsigned g_texW = 0;
static unsigned g_texH = 0;

int zrpg_metal_attach_layer(void *caMetalLayerPtr) {
    if (!caMetalLayerPtr) {
        zrpg_metal_detach();
        return -1;
    }
    CAMetalLayer *layer = (__bridge CAMetalLayer *)caMetalLayerPtr;
    if (![layer isKindOfClass:[CAMetalLayer class]]) {
        return -2;
    }

    id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
    if (!dev) {
        return -3;
    }

    NSError *err = nil;
    id<MTLLibrary> lib = [dev newLibraryWithSource:kLibretroMSLSource options:nil error:&err];
    if (!lib) {
        NSLog(@"[PocketRealm / Metal] Shader compile error: %@", err.localizedDescription);
        return -4;
    }

    MTLRenderPipelineDescriptor *desc = [[MTLRenderPipelineDescriptor alloc] init];
    desc.vertexFunction = [lib newFunctionWithName:@"lr_vs"];
    desc.fragmentFunction = [lib newFunctionWithName:@"lr_fs"];
    desc.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;

    id<MTLRenderPipelineState> pso = [dev newRenderPipelineStateWithDescriptor:desc error:&err];
    if (!pso) {
        NSLog(@"[PocketRealm / Metal] Pipeline error: %@", err.localizedDescription);
        return -5;
    }

    g_device = dev;
    g_queue = [dev newCommandQueue];
    g_pipeline = pso;
    g_metalLayer = layer;
    layer.device = dev;
    layer.pixelFormat = MTLPixelFormatBGRA8Unorm;
    layer.framebufferOnly = YES;
    return 0;
}

void zrpg_metal_draw_rgba(const void *rgbaData, unsigned width, unsigned height, unsigned shaderMode) {
    CAMetalLayer *layer = g_metalLayer;
    if (!rgbaData || width == 0 || height == 0 || !layer || !g_device || !g_queue || !g_pipeline) {
        return;
    }
    if (layer.bounds.size.width > 0 && layer.bounds.size.height > 0) {
        CGFloat scale = layer.contentsScale > 0 ? layer.contentsScale : 1.0;
        CGSize target = CGSizeMake(layer.bounds.size.width * scale, layer.bounds.size.height * scale);
        if (fabs(layer.drawableSize.width - target.width) > 1.0 || fabs(layer.drawableSize.height - target.height) > 1.0) {
            layer.drawableSize = target;
        }
    }

    if (!g_texture || g_texW != width || g_texH != height) {
        MTLTextureDescriptor *td = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
                                                                                      width:width
                                                                                     height:height
                                                                                  mipmapped:NO];
        td.usage = MTLTextureUsageShaderRead;
        g_texture = [g_device newTextureWithDescriptor:td];
        g_texW = width;
        g_texH = height;
    }
    if (!g_texture) return;

    [g_texture replaceRegion:MTLRegionMake2D(0, 0, width, height)
                 mipmapLevel:0
                   withBytes:rgbaData
                 bytesPerRow:(NSUInteger)width * 4];

    id<CAMetalDrawable> drawable = [layer nextDrawable];
    if (!drawable) return;

    MTLRenderPassDescriptor *rpd = [MTLRenderPassDescriptor renderPassDescriptor];
    rpd.colorAttachments[0].texture = drawable.texture;
    rpd.colorAttachments[0].loadAction = MTLLoadActionClear;
    rpd.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 1);
    rpd.colorAttachments[0].storeAction = MTLStoreActionStore;

    id<MTLCommandBuffer> cb = [g_queue commandBuffer];
    id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rpd];
    [enc setRenderPipelineState:g_pipeline];
    uint32_t flip = 0;
    [enc setVertexBytes:&flip length:sizeof(flip) atIndex:0];
    [enc setFragmentTexture:g_texture atIndex:0];
    uint32_t mode = (uint32_t)shaderMode;
    [enc setFragmentBytes:&mode length:sizeof(mode) atIndex:0];
    [enc drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
    [enc endEncoding];

    [cb presentDrawable:drawable];
    [cb commit];
}

void zrpg_metal_draw_pixelbuffer(void *cvPixelBufferRef, unsigned width, unsigned height, unsigned shaderMode, int flipY) {
    CAMetalLayer *layer = g_metalLayer;
    if (!cvPixelBufferRef || width == 0 || height == 0 || !layer || !g_device || !g_queue || !g_pipeline) {
        return;
    }
    CVPixelBufferRef pb = (CVPixelBufferRef)cvPixelBufferRef;
    size_t pbW = CVPixelBufferGetWidth(pb);
    size_t pbH = CVPixelBufferGetHeight(pb);
    if (pbW == 0 || pbH == 0) return;

    if (!g_metalTexCache) {
        CVMetalTextureCacheCreate(kCFAllocatorDefault, NULL, g_device, NULL, &g_metalTexCache);
    }
    if (!g_metalTexCache) return;

    CVMetalTextureRef cvMetalTex = NULL;
    CVReturn cr = CVMetalTextureCacheCreateTextureFromImage(
        kCFAllocatorDefault, g_metalTexCache, pb, NULL,
        MTLPixelFormatBGRA8Unorm, pbW, pbH, 0, &cvMetalTex);
    if (cr != kCVReturnSuccess || !cvMetalTex) return;

    id<MTLTexture> tex = CVMetalTextureGetTexture(cvMetalTex);
    if (!tex) {
        CFRelease(cvMetalTex);
        return;
    }

    if (layer.bounds.size.width > 0 && layer.bounds.size.height > 0) {
        CGFloat scale = layer.contentsScale > 0 ? layer.contentsScale : 1.0;
        CGSize target = CGSizeMake(layer.bounds.size.width * scale, layer.bounds.size.height * scale);
        if (fabs(layer.drawableSize.width - target.width) > 1.0 || fabs(layer.drawableSize.height - target.height) > 1.0) {
            layer.drawableSize = target;
        }
    }

    id<CAMetalDrawable> drawable = [layer nextDrawable];
    if (!drawable) {
        CFRelease(cvMetalTex);
        return;
    }

    MTLRenderPassDescriptor *rpd = [MTLRenderPassDescriptor renderPassDescriptor];
    rpd.colorAttachments[0].texture = drawable.texture;
    rpd.colorAttachments[0].loadAction = MTLLoadActionClear;
    rpd.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 1);
    rpd.colorAttachments[0].storeAction = MTLStoreActionStore;

    id<MTLCommandBuffer> cb = [g_queue commandBuffer];
    id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rpd];
    [enc setRenderPipelineState:g_pipeline];
    uint32_t flip = flipY ? 1 : 0;
    [enc setVertexBytes:&flip length:sizeof(flip) atIndex:0];
    [enc setFragmentTexture:tex atIndex:0];
    uint32_t mode = (uint32_t)shaderMode;
    [enc setFragmentBytes:&mode length:sizeof(mode) atIndex:0];
    [enc drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
    [enc endEncoding];

    [cb presentDrawable:drawable];
    [cb commit];
    CFRelease(cvMetalTex);
}

void zrpg_metal_detach(void) {
    g_texture = nil;
    if (g_metalTexCache) {
        CFRelease(g_metalTexCache);
        g_metalTexCache = NULL;
    }
    g_texW = 0;
    g_texH = 0;
    g_pipeline = nil;
    g_queue = nil;
    g_device = nil;
    g_metalLayer = nil;
}
