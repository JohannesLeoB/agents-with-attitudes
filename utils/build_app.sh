#!/bin/bash
set -euo pipefail

case "${1:-}" in
  --help|-h)
    echo "usage: utils/build_app.sh"
    echo "Baut alfa_os Debug mit der nächsten Baunummer; Resources/release_notes.json braucht dafür einen Eintrag."
    echo "Ausgabe: dist/alfa_os <Nummer>.app und eine Zeile mit Pfad, Version und Baunummer. Protokoll: .build/xcode/build.log"
    exit 0 ;;
esac


ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAME="$(sed -n 's/^name: *//p' "$ROOT/project.yml" | head -n 1)"
VERSION="$(sed -n 's/^ *MARKETING_VERSION: *"\{0,1\}\([^"]*\)"\{0,1\} *$/\1/p' "$ROOT/project.yml" | head -n 1)"
OUT="$ROOT/dist"
WORK="$ROOT/.build/xcode"
LOG="$WORK/build.log"
LAST="$( (ls -1 "$OUT" 2>/dev/null || true) | sed -En "s/^$NAME ([0-9]+)\.(app|dmg)$/\1/p" | sort -n | tail -n 1)"
LAST="${LAST:-1000}"
NUMBER=$((LAST + 1))
TARGET="$OUT/$NAME $NUMBER.app"
NOTES="$ROOT/Resources/release_notes.json"

python3 -I -c 'import json, sys; sys.exit(0 if any(e["build"] == int(sys.argv[2]) for e in json.load(open(sys.argv[1]))) else 1)' "$NOTES" "$NUMBER" || {
  echo "Resources/release_notes.json hat keinen Eintrag für Bau $NUMBER. Erst oben eintragen: was der Bauherr sieht und wo." >&2
  exit 1
}

mkdir -p "$WORK" "$OUT"
: >"$LOG"

cd "$ROOT"
xcodegen generate >>"$LOG" 2>&1 || { tail -n 30 "$LOG" >&2; exit 1; }
xcodebuild -project "$NAME.xcodeproj" -scheme "$NAME" -configuration Debug \
  -derivedDataPath "$WORK" CURRENT_PROJECT_VERSION="$NUMBER" build -quiet >>"$LOG" 2>&1 || { tail -n 30 "$LOG" >&2; exit 1; }

ditto "$WORK/Build/Products/Debug/$NAME.app" "$TARGET"
echo "$TARGET ($VERSION, build $NUMBER)"

KEEP=3
(ls -1 "$OUT" 2>/dev/null || true) | sed -En "s/^$NAME ([0-9]+)\.(app|dmg)$/\1 &/p" | sort -n \
  | awk -v keep="$KEEP" '{ line[NR] = $0 } END { for (i = 1; i <= NR - keep; i++) print line[i] }' \
  | cut -d' ' -f2- | while read -r old; do rm -rf "$OUT/$old"; done
