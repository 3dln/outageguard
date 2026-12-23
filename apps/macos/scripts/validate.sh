#!/usr/bin/env bash
# Local validation helper used by CI and contributors.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
MACOS="${ROOT}/apps/macos"

bash -n "${MACOS}/scripts/package-app.sh"
bash -n "${MACOS}/scripts/validate.sh"
python3 -m json.tool "${ROOT}/config.example.json" > /dev/null
python3 -m json.tool "${MACOS}/config.example.json" > /dev/null

cd "$MACOS"
swift build
swift test
swift run OutageGuard --validate-config "${ROOT}/config.example.json"

echo "Validation OK"
