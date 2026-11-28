#!/bin/bash
# Count Swift files, lines and splinters (< 50 lines) per area. Optional: one area path.
cd "$(git rev-parse --show-toplevel)" || exit 1
git ls-files -- "${1:-.}" | grep '\.swift$' | while read -r f; do
    printf '%s %s\n' "$(echo "$f" | cut -d/ -f1-2)" "$(wc -l < "$f")"
done | awk '{n[$1]++; l[$1]+=$2; if ($2<50) s[$1]++; N++; L+=$2; if ($2<50) S++}
END {for (a in n) printf "%-28s %5d Dateien %7d Zeilen %5d Splitter\n", a, n[a], l[a], s[a] | "sort -k2 -rn";
     close("sort -k2 -rn"); printf "%-28s %5d Dateien %7d Zeilen %5d Splitter\n", "GESAMT", N, L, S}'
