#!/bin/sh
# Inventar aus der Ordnerstruktur. Aufruf: inventar.sh PROJEKTE_ORDNER ARBEITSORDNER
# Schreibt ARBEITSORDNER/inv/angebot_paths.txt und ARBEITSORDNER/inv/werkzeichnung_ordner.txt.
P="$1"; W="$2"
mkdir -p "$W/inv"
find "$P" -type f \( -iname "*.pdf" -o -iname "*.numbers" -o -iname "*.xlsx" -o -iname "*.vwx" -o -iname "*.dwg" \) \
  -path "*ngebot*" > "$W/inv/angebot_paths.txt" 2>/dev/null
find "$P" -type f -iname "*.pdf" \( -ipath "*werkszeichnung*" -o -ipath "*werkzeichnung*" -o -ipath "*werkplan*" -o -ipath "*werkstattzeichn*" \) \
  > "$W/inv/werkzeichnung_ordner.txt" 2>/dev/null
wc -l "$W/inv/angebot_paths.txt" "$W/inv/werkzeichnung_ordner.txt"
