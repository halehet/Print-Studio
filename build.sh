#!/bin/bash
# Builds an ad-hoc-signed Print Studio.app. Installs to ~/Applications by default.
set -euo pipefail
cd "$(dirname "$0")"

PRINT_STUDIO_SCRATCH="${PRINT_STUDIO_BUILD_DIR:-$PWD/.build}"
PRINT_STUDIO_APP="$HOME/Applications/Print Studio.app"
PRINT_STUDIO_OPEN=false
while [ "$#" -gt 0 ]; do
    case "$1" in
        --output) PRINT_STUDIO_APP="$2"; shift 2 ;;
        --open) PRINT_STUDIO_OPEN=true; shift ;;
        *) echo "Usage: ./build.sh [--output /path/to/Print\ Studio.app] [--open]" >&2; exit 2 ;;
    esac
done
case "$PRINT_STUDIO_APP" in
    /*.app) ;;
    *) echo "The output must be an absolute .app path." >&2; exit 2 ;;
esac

echo "Building (the first build compiles the color engine, give it a minute)..."
swift build -c release --scratch-path "$PRINT_STUDIO_SCRATCH"
PRINT_STUDIO_BIN="$(swift build -c release --scratch-path "$PRINT_STUDIO_SCRATCH" --show-bin-path)/PrintStudio"

PRINT_STUDIO_PARENT="$(dirname "$PRINT_STUDIO_APP")"
mkdir -p "$PRINT_STUDIO_PARENT"
PRINT_STUDIO_STAGE="$(mktemp -d "${TMPDIR:-/tmp}/PrintStudio-build.XXXXXX")"
trap 'rm -rf "$PRINT_STUDIO_STAGE"' EXIT
PRINT_STUDIO_BUNDLE="$PRINT_STUDIO_STAGE/Print Studio.app"
mkdir -p "$PRINT_STUDIO_BUNDLE/Contents/MacOS" "$PRINT_STUDIO_BUNDLE/Contents/Resources"
cp -X "$PRINT_STUDIO_BIN" "$PRINT_STUDIO_BUNDLE/Contents/MacOS/PrintStudio"
cp -X Info.plist "$PRINT_STUDIO_BUNDLE/Contents/Info.plist"
cp -X AppIcon.icns "$PRINT_STUDIO_BUNDLE/Contents/Resources/AppIcon.icns"
# Finder metadata inherited by copied files is not permitted in a signed bundle.
xattr -cr "$PRINT_STUDIO_BUNDLE"
codesign --force --deep --sign - "$PRINT_STUDIO_BUNDLE"
codesign --verify --deep --strict "$PRINT_STUDIO_BUNDLE"
if [ -e "$PRINT_STUDIO_APP" ]; then
    PRINT_STUDIO_EXISTING_ID="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$PRINT_STUDIO_APP/Contents/Info.plist" 2>/dev/null || true)"
    if [ "$PRINT_STUDIO_EXISTING_ID" != "io.github.halehet.printstudio" ]; then
        echo "Refusing to replace an unrelated app at $PRINT_STUDIO_APP" >&2
        exit 1
    fi
    mv "$PRINT_STUDIO_APP" "$PRINT_STUDIO_STAGE/Previous.app"
fi
if ! mv "$PRINT_STUDIO_BUNDLE" "$PRINT_STUDIO_APP"; then
    if [ -e "$PRINT_STUDIO_STAGE/Previous.app" ]; then
        mv "$PRINT_STUDIO_STAGE/Previous.app" "$PRINT_STUDIO_APP"
    fi
    exit 1
fi

echo ""
echo "Built: $PRINT_STUDIO_APP"
if $PRINT_STUDIO_OPEN; then open "$PRINT_STUDIO_APP"; fi
