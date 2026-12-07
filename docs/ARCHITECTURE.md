# Rendering and playback architecture

## Components

| Component | Responsibility |
| --- | --- |
| PlayerModel | AVPlayer lifecycle, asynchronous asset inspection, media tracks and playback controls |
| VideoSurfaceView | Native view, MTKView drawable sizing and AVPlayerLayer fallback |
| VideoRenderer | Display ticks, frame acquisition, Core Video mapping, scheduling, diagnostics and overload handling |
| MetalFXPipeline | Reusable scaler/textures, GPU crop and final composition |
| PlayerCore / VideoGeometry | Pure sizing, crop coordinates and output caps |
| GPUSelfTest | Synthetic GPU verification with explicit test-only upload/readback |

## SDR data flow

AVPlayer owns demux/decode, audio and media time. AVPlayerItemVideoOutput supplies the frame appropriate for the current host time. It requests Metal-compatible IOSurface-backed 32BGRA, Rec.709 primaries, sRGB transfer. AVFoundation performs the decoded color conversion; its internal allocation/copy behavior is not observable here and is not claimed to be zero-copy end-to-end.

CVMetalTextureCache maps the pixel buffer into a Metal texture without application CPU pixel copies. A render pass copies/crops it into a private source-resolution texture with the scaler's required texture usage. This extra GPU pass avoids assuming a Core Video texture satisfies arbitrary MetalFX usage flags. In Fill, it crops before upscaling. In Fit, it preserves source resolution. Both use normalized texture coordinates.

MetalFX Spatial uses `.bgra8Unorm` input/output and `.perceptual` processing for the sRGB-encoded SDR values. The output is private storage and includes `scaler.outputTextureUsage`. The input includes `scaler.colorTextureUsage`. Final composition draws to an sRGB-tagged `.bgra8Unorm` drawable and clears surrounding bars black. The simple Metal shader only samples/crops/composites; upscaling is the framework's `encode(commandBuffer:)` call.

Color correctness is a design contract pending test charts. No calibrated SDR accuracy or 10-bit custom output is claimed. Wide-gamut, HDR, orientation and pixel-aspect/clean-aperture cases route to native rendering instead of guessing transforms.

## Geometry and display

Geometry takes actual frame texture dimensions and `MTKView.drawableSize`. The latter is set from `convertToBacking(bounds)`, independently of logical screen size. The display's CGDisplayMode pixel dimensions are shown only as diagnostic information; a HiDPI render surface can differ from panel timing. The app does not pretend to know a monitor's EDID native resolution from a logical coordinate.

Fit computes a centered destination rectangle. Fill computes a centered normalized crop matching the destination aspect. Optional manual encoded-bar trim precedes either mode. Output caps constrain the internal scaler texture inside a bounding canvas without changing source aspect. A cap may require a final ordinary sampling pass to the larger drawable; the overlay reports actual MetalFX output, not the canvas size.

Scaling is beneficial only if both destination dimensions are at least the crop dimensions and one is larger. Mixed-axis downscale/upscale and source-sized output bypass the scaler.

## GPU lifetime and scheduling

Renderer state is main-actor owned. A nonblocking semaphore allows one command buffer in flight per renderer. Busy display callbacks are skipped, never blocking the main thread for GPU completion. This deliberately simple strategy is a correctness baseline; do not describe it as an optimized multi-buffer pipeline.

Crop, MetalFX and composition share one command buffer and tracked resources. CVPixelBuffer/CVMetalTexture are retained by an immutable ownership lease until GPU completion. The scaler and private textures are reused across video frames, rebuilt only for changed input/output dimensions. Failed dimensions are cached to avoid repeated failing allocations. GPU completion updates metrics on the main actor and ignores stale asset generations.

Each new item increments a generation, cancels prior asynchronous loading, clears cached video state and prevents old completion events from modifying the new item's state. The previous command buffer retains any textures it still uses.

MTKView polls at up to 60 display callbacks per second. It submits only for a new video frame or changed geometry/settings; paused frames do not continuously re-run MetalFX. This is display sampling of original media timing, not interpolation. A future display-link scheduling improvement should target actual display refresh and predicted presentation time.

## Fallbacks

- MetalFX disabled/no upscale benefit/unsupported scaler: ordinary labeled GPU sampling.
- Thirty sustained over-budget processed frames: MetalFX is bypassed for the current item. GPU budget is 85% of the source frame period adjusted for playback speed, with a 24 fps floor. Reopen the item to retry. Whole-buffer GPU time is used; this is a heuristic, not a measured dropped-frame detector.
- Texture mapping or GPU execution failure: native AVPlayerLayer.
- HDR, wide gamut, transformed/anamorphic/clean-aperture media or selected subtitles: native AVPlayerLayer. Native Fit/Fill/Stretch remains available; manual bar trimming and custom output caps do not apply there.

Native output uses the same AVPlayer, so switching fallback does not start a second audio clock. The video output suppresses the player's normal rendering only while the custom Metal path is selected.

## Diagnostics

The overlay reports the algorithm that was encoded, input/output textures, drawable, active display mode, nominal source fps, skipped busy display callbacks, command submissions and whole-command-buffer GPU time. These are different measurements. Busy callbacks are not reported as dropped video frames. AVPlayer access logs are used for dropped video frames if present; local playback frequently exposes none. Hardware decoder status is intentionally reported as managed by AVFoundation / not exposed. No ANE or guaranteed hardware-decode claim is made.
