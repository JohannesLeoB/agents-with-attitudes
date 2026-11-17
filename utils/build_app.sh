#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAME="$(sed -n 's/^name: *//p' "$ROOT/project.yml" | head -n 1)"
VERSION="$(sed -n 's/^ *MARKETING_VERSION: *"\{0,1\}\([^"]*\)"\{0,1\} *$/\1/p' "$ROOT/project.yml" | head -n 1)"
OUT="$ROOT/dist"
WORK="$ROOT/.build/xcode"
LOG="$WORK/build.log"
LAST="$( (ls -1 "$OUT" 2>/dev/null || true) | sed -En "s/^$NAME (Probe )?([0-9]+)\.(app|dmg)$/\2/p" | sort -n | tail -n 1)"
LAST="${LAST:-1000}"
NUMBER=$((LAST + 1))
IDENTITY=()
TARGET="$OUT/$NAME $NUMBER.app"
if [ "${1:-}" = "--probe" ]; then
  IDENTITY=(PRODUCT_BUNDLE_IDENTIFIER=com.johannesleoberger.alfaos.probe "ALFA_DISPLAY_NAME=$NAME Probe" ALFA_URL_SCHEME=alfaosprobe)
  TARGET="$OUT/$NAME Probe $NUMBER.app"
fi

mkdir -p "$WORK" "$OUT"
: >"$LOG"

cd "$ROOT"
xcodegen generate >>"$LOG" 2>&1 || { tail -n 30 "$LOG" >&2; exit 1; }
xcodebuild -project "$NAME.xcodeproj" -scheme "$NAME" -configuration Debug \
  -derivedDataPath "$WORK" CURRENT_PROJECT_VERSION="$NUMBER" ${IDENTITY[@]+"${IDENTITY[@]}"} build -quiet >>"$LOG" 2>&1 || { tail -n 30 "$LOG" >&2; exit 1; }

[ -e "$TARGET" ] && { echo "$TARGET exists" >&2; exit 1; }
ditto "$WORK/Build/Products/Debug/$NAME.app" "$TARGET"
echo "$TARGET ($VERSION, build $NUMBER)"
