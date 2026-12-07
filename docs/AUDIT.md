# Independent audit guide

This file describes how to audit. Observed results belong in TESTING.md; unresolved findings belong in KNOWN_ISSUES.md. Start by recording commit, OS/SDK, machine, display mode and whether the process has GPU/UI access.

## 1. Establish provenance and scope

- Read AGENTS.md, HANDOFF.md, requirements and decision 0001.
- Confirm which branch/commit is being reviewed and check a clean working tree.
- Compare upstream evidence against the pinned links in UPSTREAM_REVIEW.md. Inspect exact dependencies; this version should use Apple system frameworks only.
- Confirm MIT covers original source and no third-party source/binaries were quietly added.

## 2. Prove actual MetalFX

- Inspect `MetalFXPipeline.upscale`: runtime `supportsDevice`, real descriptor, explicit input/output formats/sizes, scaler factory and `encode(commandBuffer:)`.
- Verify required texture usage and private output storage.
- Run the GPU self-test. A no-GPU result is blocked, not passed.
- Capture actual playback with Metal API Validation/GPU capture. Look for MetalFX encoded work on the video frame. Shader sampling alone is not MetalFX.
- Check overlay active state against encoded work and GPU errors. Test disabled, unsupported, no-benefit and overloaded paths.

## 3. Inspect geometry and color

- Run geometry tests and manually verify the exact 1080p Fit/Fill examples in REQUIREMENTS.md.
- Inspect source crop resolution before scaler input. Confirm no full-frame pre-upscale.
- Compare drawable backing pixels with active screen mode. Test fullscreen, HiDPI, display move, pause/resize and output caps.
- Validate sRGB/Rec.709 transfer, range and primaries with charts. Inspect CV pixel-buffer attachments and compare native output. Do not accept a shader's appearance as proof of correct color.
- Test HDR and wide-color metadata, unusual sample entries, rotation, clean aperture and non-square pixels. Confirm native fallback and no silent SDR degradation.

## 4. Audit ownership, timing and failures

- Verify CVPixelBuffer/CVMetalTexture are retained until GPU completion, including new-file replacement.
- Ensure the same private texture/scaler is never mutated concurrently by in-flight work.
- Verify no CPU frame readback/copy in playback; test-only synthetic upload/readback is allowed in GPUSelfTest.
- Inspect generation checks for asynchronous load and GPU completion.
- Validate source media time, cadence and audio sync over long playback and seek/speed changes.
- Distinguish busy callback counts, submitted frames, nominal fps, measured GPU time and dropped frames. Unknown decoder/drop values must remain unknown.
- Inject failures and verify the UI remains usable and never calls fallback rendering MetalFX.

## 5. Build and handoff integrity

- Build the ARM64 app from documented commands, verify resources, plist and ad-hoc signature.
- Reconcile README, requirement coverage, known issues, test results and roadmap; no future feature should be described as working.
- Record findings with severity, source location, reproduction, expected/observed result and evidence. Fix critical correctness bugs before broad feature work.
- Refresh HANDOFF.md with the audited commit, actual tests and next concrete action.

Suggested report fields: audit date, commit, environment, claim checked, evidence, result (pass/fail/blocked/not run), impact, recommended change. Keep private media and personal machine identifiers out of committed evidence.
