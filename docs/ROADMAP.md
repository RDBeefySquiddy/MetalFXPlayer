# Implementation roadmap

## 1. Validate the native vertical slice

- Run the GPU self-test in an ordinary user session with GPU access.
- Validate real MP4/MOV H.264/HEVC at 24/30/60 fps, seek/EOF/pause/speed/audio and repeated file changes.
- Check Rec.709 black/white/range/gamma/primaries charts and compare native playback.
- Validate resize, fullscreen, HiDPI and move between built-in/external 5120 × 2160 displays.
- Inject unsupported scaler/texture/GPU failures and confirm fallback never claims active MetalFX.

Acceptance: evidence recorded for real playback, crop, output sizes, color, timing and runtime fallback. No unmeasured performance claims.

## 2. Improve presentation and performance

- Match display cadence and use predicted presentation times; measure 24 fps cadence and audio sync.
- Prepare scalers away from interactive resizing, with generation-safe replacement.
- Implement a bounded multi-buffer texture/scaler ownership strategy only after measurement identifies a need.
- Benchmark 720p/1080p → 2160p and cinematic → 5120 × 2160 at 24/30/60 fps; include CPU, GPU, memory, thermal state and dropped-frame evidence.

Acceptance: repeatable trace and real improvements over baseline, preserving deterministic ownership.

## 3. Add broader media support

- Review current IINA, mpv and VLC APIs and licensing again. Compare a supported native decoded-frame adapter or maintained engine output integration.
- Implement and test MKV H.264/HEVC, AV1 and VP9 as supported by the selected engine/device.
- Verify hardware decode status from the engine, not inferred from CPU utilization.
- Preserve audio/subtitle selection, synchronization, color metadata and sample aspect/orientation.

Acceptance: real files traverse a documented source-resolution GPU path to MetalFX. No full-frame software render/readback used as a hidden default.

## 4. Subtitles and HDR

- Composite subtitle output at destination resolution after upscale; support external files if needed.
- Build a complete float/10-bit HDR and EDR rendering design, including transfer/primaries/range, metadata and display behavior.
- Compare native fallback and custom path using known HDR clips and appropriate instrumentation.

Acceptance: subtitles retain legibility/sync and HDR highlights/colors/metadata are demonstrably preserved. Retain fallback until then.

## 5. Optional Apple-native enhancements

Investigate VideoToolbox low-latency super resolution using runtime supported dimensions/scale factors and quality comparisons. Do not call it MetalFX; label the actual engine. Avoid model-download dependencies for ordinary playback. Consider automatic bar detection only with hysteresis and scene-change safeguards.
