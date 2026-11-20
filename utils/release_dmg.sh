#!/bin/bash
set -euo pipefail

case "${1:-}" in
  --help|-h)
    echo "usage: utils/release_dmg.sh"
    echo "Baut alfa_os Release mit der nächsten Baunummer, signiert mit Developer ID und notarisiert, wenn das Profil da ist."
    echo "Umgebung: ALFA_NOTARY_PROFILE (Standard alfa-notary). Resources/release_notes.json braucht einen Eintrag für den Bau."
    echo "Ausgabe: dist/alfa_os <Nummer>.dmg. Protokoll: .build/release/release.log"
    exit 0 ;;
esac


ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAME="$(sed -n 's/^name: *//p' "$ROOT/project.yml" | head -n 1)"
TEAM="$(sed -n 's/^ *DEVELOPMENT_TEAM: *//p' "$ROOT/project.yml" | head -n 1)"
PROFILE="${ALFA_NOTARY_PROFILE:-alfa-notary}"
OUT="$ROOT/dist"
WORK="$ROOT/.build/release"
LOG="$WORK/release.log"
LAST="$( (ls -1 "$OUT" 2>/dev/null || true) | sed -En "s/^$NAME ([0-9]+)\.(app|dmg)$/\1/p" | sort -n | tail -n 1)"
LAST="${LAST:-1000}"
NUMBER=$((LAST + 1))
DMG="$OUT/$NAME $NUMBER.dmg"
STAGE="$WORK/stage"
NOTES="$ROOT/Resources/release_notes.json"

python3 -I -c 'import json, sys; sys.exit(0 if any(e["build"] == int(sys.argv[2]) for e in json.load(open(sys.argv[1]))) else 1)' "$NOTES" "$NUMBER" || {
  echo "Resources/release_notes.json hat keinen Eintrag für Bau $NUMBER. Erst oben eintragen: was der Bauherr sieht und wo." >&2
  exit 1
}
IDENTITY="$(security find-identity -v -p codesigning | awk -v team="($TEAM)" '/Developer ID Application/ && index($0, team) { print $2; exit }')"
[ -n "$IDENTITY" ] || { echo "Kein Zertifikat „Developer ID Application“ für $TEAM im Schlüsselbund" >&2; exit 1; }

mkdir -p "$WORK" "$OUT"
: >"$LOG"
trap '[ "${DONE:-}" = 1 ] || rm -f "$DMG"' EXIT
cd "$ROOT"

echo "Bau $NUMBER, Release, signiert mit Developer ID ($TEAM)"
xcodegen generate >>"$LOG" 2>&1 || { tail -n 30 "$LOG" >&2; exit 1; }
xcodebuild -project "$NAME.xcodeproj" -scheme "$NAME" -configuration Release -derivedDataPath "$WORK/derived" \
  CURRENT_PROJECT_VERSION="$NUMBER" CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$IDENTITY" \
  DEVELOPMENT_TEAM="$TEAM" OTHER_CODE_SIGN_FLAGS="--timestamp" build -quiet >>"$LOG" 2>&1 || { tail -n 30 "$LOG" >&2; exit 1; }

APP="$WORK/derived/Build/Products/Release/$NAME.app"
codesign --verify --deep --strict "$APP"

rm -rf "$STAGE"
mkdir -p "$STAGE"
ditto "$APP" "$STAGE/$NAME.app"
ln -s /Applications "$STAGE/Programme"
rm -f "$DMG"
hdiutil create -volname "$NAME $NUMBER" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >>"$LOG" 2>&1
codesign --sign "$IDENTITY" --timestamp "$DMG"
DONE=1

if xcrun notarytool history --keychain-profile "$PROFILE" >/dev/null 2>&1; then
  echo "Notarisierung bei Apple läuft …"
  xcrun notarytool submit "$DMG" --keychain-profile "$PROFILE" --wait | tee -a "$LOG"
  xcrun stapler staple "$DMG" >>"$LOG" 2>&1
  spctl --assess --type open --context context:primary-signature -v "$DMG"
  echo "$DMG (notarisiert)"
else
  echo "$DMG (signiert, nicht notarisiert: Profil „$PROFILE“ fehlt im Schlüsselbund)"
  echo "Einmalig einrichten: xcrun notarytool store-credentials \"$PROFILE\" --apple-id <deine Apple-ID> --team-id $TEAM"
fi
