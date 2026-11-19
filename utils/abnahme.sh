#!/bin/bash
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAME="$(sed -n 's/^name: *//p' "$ROOT/project.yml" | head -n 1)"
FOLDER="abnahmen"
OUT="$ROOT/.build/abnahme"
BUILD="$ROOT/.build/abnahme-bau"
LIMIT=120
BUDGET=480

cd "$ROOT" || exit 1

if [ $# -gt 0 ]; then
  APP="$1"
else
  mkdir -p "$BUILD"
  if ! { xcodegen generate >"$BUILD/build.log" 2>&1 &&
    xcodebuild -project "$NAME.xcodeproj" -scheme "$NAME" -configuration Debug -derivedDataPath "$BUILD" build -quiet >>"$BUILD/build.log" 2>&1; }; then
    echo "Abnahme: alfa_os baut nicht. Protokoll: $BUILD/build.log" >&2
    grep -E 'error:' "$BUILD/build.log" | sort -u | head -n 15 >&2
    exit 1
  fi
  APP="$BUILD/Build/Products/Debug/$NAME.app"
fi
BINARY="$APP/Contents/MacOS/$NAME"
[ -x "$BINARY" ] || { echo "Abnahme: keine App unter $APP" >&2; exit 1; }

rm -rf "$OUT"
SOURCE="$OUT/_szenarien"
mkdir -p "$SOURCE"
NEW="$OUT/_neu.txt"
: >"$NEW"
LOCAL="$OUT/_lokal.txt"
: >"$LOCAL"

if git rev-parse --verify -q origin/main >/dev/null; then
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    relative="${path#"$FOLDER"/}"
    mkdir -p "$SOURCE/$(dirname "$relative")"
    git show "origin/main:$path" >"$SOURCE/$relative"
    if [ -f "$path" ] && ! cmp -s "$path" "$SOURCE/$relative"; then echo "$relative" >>"$LOCAL"; fi
  done < <(git -c core.quotePath=false ls-tree -r --name-only origin/main -- "$FOLDER/")
fi

if [ -d "$FOLDER" ]; then
  while IFS= read -r path; do
    relative="${path#"$FOLDER"/}"
    [ -e "$SOURCE/$relative" ] && continue
    mkdir -p "$SOURCE/$(dirname "$relative")"
    cp "$path" "$SOURCE/$relative"
    echo "$relative" >>"$NEW"
  done < <(find "$FOLDER" -type f ! -name '.DS_Store' | sort)
fi

shopt -s nullglob
SCENARIOS=("$SOURCE"/*.json)
if [ ${#SCENARIOS[@]} -eq 0 ]; then
  echo "Abnahme: keine Szenarien in $FOLDER/."
  exit 0
fi

START=$SECONDS
for scenario in "${SCENARIOS[@]}"; do
  stem="$(basename "$scenario" .json)"
  target="$OUT/$stem"
  mkdir -p "$target"
  left=$((BUDGET - (SECONDS - START)))
  if [ "$left" -le 0 ]; then
    echo "keine Zeit mehr" >"$target/protokoll.txt"
    echo "?" >"$target/exit.txt"
    continue
  fi
  [ "$left" -lt "$LIMIT" ] || left=$LIMIT
  home="$(mktemp -d "${TMPDIR:-/tmp}/abnahme-home.XXXXXX")"
  HOME="$home" CFFIXED_USER_HOME="$home" "$BINARY" --abnahme "$scenario" --abnahme-out "$target" \
    -AppleLanguages '(de)' -AppleLocale de_DE >"$target/protokoll.txt" 2>&1 &
  pid=$!
  ( sleep "$left" && kill -9 "$pid" ) >/dev/null 2>&1 &
  watchdog=$!
  wait "$pid"
  echo "$?" >"$target/exit.txt"
  pkill -P "$watchdog" 2>/dev/null
  kill "$watchdog" 2>/dev/null
  wait "$watchdog" 2>/dev/null
  rm -rf "$home"
done

python3 -I - "$OUT" "$NEW" "$LOCAL" "$SOURCE" <<'PY'
import html
import json
import os
import sys

out, new_list, local_list, source = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
PLAIN = {"stateLine", "draft", "steps", "sources", "suggestions", "fileCards", "files", "fileStrip", "rail", "orb", "rating", "blob", "network"}


def value(raw):
    if isinstance(raw, bool):
        return "true" if raw else "false"
    return str(raw)


def mismatches(scenario, data):
    problems = []
    results = list(data["steps"])
    for step in scenario["steps"]:
        wanted = [(entry["check"], entry.get("title") or entry["check"]) for entry in step.get("expect") or []]
        if step["do"] == "everyArea":
            taken = []
            while results and results[0]["title"].startswith(step["title"]):
                taken.append(results.pop(0))
            if not taken:
                problems.append("Schritt „%s“ fehlt im Ergebnis" % step["title"])
        elif results and results[0]["title"] == step["title"]:
            taken = [results.pop(0)]
        else:
            problems.append("Schritt „%s“ fehlt im Ergebnis" % step["title"])
            continue
        for result in taken:
            if [(check["check"], check["title"]) for check in result["checks"]] != wanted:
                problems.append("Schritt „%s“: Prüfungen weichen vom Szenario ab" % result["title"])
                continue
            for entry, check in zip(step.get("expect") or [], result["checks"]):
                if entry["check"] not in PLAIN or "equals" not in entry:
                    continue
                expected = value(entry["equals"])
                if check["expected"] != expected or check["pass"] != (check["actual"] == expected):
                    problems.append("Schritt „%s“ · %s: Ergebnis stimmt nicht mit dem Szenario" % (result["title"], check["title"]))
    for result in results:
        problems.append("Schritt „%s“ steht nicht im Szenario" % result["title"])
    return problems


new = set(open(new_list, encoding="utf-8").read().split("\n")) - {""}
local = set(open(local_list, encoding="utf-8").read().split("\n")) - {""}
failed = False
lines = []
page = """<!doctype html><html lang="de"><head><meta charset="utf-8"><title>{title}</title><style>
body{{font:14px -apple-system,system-ui,sans-serif;margin:24px;background:#f4f4f2;color:#1c1c1c}}
h1{{font-size:22px;margin:0 0 4px}} .about{{color:#555;max-width:900px}} .meta{{color:#777;font-size:12px;margin:6px 0 20px}}
.flag{{display:inline-block;background:#fff3c4;border:1px solid #e6c84a;border-radius:6px;padding:2px 8px;font-size:12px;margin-left:8px}}
.step{{background:#fff;border-radius:10px;padding:16px;margin:0 0 18px;box-shadow:0 1px 2px rgba(0,0,0,.08)}}
.step h2{{font-size:16px;margin:0 0 4px}} .shots{{display:flex;gap:12px;flex-wrap:wrap;margin:10px 0}}
.shots figure{{margin:0;flex:1 1 420px}} .shots img{{width:100%;border:1px solid #ddd;border-radius:6px}}
.shots figcaption{{font-size:12px;color:#777}} table{{border-collapse:collapse;width:100%}} td,th{{text-align:left;padding:4px 8px;border-top:1px solid #eee;vertical-align:top}}
.ok{{color:#11703a;font-weight:600}} .bad{{color:#b3261e;font-weight:600}} .fail{{color:#b3261e}}
</style></head><body>{body}</body></html>"""

for file in sorted(entry for entry in os.listdir(source) if entry.endswith(".json")):
    name = file[:-len(".json")]
    folder = os.path.join(out, name)
    mark = " (neu, noch nicht abgenommen)" if file in new else ""
    if file in local:
        mark += " (lokal geändert, gilt die Fassung auf origin/main)"
    code = open(os.path.join(folder, "exit.txt"), encoding="utf-8").read().strip() if os.path.exists(os.path.join(folder, "exit.txt")) else "?"
    report = os.path.join(folder, "results.json")
    if not os.path.exists(report):
        failed = True
        lines.append("✗ %s%s: kein Ergebnis (Ausgang %s), siehe %s" % (name, mark, code, os.path.join(folder, "protokoll.txt")))
        continue
    data = json.load(open(report, encoding="utf-8"))
    scenario = json.load(open(os.path.join(source, file), encoding="utf-8"))
    checks = [(step, check) for step in data["steps"] for check in step["checks"]]
    bad = [(step, check) for step, check in checks if not check["pass"]]
    broken = [step for step in data["steps"] if step.get("failure")]
    problems = mismatches(scenario, data)
    if not checks:
        problems.append("keine einzige Prüfung")
    if data["replay"].get("left", 0):
        problems.append("Aufzeichnung nicht aufgebraucht: %d Züge übrig" % data["replay"]["left"])
    passed = data["pass"] and code == "0" and not problems and not bad and not broken
    failed = failed or not passed
    lines.append("%s %s%s: %d von %d Prüfungen grün, %d Schritte, %d Fotos" % (
        "✓" if passed else "✗", data["title"], mark, len(checks) - len(bad), len(checks), len(data["steps"]),
        sum(len(step["photos"]) for step in data["steps"])))
    for problem in problems:
        lines.append("    " + problem)
    for step in broken:
        lines.append("    Schritt „%s“ hängt: %s" % (step["title"], step["failure"]))
    for step, check in bad:
        lines.append("    %s · %s: erwartet %s, ist %s" % (step["title"], check["title"], check["expected"] or "-", check["actual"] or "-"))
    if data.get("network"):
        lines.append("    Netz abgefangen: %d Anfragen" % len(data["network"]))
    body = ["<h1>%s%s</h1>" % (html.escape(data["title"]), ("<span class=flag>%s</span>" % html.escape(mark.strip(" ()"))) if mark else "")]
    body.append("<p class=about>%s</p>" % html.escape(data.get("about", "")))
    body.append("<p class=meta>Bau %s · Sprache %s · Fenster %s · Modell %s Züge abgespielt, %s übrig · %s</p>" % (
        html.escape(data["build"]), html.escape(data["language"]), html.escape(data["window"]), data["replay"].get("served", 0),
        data["replay"].get("left", 0), "bestanden" if passed else "nicht bestanden"))
    for step in data["steps"]:
        body.append("<section class=step><h2><span class=%s>%s</span> %s</h2><p class=about>%s</p>" % (
            "ok" if step["pass"] else "bad", "✓" if step["pass"] else "✗", html.escape(step["title"]), html.escape(step.get("about", ""))))
        if step.get("failure"):
            body.append("<p class=fail>Schritt hängt: %s</p>" % html.escape(step["failure"]))
        body.append("<div class=shots>")
        for photo in step["photos"]:
            body.append("<figure><img src=\"%s\" alt=\"\"><figcaption>%s</figcaption></figure>" % (html.escape(photo["file"]), html.escape(photo["theme"])))
        body.append("</div>")
        if step["checks"]:
            body.append("<table><tr><th></th><th>Prüfung</th><th>erwartet</th><th>ist</th></tr>")
            for check in step["checks"]:
                body.append("<tr><td class=%s>%s</td><td>%s</td><td>%s</td><td>%s</td></tr>" % (
                    "ok" if check["pass"] else "bad", "✓" if check["pass"] else "✗", html.escape(check["title"]),
                    html.escape(check["expected"]), html.escape(check["actual"])))
            body.append("</table>")
        body.append("</section>")
    with open(os.path.join(folder, "index.html"), "w", encoding="utf-8") as handle:
        handle.write(page.format(title=html.escape(data["title"]), body="".join(body)))

print("Abnahme: " + ("alles grün." if not failed else "nicht bestanden."))
for line in lines:
    print(line)
print("Fotos und Kontaktbogen: " + out + "/<szenario>/index.html")
sys.exit(1 if failed else 0)
PY
