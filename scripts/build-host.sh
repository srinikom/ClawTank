#!/usr/bin/env bash
# Build with Command Line Tools alone, including Intel Macs running Ventura.
set -euo pipefail
cd "$(dirname "$0")/.."

arch="${ARCH:-$(uname -m)}"
deployment_target="${MACOSX_DEPLOYMENT_TARGET:-13.0}"
app="${APP_OUTPUT:-app/build/Build/Products/Release/ClawTank.app}"
sdk="$(xcrun --sdk macosx --show-sdk-path)"
cargo="${CARGO:-cargo}"
if ! command -v "$cargo" >/dev/null 2>&1 && [[ -x "$HOME/.cargo/bin/cargo" ]]; then
    cargo="$HOME/.cargo/bin/cargo"
fi

MACOSX_DEPLOYMENT_TARGET="$deployment_target" "$cargo" build --release --locked --manifest-path core/Cargo.toml
mkdir -p "$app/Contents/MacOS"
sources=()
while IFS= read -r -d '' source; do sources+=("$source"); done < <(find app/ClawTank -name '*.swift' -print0)
xcrun swiftc -O -whole-module-optimization -swift-version 5 -module-name ClawTank \
    -target "$arch-apple-macosx$deployment_target" -sdk "$sdk" \
    -I core/include -L core/target/release \
    -import-objc-header app/ClawTank/Private/ClawTank-Bridging-Header.h \
    "${sources[@]}" -lclawtank_core -lz -liconv \
    -framework CoreFoundation -framework Security -framework SystemConfiguration \
    -o "$app/Contents/MacOS/ClawTank"
cp core/target/release/clawtank-mcp "$app/Contents/MacOS/"
cp app/ClawTank/Info.plist "$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c 'Set :CFBundleDevelopmentRegion en' "$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c 'Set :CFBundleExecutable ClawTank' "$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier dev.clawtank.ClawTank' "$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c 'Set :CFBundleName ClawTank' "$app/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :LSMinimumSystemVersion $deployment_target" "$app/Contents/Info.plist"
codesign --force --sign - --options runtime --timestamp=none "$app/Contents/MacOS/clawtank-mcp"
codesign --force --sign - --options runtime --timestamp=none "$app"
echo "Built $app ($arch, macOS $deployment_target+)"
