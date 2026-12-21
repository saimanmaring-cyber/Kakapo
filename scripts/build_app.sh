#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_NAME="Kakapo"
BUILD_CONFIG="${BUILD_CONFIG:-release}"
OUTPUT_APP="${OUTPUT_APP:-$PROJECT_DIR/$APP_NAME.app}"

cd "$PROJECT_DIR"

echo "Building $APP_NAME ($BUILD_CONFIG)..."
swift build -c "$BUILD_CONFIG"

BIN_PATH="$PROJECT_DIR/.build/$BUILD_CONFIG/$APP_NAME"
if [[ ! -f "$BIN_PATH" ]]; then
    BIN_PATH="$(swift build -c "$BUILD_CONFIG" --show-bin-path)/$APP_NAME"
fi

if [[ ! -f "$BIN_PATH" ]]; then
    echo "error: built executable not found at $BIN_PATH" >&2
    exit 1
fi

echo "Assembling $OUTPUT_APP..."
rm -rf "$OUTPUT_APP"
mkdir -p "$OUTPUT_APP/Contents/MacOS" "$OUTPUT_APP/Contents/Resources"

cp "$BIN_PATH" "$OUTPUT_APP/Contents/MacOS/$APP_NAME"
chmod +x "$OUTPUT_APP/Contents/MacOS/$APP_NAME"
cp "$PROJECT_DIR/App/Info.plist" "$OUTPUT_APP/Contents/Info.plist"
printf "APPL????" > "$OUTPUT_APP/Contents/PkgInfo"

if [[ -d "$PROJECT_DIR/Resources" ]]; then
    cp -a "$PROJECT_DIR/Resources/." "$OUTPUT_APP/Contents/Resources/"
fi

if [[ -f "$PROJECT_DIR/App/PrivacyInfo.xcprivacy" ]]; then
    cp "$PROJECT_DIR/App/PrivacyInfo.xcprivacy" "$OUTPUT_APP/Contents/Resources/PrivacyInfo.xcprivacy"
fi

if [[ -n "${CODESIGN_IDENTITY:-}" ]]; then
    echo "Signing with Developer ID + Hardened Runtime..."
    codesign --force --deep --options runtime --timestamp \
        --sign "$CODESIGN_IDENTITY" "$OUTPUT_APP"
else
    echo "Ad-hoc signing (set CODESIGN_IDENTITY for distribution)..."
    codesign --force --deep --sign - "$OUTPUT_APP"
fi

codesign --verify --deep --strict --verbose=2 "$OUTPUT_APP"
echo "Done: $OUTPUT_APP"
