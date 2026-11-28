#!/bin/bash
# Starts a shell hidden, waits until the plan is drawn, then reads memory and idle CPU of all its processes.
cd "$(dirname "$0")"
shell=$1
rm -f out/$shell.json out/$shell.png
before=$(ps -A -o pid= | sort -n)
t0=$(python3 -c 'import time; print(int(time.time()*1000))')
if [ "$shell" = electron ]; then
  ALFA_MEASURE=1 ALFA_T0=$t0 shell-electron/node_modules/.bin/electron shell-electron >/dev/null 2>&1 &
else
  ALFA_MEASURE=1 ALFA_T0=$t0 shell-swift/.build/release/DrawsShell >/dev/null 2>&1 &
fi
main=$!
for i in $(seq 1 300); do [ -f out/$shell.json ] && break; sleep 0.1; done
sleep 4
new=$(comm -13 <(echo "$before") <(ps -A -o pid= | sort -n) | tr '\n' ' ')
mine=""
for p in $new; do
  c=$(ps -o comm= -p $p 2>/dev/null)
  case "$c" in *Electron*|*electron*|*DrawsShell*|*WebKit*|*WebContent*|*Networking*|*GPU*) mine="$mine $p";; esac
done
rss=$(ps -o rss= -p $(echo $mine | tr ' ' ',') | awk '{s+=$1} END {printf "%.0f", s/1024}')
cpu=$(top -l 3 -s 2 -stats pid,cpu -pid $(echo $mine | sed 's/ / -pid /g') 2>/dev/null | awk '/^PID/{n++} n==3 && $1 ~ /^[0-9]+$/ {s+=$2} END {printf "%.1f", s}')
echo "$shell: $(cat out/$shell.json) speicher_mb=$rss leerlauf_cpu=$cpu prozesse=$(echo $mine | wc -w | tr -d ' ')"
kill $main 2>/dev/null; sleep 1; kill -9 $main 2>/dev/null
