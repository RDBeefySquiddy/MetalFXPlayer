# Reusable project prompt

Act as a senior native macOS engineer with Swift, AVFoundation, VideoToolbox, Metal, MetalFX, Core Video and playback-engine integration experience. Continue **MetalFXPlayer** in `https://github.com/RDBeefySquiddy/MetalFXPlayer`.

Read `AGENTS.md` and `docs/HANDOFF.md` before making changes. Inspect the existing source and tests. Do not restart the project or silently replace its renderer. Treat this prompt as the product direction; use current requirements and recorded verification to distinguish implemented features from plans.

## Goal and target

Produce a lightweight offline ARM64 macOS `.app` for local films, shows and anime. Primary hardware is an Apple M3 Pro, 11 CPU cores, 14 GPU cores and 18 GB unified memory. Main external display is 5120 × 2160 (marketed 21:9; actual pixel ratio 64:27). Detect current OS/SDK with `sw_vers`, `xcodebuild -version`, and `xcrun --show-sdk-version`; do not assume the recorded environment is still current.

Priorities in order: genuine MetalFX, reliable playback and timing, correct ultrawide geometry, efficient Apple Silicon rendering, accurate color, simple controls and maintainability.

## Required behavior

- Use Apple's documented `MTLFXSpatialScalerDescriptor` / `MTLFXSpatialScaler` for the initial upscale. Check device support and scaler creation at runtime.
- Show actual source, scaler input/output and drawable dimensions. Explicitly distinguish MetalFX active, disabled and bypassed.
- Do not substitute sharpening, Anime4K, GLSL filters, Lanczos or bicubic and call it MetalFX. Do not claim Neural Engine usage without primary documentation or runtime evidence. Do not fake temporal input data.
- Fit preserves aspect ratio by default. On a 5120 × 2160 drawable, 1080p 16:9 becomes 3840 × 2160 with 640 pixels of pillarboxing per side.
- Fill proportionally center-crops to the drawable aspect, then upscales. The same example becomes a source crop of 1920 × 810 → 5120 × 2160. Stretch is explicit and off by default.
- Distinguish physical display mode, logical view dimensions and backing drawable pixels. Reconfigure reusable resources on window/display changes, including fullscreen and HiDPI.
- Handle encoded black bars separately from aspect-ratio cropping. Manual trimming exists; automatic detection requires its own validation.
- Keep hardware decoding when available, audio sync, seek, pause, volume, speed, file opening, drag/drop and track selection. AVFoundation currently owns playback; do not write a decoder from scratch.
- Preserve correct SDR conversion and range. HDR/wide gamut must retain native playback fallback until a verified end-to-end custom path exists. Never silently force HDR through 8-bit SDR.
- Keep decoded frames GPU-accessible through Core Video / IOSurface; no full-frame CPU readbacks in playback. Reuse scalers and textures. Encode crop, upscale and composition with correct GPU ownership/synchronization.
- Bypass MetalFX when source already meets output size, configuration is unsupported, initialization fails, or GPU overload persists. Clearly report the reason.
- Keep UI simple: Open, play/pause, seek, volume, fullscreen, audio/subtitle selection, playback speed, MetalFX toggle, aspect and internal output cap. Quality/performance modes require actual defined behavior, not imaginary MetalFX presets.

## Scope progression

1. Verify the current native proof of concept on real GPU/video files; fix correctness before feature expansion.
2. Validate 480p/720p/1080p/1440p/2160p and cinematic aspect ratios; 24/30/60 fps where hardware permits. Record measurements, not promises.
3. Validate 5120 × 2160 fullscreen, resizing, display switching, encoded bars, input rotation and non-square pixels.
4. Add broader format support (especially MKV, AV1 and VP9) using a mature playback engine after inspecting current IINA, mpv and VLC APIs. The initial native implementation intentionally does not promise universal codecs. Do not pretend libmpv has a public Metal texture API without verifying its source.
5. Composite subtitles after video scaling if possible; current native subtitle fallback bypasses MetalFX. Preserve font sharpness and synchronization.
6. Investigate Apple-native low-latency VideoToolbox super resolution or newer MetalFX only after querying actual device/configuration support. Optional APIs and model downloads must not become dependencies of normal offline playback.

## Execution and audit

Implement source code, compile and run appropriate checks; do not stop at a plan. Use `feature/native-metalfx` or a task branch, commit logical changes, and create a draft pull request when useful. Fork a third-party project only when the actual implementation needs a maintained patch; do not fork for appearances.

Keep documentation separated by purpose as indexed by `README.md`. Update `TESTING.md` with exact commands, date, environment and observed pass/fail/blocked results. Update `KNOWN_ISSUES.md` and `HANDOFF.md` honestly. A compiler success is not a GPU, playback, color, HDR or performance pass.

Before finishing, summarize changed behavior, tests actually run, remaining blockers, local project location and repository branch. Make reasonable reversible engineering decisions independently and ask only for information or access truly needed to proceed.
