# Working on MetalFXPlayer

## Read order

1. `docs/HANDOFF.md`
2. `docs/REQUIREMENTS.md` and `docs/KNOWN_ISSUES.md`
3. `docs/ARCHITECTURE.md`, `docs/decisions/0001-native-first.md`
4. `docs/TESTING.md` and `docs/AUDIT.md`

The reusable task is in `docs/PROJECT_PROMPT.md`. Repository documentation is editable project state, not evidence that an untested feature works.

## Engineering rules

- Work on `feature/native-metalfx` or a task branch. Never overwrite upstream projects or force-push main.
- Use actual `MetalFX` APIs. Conventional scaling must never be labeled MetalFX. Report active only when the scaler was encoded successfully for that frame; GPU errors must force a transparent fallback.
- Never fabricate motion vectors, depth, decoder status, dropped frames, ANE usage, or performance measurements.
- Preserve source aspect ratio by default. Work in drawable/backing pixels, not logical screen points. Fill crops proportionally.
- Keep GPU frames off the CPU in playback. Explicit test fixtures/readbacks are allowed only in diagnostic code.
- Respect texture usage/storage requirements. Retain CVPixelBuffer and CVMetalTexture ownership until GPU completion. Never reuse mutable scaler resources concurrently.
- Keep HDR/wide-gamut fallback until the custom renderer has a complete, verified color pipeline.
- Prefer a small functional change. Do not add fake quality presets, unused abstractions, cloud features, telemetry, or account requirements.
- Do not add a third-party playback backend until its actual current frame/texture API and redistribution obligations have been reviewed. A renderer enum or TODO is not a working backend.
- Use the build/test commands in `docs/BUILD.md`. Add tests for geometry or lifetime bugs that can be tested meaningfully; do not mirror trivial UI implementation.

## Documentation ownership

Update only the relevant documents, keeping these boundaries:

- Requirements: expected behavior and coverage.
- Architecture: how the implementation works.
- Decisions: why an architectural choice was made; supersede decisions explicitly.
- Testing: commands actually run and results, with date/toolchain. Separate pass, fail, blocked and not run.
- Known issues: unresolved limitations, no claims that a roadmap item is implemented.
- Audit: how another reviewer can independently verify claims.
- Handoff: concise latest state and next concrete actions; refresh after each substantial session.
- Changelog: changes users can observe.

Commit logical units, keep secrets and media files out of Git, and record material blockers without hiding failed checks.
