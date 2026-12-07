# Development handoff

Updated: 2026-12-07. Branch: `feature/native-metalfx`.

## Current result

An original native Swift package now builds an ARM64 macOS app. AVFoundation owns playback and audio; the custom SDR path maps Core Video frames to Metal, crops at source resolution, executes real MTLFXSpatialScaler and composites to the drawable. Fit/Fill/Stretch, output caps, basic controls, media tracks and diagnostic reporting are implemented. HDR, subtitles and exceptional color/geometry use labeled native fallback.

The project is intentionally a small MetalFX foundation. It is not a complete universal-format player. No IINA/VLC/mpv fork was needed for this phase; architecture and source evidence are documented.

## What was verified

- Debug build succeeded with Xcode 27.2 / macOS 27.2 SDK / Swift 6.4.2 on macOS 27.3, Apple M3 Pro ARM64.
- Seven geometry tests passed using the default build engine.
- Release app built with `DEBUG_INFO=none ./scripts/build-app.sh release`; ad-hoc signature passed strict verification.
- Direct CLI GPU probe correctly reported no GPU exposed to the restricted execution process. Real MetalFX GPU execution and video playback remain **blocked / not verified**, not passed.
- No real-media, full-screen external display, HDR, color-chart, subtitle or performance pass has been recorded.

See TESTING.md for details, including the initial blocked DWARF generation and the working build flag.

## Repository state

The [development branch](https://github.com/RDBeefySquiddy/MetalFXPlayer/tree/feature/native-metalfx) contains the player, tests, build scripts and documentation. [Draft pull request #1](https://github.com/RDBeefySquiddy/MetalFXPlayer/pull/1) tracks review against the initial README on `main`.

Publication used the GitHub connector because shell Git could not resolve github.com. The published source commit `6041f2b` matches the tested local implementation tree. The first full project commit `c9df3f5` matches all 29 files and their Git modes from the original checkout. See [BUILD.md](BUILD.md) for checkout instructions.

## Next actions

1. Run the built app and GPU self-test in a normal user session with Metal access. The CLI probe runs before GUI initialization.
2. Run the manual acceptance matrix on SDR MP4/MOV, prioritizing Fit/Fill, actual scaler texture dimensions, playback/seek/audio sync and external-display fullscreen.
3. Validate color/range/transfer with charts and native comparison before making accuracy claims. Inspect metadata fallback with actual HDR, wide-color and transformed fixtures.
4. Profile only after correctness. Single command buffer ownership, main-actor scaler creation and fixed 60 Hz polling are deliberate baseline limitations.
5. If MKV is the next priority, revisit the documented engine decision using actual current frame APIs and licensing.

## Where to edit

| Change | Files |
| --- | --- |
| Fit/crop/caps | Sources/PlayerCore/VideoGeometry.swift and Tests/PlayerCoreTests |
| Playback/metadata/track fallback | Sources/MetalFXPlayer/PlayerModel.swift |
| Pixel mapping/lifetime/scheduling/stats | Sources/MetalFXPlayer/VideoRenderer.swift |
| MetalFX/texture usage/render passes | Sources/MetalFXPlayer/MetalFXPipeline.swift and Shaders.metal |
| Display/native layer | Sources/MetalFXPlayer/PlayerSurface.swift |
| UI/shortcuts/entry point | Sources/MetalFXPlayer/MetalFXPlayerApp.swift |
| Synthetic GPU check | Sources/MetalFXPlayer/GPUSelfTest.swift |
| Packaging | scripts/build-app.sh and Resources/Info.plist |

Read AGENTS.md for document ownership. Keep this file concise and current, and record tests in TESTING.md rather than repeating future plans as completed work.
