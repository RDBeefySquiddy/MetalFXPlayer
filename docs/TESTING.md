# Verification record and test procedure

## Recorded run — 2026-12-07

Host: Apple M3 Pro, ARM64, 11 CPU / 14 GPU cores, 18 GB memory. macOS 27.3 (26C5047e), Xcode 27.2 (27B52), SDK 27.2, Swift 6.4.2. Checks ran in a restricted coding process on the Mac. No user media was opened or uploaded.

The tested local implementation `6e9afb2` and [published implementation `6041f2b`](https://github.com/RDBeefySquiddy/MetalFXPlayer/commit/6041f2b11376d64d564a9089b4b181e2d7bbb047) have the same Git tree, `977fc6a031175d2ad518c1b6534a9c14050dba34`. Subsequent commits only change documentation.

| Check | Result | Evidence / limit |
| --- | --- | --- |
| SDK/API inspection | Pass | Read installed MTLFXSpatialScaler.h and current Apple API documentation |
| Debug compilation, default Swift build engine | Pass | `swift build --disable-sandbox ...`; successful exit |
| Geometry unit tests, default engine | Pass | `./scripts/test.sh`; 7 tests, 0 failures |
| Geometry unit tests, legacy native engine during development | Pass | 7 tests, 0 failures; legacy engine is deprecated and not the default script |
| Plain release build with DWARF | Blocked | `dsymutil`: Operation not permitted on this restricted host |
| Release build with debug info omitted | Pass | `DEBUG_INFO=none ./scripts/build-app.sh release`; successful build and bundle creation |
| Local ad-hoc signing / strict verification | Pass | Build script ran `codesign --force --sign -` and `codesign --verify --strict` successfully |
| Bundle architecture / plist | Pass | `file`: Mach-O ARM64; `plutil -lint`: source and bundled plist both OK |
| Documentation links / shell syntax | Pass | All relative Markdown file links resolve; `bash -n` succeeds for both scripts |
| GPU self-test | Blocked | Probe exit 1: `No Metal GPU exposed to this process` |
| Real decoding / playback / audio sync | Not run | No runtime pass inferred from compilation |
| Fullscreen on 5120 × 2160 external display | Not run | Geometry is unit-tested; real display presentation is separate |
| SDR charts / HDR native output / subtitles | Not run | No calibrated color, HDR or subtitle correctness claim |
| GPU/CPU/memory performance benchmark | Not run | No real-playback frame-rate or energy claims |

An early GPU probe initialized AppKit first and could not complete through the restricted UI services; it was interrupted. The final CLI probe now runs before GUI initialization and reports lack of an exposed GPU promptly. This is a diagnostic-path fix, not evidence of video presentation.

## Automated commands

```bash
./scripts/test.sh
DEBUG_INFO=none ./scripts/build-app.sh release
dist/MetalFXPlayer.app/Contents/MacOS/MetalFXPlayer --gpu-self-test
```

Geometry tests cover Fit and exact side bars on 5120 × 2160, Fill source crop before upscaling, cinematic source fitting, source-too-large bypass, internal output caps, encoded-bar trim, invalid sizes and portrait aspect.

GPU self-test uses a synthetic 640 × 360 solid red texture. It tests Fit → 1920 × 1080 and Fill (640 × 270 crop) → 2560 × 1080 and verifies channel/blank-output behavior. It does not measure real decoding, cadence, audio sync, image detail or film quality. Its printed timing is a synthetic whole-command-buffer measurement only.

## Manual acceptance matrix

Use legally obtained local files; do not commit films or private paths. Record file codec/container/size/fps/color metadata and an anonymous fixture ID.

| Scenario | Expected evidence |
| --- | --- |
| H.264 1080p SDR, Fit, 5120 × 2160 drawable | Actual MetalFX input 1920 × 1080, output 3840 × 2160, 640 px side bars |
| Same clip, Fill | Input crop 1920 × 810, output 5120 × 2160, no stretch, top/bottom image intentionally cropped |
| 2560 × 1080 film, Fit | Full 5120 × 2160 content rectangle |
| Already-2160p source fitted at 3840 × 2160 | MetalFX bypass reason; no false active status |
| 720p/480p and unusual resolutions | Valid scaler or explicitly reported supported fallback; no pre-upscaled scaler input |
| Pause, MetalFX toggle, resize, output cap | Paused frame redraws correctly; dimensions reflect changes; no per-frame allocations |
| 24/30/60 fps and speed changes | Original media cadence, no generated frames; lip sync checked over long playback |
| Seek rapidly / change files while loading | No stale asset metadata/frames/errors from previous generation |
| Move between displays / change HiDPI / fullscreen | Drawable follows backing size, diagnostics follow active display mode |
| PQ/HLG/Dolby Vision / wide-gamut SDR | Native fallback clearly labeled; no custom 8-bit SDR tone-map masquerading as HDR |
| Rotation / anamorphic / clean-aperture fixture | Native renderer preserves intended geometry |
| Audio/subtitle tracks | Correct language; subtitles legible and synchronized; MetalFX bypass explicit when subtitles selected |
| Encoded black bars | Manual preset only when appropriate; no claim of automatic content detection |
| Unsupported file / corrupted file | Useful error; process remains usable for another file |
| Scaler init / allocation / mapping / GPU failure | Labeled fallback, no crash or stale active indication |
| Prolonged GPU overload | Bypass after heuristic threshold; skipped callbacks distinct from dropped video frames |

## Profiling

Build Debug in an ordinary terminal/Xcode session. In Xcode enable Metal API Validation and GPU frame capture for the executable. Capture a frame while stats report active. Inspect crop source dimensions, MetalFX dispatches, private output texture and final composition. Verify the scaler is not receiving a texture already scaled to the destination.

Use Instruments **Metal System Trace** for scheduling, waits and command-buffer durations; **Time Profiler** for CPU work and **Allocations** for texture/scaler churn and retained buffers. Check memory after repeated seeks/resizes/file changes. Use GPU capture/trace to verify MetalFX work; merely importing MetalFX or seeing GPU utilization is insufficient.

For benchmarks, record actual drawable/backing/display mode, source metadata/fps, power state, thermal state, playback duration, CPU/GPU time, memory, frame/drop evidence and active fallback. GPU timestamp fields are whole-buffer times, not pure MetalFX pass timing. AVPlayer may not expose local dropped frames; report unavailable rather than zero.

Append new dated result records with exact tested commit and commands. Do not turn an unrun matrix row into a pass based on source inspection.
