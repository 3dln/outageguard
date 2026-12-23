#!/usr/bin/env bash
# Build OutageGuard.app (and optionally a .dmg) from the SwiftPM package.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="${ROOT}/dist"
APP="${DIST}/OutageGuard.app"
CONTENTS="${APP}/Contents"
MACOS_DIR="${CONTENTS}/MacOS"
RES_DIR="${CONTENTS}/Resources"
MAKE_DMG=0

for arg in "$@"; do
  case "$arg" in
    --dmg) MAKE_DMG=1 ;;
    -h|--help)
      echo "Usage: $0 [--dmg]"
      exit 0
      ;;
    *)
      echo "Unknown argument: $arg" >&2
      exit 1
      ;;
  esac
done

cd "$ROOT"
swift build -c release --product OutageGuard

BIN_DIR="$(swift build -c release --show-bin-path)"
BINARY="${BIN_DIR}/OutageGuard"
if [[ ! -x "$BINARY" ]]; then
  echo "Release binary not found at $BINARY" >&2
  exit 1
fi

rm -rf "$APP"
mkdir -p "$MACOS_DIR" "$RES_DIR"
cp "$BINARY" "${MACOS_DIR}/OutageGuard"
cp "${ROOT}/Resources/Info.plist" "${CONTENTS}/Info.plist"

# SwiftPM resource bundle (localization).
shopt -s nullglob
for bundle in "${BIN_DIR}"/*.bundle; do
  cp -R "$bundle" "$RES_DIR/"
done
shopt -u nullglob

# Ad-hoc sign so Gatekeeper can launch a locally built copy.
codesign --force --deep --sign - "$APP"

echo "Built ${APP}"

if [[ "$MAKE_DMG" -eq 1 ]]; then
  DMG="${DIST}/OutageGuard.dmg"
  rm -f "$DMG"
  hdiutil create -volname "OutageGuard" -srcfolder "$APP" -ov -format UDZO "$DMG"
  echo "Built ${DMG}"
fi
