# Known issues and limits

1. **Universal media support is incomplete.** AVFoundation accepts only the formats/codecs it supports for the current OS and file. MKV is not an implemented backend. AV1/VP9 and software fallback are not promised. Unsupported files show an error.
2. **GPU and real-media verification is separate from compilation.** Check TESTING.md before interpreting any feature as measured. Performance targets are not benchmark results.
3. **Custom MetalFX is SDR, Rec.709/sRGB and 8-bit BGRA.** HDR transfer functions/Dolby Vision sample entries, wide primaries, rotation/transforms, non-square pixels and clean aperture are routed to native AVPlayerLayer. Unusual or incorrect metadata could evade detection; use known fixtures before trusting color correctness.
4. **Subtitles bypass MetalFX.** Embedded subtitle selection uses native AVPlayer composition to preserve rendering. External SRT/ASS loading, ASS styling and final-resolution custom subtitle composition are not implemented.
5. **Manual encoded-bar trim is limited.** A 12.5% top/bottom preset exists for SDR. It is not automatic black-bar detection and can crop real picture. It does not apply to native fallbacks.
6. **Timing is a first implementation.** MTKView polls at 60 callbacks/second and pulls the frame at current host time. There is no display-refresh matching, predicted-presentation scheduling or advanced cadence correction. Audio clock stays with AVPlayer; lip sync still needs real-file verification.
7. **Single command buffer in flight.** This avoids mutable texture/scaler races but may skip more display callbacks under load than a properly buffered pipeline. Busy callbacks are counted separately from actual dropped video frames.
8. **Scaler creation occurs on the rendering/main actor.** Resizing or first-use initialization can hitch. Reuse avoids per-frame creation. Background preparation/debouncing is a future optimization.
9. **Overload handling is heuristic.** Thirty persistently slow processed frames trigger bypass for the current item. It uses whole-command-buffer GPU time, not decoded dropped frames. Reopen the file to retry. A capped output may be conventionally enlarged during final composition; stats report the internal MetalFX size.
10. **Decoder and dropped-frame metrics may be unavailable.** AVPlayer does not expose its selected hardware decoder through this implementation. Local playback access logs may not contain drop data. “Unavailable” is deliberate.
11. **Display mode pixels are not guaranteed panel-native pixels.** Backing drawable, active display mode and a panel's hardware-native EDID resolution can differ in HiDPI configurations. Rendering follows actual drawable pixels.
12. **UI is minimal.** No playlist, persistence, automatic bar detection, arbitrary crop editor, frame interpolation, ML upscaling, distributable notarization, custom icon or App Store packaging. The single playback window shares one player session.
13. **Runtime shader compilation uses a bundled Metal source resource.** This is a public Metal API and offline, but first launch may have compilation cost. A precompiled metallib can replace it later if justified.

Do not remove fallback labels or change these items to “fixed” without recording evidence in TESTING.md and refreshing HANDOFF.md.
