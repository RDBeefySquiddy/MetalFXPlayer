#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
configuration="${1:-release}"
case "$configuration" in debug|release) ;; *) echo "Usage: $0 [debug|release]" >&2; exit 2;; esac
mkdir -p .build/clang-cache
export CLANG_MODULE_CACHE_PATH="$PWD/.build/clang-cache"
build_options=(--disable-sandbox --cache-path "$PWD/.build/cache" --configuration "$configuration" --arch arm64)
# Swift 6.4's default build engine invokes dsymutil for release DWARF.
# Use DEBUG_INFO=none when a restricted build host cannot run dsymutil.
if [[ "${DEBUG_INFO:-}" == "none" ]]; then build_options+=(-debug-info-format none); fi
swift build "${build_options[@]}"
bin_path="$(swift build "${build_options[@]}" --show-bin-path)"
app_path="$PWD/dist/MetalFXPlayer.app"
mkdir -p "$app_path/Contents/MacOS" "$app_path/Contents/Resources"
cp "$bin_path/MetalFXPlayer" "$app_path/Contents/MacOS/"
cp Resources/Info.plist "$app_path/Contents/Info.plist"
for bundle in "$bin_path"/*.bundle; do
  if [[ -d "$bundle" ]]; then
    cp -R "$bundle" "$app_path/Contents/Resources/"
  fi
done
codesign --force --sign - "$app_path"
codesign --verify --strict "$app_path"
echo "Built $app_path"
