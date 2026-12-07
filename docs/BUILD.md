# Build, run and distribution

## Toolchain

- Apple Silicon Mac. Deployment target: macOS 14.0.
- Xcode 26 or newer / macOS 26 SDK or newer to compile the optional, availability-guarded VideoToolbox capability probe. Core MetalFX Spatial itself is older; the current source includes newer probe symbols.
- Swift tools version 5.9; source builds in Swift 5 language mode.
- Tested host: macOS 27.3 build 26C5047e, Xcode 27.2 build 27B52, macOS 27.2 SDK, Swift 6.4.2, ARM64. Other OS/Xcode versions have not been tested.
- No Homebrew packages, libmpv, VLC, CocoaPods, third-party Swift packages or ML model downloads are required.

Check/select the toolchain in your own terminal:

```bash
sw_vers
xcodebuild -version
xcrun --show-sdk-version
swift --version
# Only if the wrong developer directory is selected:
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
```

## Obtain and open source

```bash
git clone https://github.com/RDBeefySquiddy/MetalFXPlayer.git
cd MetalFXPlayer
git switch feature/native-metalfx
open Package.swift
```

The package is the Xcode project entry point; a generated `.xcodeproj` is unnecessary. Select the MetalFXPlayer executable scheme and My Mac. The build script produces a Finder-launchable `.app`.

## Build and tests

```bash
./scripts/test.sh
./scripts/build-app.sh debug
./scripts/build-app.sh release
open dist/MetalFXPlayer.app
```

Scripts keep package/module caches inside `.build`, disable SwiftPM's nested build sandbox, and use the default Swift build engine. This does not change the macOS app sandbox/security settings. On this constrained development host, `dsymutil` was denied when creating release debug symbols. The tested workaround is:

```bash
DEBUG_INFO=none ./scripts/build-app.sh release
```

That omits debug information. Keep normal debug symbols for profiling in an unrestricted terminal when possible. SwiftPM may warn that user-level caches are unavailable on restricted hosts; a successful exit is still required.

Direct commands if needed:

```bash
mkdir -p .build/clang-cache
export CLANG_MODULE_CACHE_PATH="$PWD/.build/clang-cache"
swift test --disable-sandbox --cache-path "$PWD/.build/cache"
swift build --disable-sandbox --cache-path "$PWD/.build/cache" -c release --arch arm64
```

## Bundle and signing

`build-app.sh` copies the executable, `Resources/Info.plist` and SwiftPM resource bundle into `dist/MetalFXPlayer.app`. Shader resources belong in `Contents/Resources/MetalFXPlayer_MetalFXPlayer.bundle`; copying just the executable is insufficient.

The script performs local ad-hoc signing and strict verification:

```bash
codesign --force --sign - dist/MetalFXPlayer.app
codesign --verify --strict dist/MetalFXPlayer.app
file dist/MetalFXPlayer.app/Contents/MacOS/MetalFXPlayer
plutil -lint dist/MetalFXPlayer.app/Contents/Info.plist
```

The app is not notarized or Developer ID signed for distribution to other Macs. Do not describe ad-hoc signing as notarization. No security controls need to be disabled to build locally.

## GPU verification

Run from an ordinary logged-in user terminal with GPU access:

```bash
dist/MetalFXPlayer.app/Contents/MacOS/MetalFXPlayer --gpu-self-test
```

The probe does not initialize the GUI. It creates a synthetic source texture, executes the real MetalFX pipeline for Fit/Fill and checks an output pixel by test-only GPU readback. Exit 0 and `GPU SELF TEST PASSED` mean the synthetic test ran. Exit 1 with “No Metal GPU exposed to this process” is a blocked environment, not a successful GPU test.

Real playback still needs the TESTING.md matrix. Use Cmd+O for a local MP4/MOV, Cmd+M to compare MetalFX on/off, Cmd+D for stats, and Control+Cmd+F for fullscreen. The Tracks / Speed menu controls audio/subtitles/speed and encoded-bar trim.

## Git workflow

```bash
git status
git switch feature/native-metalfx
git add Sources Tests Package.swift scripts Resources docs AGENTS.md README.md CHANGELOG.md LICENSE .gitignore
git diff --cached --check
git commit -m "Describe the concrete change"
git push -u origin feature/native-metalfx
```

For an initially empty remote and the locally prepared repository, publish the initialization commit first, then the feature branch:

```bash
git push -u origin main
git push -u origin feature/native-metalfx
```

Do not use these initialization commands against an existing conflicting remote history. Fetch and inspect first. When GitHub connector access is restricted to selected repositories, enable this repository for that installation or push from your own authenticated terminal. Never put credentials in project files.
