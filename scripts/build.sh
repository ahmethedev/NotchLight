#!/usr/bin/env bash
# Builds NotchLight.app into ./build.
#   ./scripts/build.sh            build only
#   ./scripts/build.sh --run      build and launch from ./build
#   ./scripts/build.sh --install  build, copy to /Applications and launch
set -euo pipefail

APP_NAME="NotchLight"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/build/$APP_NAME.app"

cd "$ROOT"
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
if [ -f "$ROOT/Resources/AppIcon.icns" ]; then
  cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

# Ad-hoc signature so macOS will launch it locally.
codesign --force --sign - "$APP"
echo "✅ $APP"

case "${1:-}" in
  --run)
    pkill -x "$APP_NAME" 2>/dev/null || true
    open "$APP"
    ;;
  --install)
    pkill -x "$APP_NAME" 2>/dev/null || true
    rm -rf "/Applications/$APP_NAME.app"
    cp -R "$APP" "/Applications/$APP_NAME.app"
    open "/Applications/$APP_NAME.app"
    echo "📦 /Applications/$APP_NAME.app"
    ;;
esac
