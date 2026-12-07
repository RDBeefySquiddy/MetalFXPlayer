# 0001: Native playback engine for the first MetalFX implementation

Date: 2026-12-07

Status: Accepted for the initial implementation; revisit for broad-format playback.

## Problem

We need genuine MetalFX operating on source-resolution video textures and correct ultrawide crop behavior. A large player fork would provide formats and controls, but the inspected IINA/libmpv embedding is OpenGL. There is no verified public libmpv Metal texture API to simply call. VLC offers native pixel-buffer infrastructure but a maintained output-module modification would expand build and integration scope substantially.

## Decision

Build an original native Swift/SwiftUI application using AVPlayer and AVPlayerItemVideoOutput as the mature playback engine, CVMetalTextureCache for frame access, MTKView for presentation and MTLFXSpatialScaler for upscaling. Keep geometry independent and the GPU pipeline separate from playback control.

Do not fork IINA, mpv or VLC until a concrete engine patch is necessary. Review sources at pinned revisions, preserve the relevant evidence, and avoid claiming a mature-format player is complete when only the MetalFX vertical slice exists.

## Consequences

Advantages: real source-sized MetalFX, no OpenGL bridge, no third-party binary installation, native audio clock/seeking, simple build and small codebase. The app remains fully offline.

Costs: AVFoundation is not a universal MKV/codec engine, hardware-decoder internals are opaque, and native subtitle/HDR preservation currently bypasses custom MetalFX. The initial result is an engineering baseline rather than a complete replacement for IINA. Broad-format playback, subtitle composition after upscale, calibrated color validation and real display performance remain explicit follow-up work.

If MKV is required next, compare a proper libmpv GPU bridge against a VLC video-output module or a maintained decoded-frame adapter. Verify GPU ownership, source resolution, timing, color and licensing on actual code before adopting an architecture. Do not fall back to full-frame software rendering for convenience while describing the player as efficient native GPU playback.
