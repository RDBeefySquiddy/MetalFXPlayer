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

Remote: `https://github.com/RDBeefySquiddy/MetalFXPlayer` (created by the owner). Local project folder is `MetalFXPlayer` under the coding task workspace, with a local Git repository and `feature/native-metalfx` branch.

At the initial write attempt, the connected GitHub installation returned HTTP 403 “Resource not accessible by integration” for this newly created repository. Shell Git networking was unavailable in the coding environment. Publication is pending repository access or an ordinary authenticated terminal push; do not claim remote commits/PR exist without verifying them. BUILD.md includes commands for publishing the local main initialization and feature branch to an empty remote.

## Next actions

1. Finish remote synchronization if still blocked; inspect current remote state before creating branches or committing, since the owner may have initialized it separately.
2. Run the built app and GPU self-test in a normal user session with Metal access. The CLI probe runs before GUI initialization.
3. Run the manual acceptance matrix on SDR MP4/MOV, prioritizing Fit/Fill, actual scaler texture dimensions, playback/seek/audio sync and external-display fullscreen.
4. Validate color/range/transfer with charts and native comparison before making accuracy claims. Inspect metadata fallback with actual HDR, wide-color and transformed fixtures.
5. Profile only after correctness. Single command buffer ownership, main-actor scaler creation and fixed 60 Hz polling are deliberate baseline limitations.
6. If MKV is the next priority, revisit the documented engine decision using actual current frame APIs and licensing. Do not pretend a libmpv Metal texture interface exists.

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
