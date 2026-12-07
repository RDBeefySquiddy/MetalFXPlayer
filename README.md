# MetalFXPlayer

A small native macOS video player with **real Apple MetalFX Spatial upscaling** and ultrawide **Fit / Fill (crop) / Stretch** controls. Built primarily for Apple Silicon and a 5120 × 2160 display.

This is an early implementation, not a finished IINA replacement. It uses AVFoundation for decoding, audio, seeking, and timing, and Metal for SDR rendering. No decoder is implemented from scratch. MetalFX activity and fallback reasons are visible in the diagnostic overlay.

## Run

```bash
./scripts/build-app.sh
open dist/MetalFXPlayer.app
```

Open `Package.swift` in Xcode to work on the project. See [BUILD.md](docs/BUILD.md) for toolchain, signing, and test commands.

## Behavior

- **Fit (default):** 1920 × 1080 → 3840 × 2160 inside a 5120 × 2160 canvas, with 640-pixel side bars.
- **Fill (crop):** proportionally crops the same source to 1920 × 810, then upscales to 5120 × 2160. It removes top/bottom picture content; it does not stretch.
- **Stretch:** explicitly selected only.
- MetalFX is bypassed when output does not benefit from upscaling, when unsupported, or on sustained GPU overload. Conventional scaling is labeled as such.
- HDR, wide gamut, transformed/anamorphic video, and selected subtitles use native AVPlayerLayer with an explicit MetalFX bypass notice.
- MP4/MOV with AVFoundation-supported codecs are the initial scope. **MKV and universal codec support are not implemented.**

No accounts, streaming services, telemetry, model downloads, or network access are needed for local playback.

## Documentation map

Each document owns one purpose. Start with the handoff when continuing development.

| File | Purpose |
| --- | --- |
| [AGENTS.md](AGENTS.md) | Rules for coding agents and documentation updates |
| [PROJECT_PROMPT.md](docs/PROJECT_PROMPT.md) | Reusable implementation prompt for the next session |
| [REQUIREMENTS.md](docs/REQUIREMENTS.md) | Product requirements and current coverage |
| [ARCHITECTURE.md](docs/ARCHITECTURE.md) | Data flow, lifetime, color, sizing, scheduling |
| [UPSTREAM_REVIEW.md](docs/UPSTREAM_REVIEW.md) | Sources inspected, pinned revisions, API evidence |
| [0001-native-first.md](docs/decisions/0001-native-first.md) | Architecture decision and tradeoffs |
| [BUILD.md](docs/BUILD.md) | Reproducible build, bundle, signing and Git commands |
| [TESTING.md](docs/TESTING.md) | Commands, recorded results, manual verification matrix |
| [AUDIT.md](docs/AUDIT.md) | Independent audit procedure and evidence requirements |
| [KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md) | Current limitations and risks |
| [ROADMAP.md](docs/ROADMAP.md) | Remaining implementation milestones |
| [HANDOFF.md](docs/HANDOFF.md) | Latest state, blockers and next actions |
| [CHANGELOG.md](CHANGELOG.md) | User-visible changes by version |

Source code is original MIT-licensed code. No IINA, mpv, or VLC source is vendored or linked into this version. See [LICENSE](LICENSE).
