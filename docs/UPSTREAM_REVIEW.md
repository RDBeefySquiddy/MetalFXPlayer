# Upstream and API review

Reviewed 2026-12-07. These sources informed architecture; their code is not copied into this repository. Re-check current upstream before building a different playback backend.

## Playback projects

| Project | Inspected revision | Relevant evidence | Implication |
| --- | --- | --- | --- |
| IINA | `4b7494c1104e2abaecc3957fe38a0a0661b719af` (develop head observed) | [MPVController.swift](https://github.com/iina/iina/blob/4b7494c1104e2abaecc3957fe38a0a0661b719af/iina/MPVController.swift): `MPV_RENDER_API_TYPE_OPENGL`, `mpv_opengl_init_params`, `mpv_render_context_create`, CGL context | Current inspected embedding is OpenGL. A direct MetalFX texture handoff is not already provided by this code. |
| mpv | `afd386480c27e8556e9fdef503a9ca82ab754d4f` (master head observed) | [include/mpv/render.h](https://github.com/mpv-player/mpv/blob/afd386480c27e8556e9fdef503a9ca82ab754d4f/include/mpv/render.h): documented OpenGL, D3D11 and software backends | No documented public native Metal-texture render API in this inspected header. A GPU-next proposal alone is not a shipped Metal texture contract. |
| VLC | `3526ec09fc2454559262b1ef906e9b9a784d059d` (master head observed) | [VLCSampleBufferDisplay.m](https://github.com/videolan/vlc/blob/3526ec09fc2454559262b1ef906e9b9a784d059d/modules/video_output/apple/VLCSampleBufferDisplay.m): AVSampleBufferDisplayLayer, VideoToolbox decoder device and IOSurface pixel-buffer attributes | Native frame infrastructure exists, but MetalFX would require a maintained output-module integration, synchronization and build work. |

This is a targeted rendering-path review, not a complete audit of all three projects. A mature broad-format engine remains desirable for MKV. The initial working vertical slice uses the mature Apple playback engine to avoid a speculative OpenGL/Metal bridge. See decision 0001.

## Apple API evidence

- [MTLFXSpatialScalerDescriptor](https://developer.apple.com/documentation/metalfx/mtlfxspatialscalerdescriptor): device support query, explicit input/output formats and sizes, `makeSpatialScaler(device:)`.
- [MTLFXSpatialScaler](https://developer.apple.com/documentation/metalfx/mtlfxspatialscaler): encode scaler work into a Metal command buffer. Installed SDK header documents private output storage and required texture usage flags.
- [AVPlayerItemVideoOutput](https://developer.apple.com/documentation/avfoundation/avplayeritemvideooutput): pull frames for media time with `copyPixelBuffer(forItemTime:itemTimeForDisplay:)`.
- [CVMetalTextureCache](https://developer.apple.com/documentation/corevideo/cvmetaltexturecache-q3j): create Metal texture views from Core Video images.
- [VTLowLatencySuperResolutionScalerConfiguration](https://developer.apple.com/documentation/videotoolbox/vtlowlatencysuperresolutionscalerconfiguration): native video super-resolution API with runtime `isSupported`; macOS 26 availability. Only queried in the diagnostic test; no ML effect is part of normal playback.
- [VTSuperResolutionScalerConfiguration](https://developer.apple.com/documentation/videotoolbox/vtsuperresolutionscalerconfiguration): optional higher quality processor; documentation warns models may require download. Not a dependency of this offline project.

The local SDK's `MetalFX.framework/Headers/MTLFXSpatialScaler.h` was read directly. It defines perceptual sRGB, linear and HDR modes, texture usage requirements, private output storage and the Metal 4 overload. This version chooses the established spatial API. No temporal scaler, fabricated motion vectors, frame interpolation or ANE claim is present.

## Licensing boundary

- Original project source: MIT, see root LICENSE.
- Apple frameworks: system dependencies governed by their platform terms; no Apple framework binaries or documentation are redistributed here.
- IINA project is GPL-3.0; mpv has mixed GPL/LGPL components and build configurations; the inspected VLC sample-buffer output file declares LGPL-2.1-or-later. These are architectural inputs, not a redistribution analysis for a future fork.
- Before linking/vendoring/forking an engine, inspect that exact revision and configuration, preserve notices, document all bundled libraries and source/relinking obligations, and change this project's distribution documentation accordingly. Do not assume the current MIT label covers third-party binaries.
