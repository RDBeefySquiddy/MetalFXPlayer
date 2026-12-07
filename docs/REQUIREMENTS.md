# Requirements and implementation coverage

Coverage describes code present in the initial implementation. Runtime proof belongs in `TESTING.md`.

| ID | Requirement / acceptance | Coverage |
| --- | --- | --- |
| R01 | Genuine native MetalFX Spatial; runtime capability and initialization checks | Implemented in MetalFXPipeline; GPU verification recorded separately |
| R02 | Fit preserves aspect; 1080p → 3840 × 2160 inside 5120 × 2160 | Implemented; geometry test |
| R03 | Fill crops proportionally; 1920 × 810 input → 5120 × 2160 | Implemented; geometry test |
| R04 | Stretch only after explicit selection | Implemented; default is Fit |
| R05 | Drawable uses backing pixels; report active display mode separately | Implemented; real display transitions need manual verification |
| R06 | Fullscreen / resize / screen changes reconfigure scaler and textures | Implemented; manual matrix pending |
| R07 | Reuse mature decoding, audio, synchronization and seeking | AVPlayer; no custom decoder |
| R08 | Open/drop local files, pause, seek, volume, speed | Implemented; runtime checks pending |
| R09 | Audio and subtitle track selection | AVFoundation groups; subtitles use native composition and bypass MetalFX |
| R10 | MP4 / MOV, common H.264 and HEVC | AVFoundation-supported media only; individual files require testing |
| R11 | MKV, broad AV1/VP9 and software decode fallback | Not implemented as a universal backend; capability depends on AVFoundation |
| R12 | No CPU full-frame readback in playback | Implemented GPU path; synthetic self-test is explicitly separate |
| R13 | Correct SDR primaries / range / transfer | Explicit Rec.709 primaries + sRGB BGRA request and sRGB drawable; chart validation pending |
| R14 | HDR and wide gamut retained transparently | Native AVPlayerLayer fallback; custom MetalFX HDR is deferred |
| R15 | Preserve transformed/anamorphic/clean-aperture media | Native fallback, pending format fixtures |
| R16 | No fake decoder, ANE, dropped-frame or benchmark claims | Overlay marks unavailable metrics; GPU timings measured only when available |
| R17 | Bypass for no benefit / unsupported scaler / GPU errors / sustained overload | Implemented; fault injection and overload validation pending |
| R18 | Auto output and optional 1080p / 1440p / 2160p / ultrawide caps | Implemented internal bounding caps; aspect ratio is retained |
| R19 | Encoded black-bar removal | Manual no-trim / 12.5% top-bottom preset on custom SDR path; automatic detection deferred |
| R20 | Offline local playback, no telemetry/accounts/network dependencies | Implemented; only Apple system frameworks |
| R21 | Native ARM64 app, reproducible build and separate audit/handoff docs | Implemented; see build and test records |

Performance goals: 720p/1080p to 2160p, ultrawide films to 5120 × 2160, 24/30 fps and 60 fps where feasible. These are targets, not measured guarantees. Preserve original frame timing; interpolation is off and no frame-generation feature exists.

No invented “balanced/quality” presets are exposed. Internal output caps are concrete resource/quality controls; Auto is the default. Turning MetalFX off uses ordinary GPU sampling, not a different claimed AI upscaler.
