#!/bin/bash
# Screenshots of the running views: tools/shoot.sh <outdir> [dark]
out=$1; mkdir -p "$out"; profile=$(mktemp -d)
npx vite --port 1421 --strictPort >/dev/null 2>&1 & server=$!
sleep 3
flags=(); [ "$2" = dark ] && flags=(--blink-settings=preferredColorScheme=0)
shot() {
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu --user-data-dir="$profile/$1" "${flags[@]}" \
    --window-size=1512,982 --force-device-scale-factor=1.5 --virtual-time-budget=4000 --screenshot="$out/$1.png" "http://localhost:1421/?$2" >/dev/null 2>&1
}
shot mail "area=mail"
shot draft "area=mail&open=h2&draft=1"
shot me "area=settings&group=me&card=profile"
shot integrations "area=settings&group=connections&card=claude"
shot mailsettings "area=settings&group=mail&card=mailboxes"
shot areas "area=settings&group=areas"
shot projects "area=settings&group=projects&card=form:complete"
shot system "area=settings&group=system&card=assistant"
pkill -P $server; kill $server
