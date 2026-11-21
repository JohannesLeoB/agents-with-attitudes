
DAS HIER IHR FUCKER WAS DAS WAS GELTEN SOLLTE, UNNÜTZES AGENTEN BETRÜGER PACK!!!!







#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NAME="$(sed -n 's/^name: *//p' "$ROOT/project.yml" | head -n 1)"
OUT="$ROOT/.build/bauteilbogen"

if [ $# -gt 0 ]; then
  APP="${1%/}"
else
  LAST="$( (ls -1 "$ROOT/dist" 2>/dev/null || true) | sed -En "s/^$NAME ([0-9]+)\.app$/\1/p" | sort -n | tail -n 1)"
  [ -n "$LAST" ] || { echo "Kein Bau in dist/. Aufruf: utils/bauteilbogen.sh <Pfad zur .app>" >&2; exit 1; }
  APP="$ROOT/dist/$NAME $LAST.app"
fi

BINARY="$APP/Contents/MacOS/$NAME"
[ -x "$BINARY" ] || { echo "$BINARY fehlt" >&2; exit 1; }
[ -f "$APP/Contents/Resources/parts_sheet.json" ] || { echo "$APP kennt --bauteilbogen noch nicht (älterer Bau)" >&2; exit 1; }

rm -rf "$OUT"
mkdir -p "$OUT"
"$BINARY" --bauteilbogen "$OUT"
"$BINARY" -AppleLanguages "(en)" -AppleLocale en_US --bauteilbogen-welt "$OUT/worst/en"
cp "$ROOT/Resources/tokens.css" "$OUT/tokens.css"

python3 -I - "$OUT" "$ROOT/Sources/Chrome" "$APP" <<'PYTHON'
import glob
import html
import json
import os
import re
import sys

out, chrome, app = sys.argv[1], sys.argv[2], sys.argv[3]
manifest = json.load(open(os.path.join(out, "bauteilbogen.json"), encoding="utf-8"))

GROUPS = [
    ("lane", "Spalte"), ("rows", "Zeilen"), ("cards", "Karten"), ("deck", "Stapel"), ("menus", "Menüs und Befehle"),
    ("buttons", "Knöpfe"), ("fields", "Felder"), ("marks", "Zeichen"), ("notices", "Hinweise"), ("drawing", "Zeichnung"),
]
OWNER = re.compile(r"^(?:public\s+)?(?:struct|enum|extension)\s+([A-Za-z_]\w*)", re.M)


def signatures():
    found = {}
    base = os.path.dirname(os.path.dirname(chrome))
    for path in sorted(glob.glob(os.path.join(chrome, "**", "*.swift"), recursive=True)):
        text = open(path, encoding="utf-8").read()
        owners = [(m.start(), m.group(1)) for m in OWNER.finditer(text)]
        for m in re.finditer(r"public init\b", text):
            owner = [name for at, name in owners if at < m.start()]
            if not owner:
                continue
            depth, cursor = 0, text.find("(", m.start())
            while cursor < len(text):
                depth += {"(": 1, ")": -1}.get(text[cursor], 0)
                if depth == 0:
                    break
                cursor += 1
            entry = found.setdefault(owner[-1], {"file": os.path.relpath(path, base), "inits": []})
            entry["inits"].append(re.sub(r"\s+", " ", text[m.start() + len("public "):cursor + 1]))
    return found


inits = signatures()
for part in manifest["parts"]:
    entry = inits.get(part["name"], {})
    part["source"] = entry.get("file")
    part["inits"] = entry.get("inits", [])
json.dump(manifest, open(os.path.join(out, "bauteilbogen.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2, sort_keys=True)

e = html.escape


def picture(images, width, alt):
    return ('<picture><source srcset="%s" media="(prefers-color-scheme: dark)"><img src="%s" width="%d" alt="%s" loading="lazy"></picture>'
            % (e(images["dark"]), e(images["light"]), round(width), e(alt)))


def values(pairs):
    if not pairs:
        return ""
    return "<dl>" + "".join("<dt>%s</dt><dd>%s</dd>" % (e(k), e(v)) for k, v in sorted(pairs.items())) + "</dl>"


parts = manifest["parts"]
states = sum(len(p["states"]) for p in parts)
raster = manifest["raster"]
rows = "".join("<tr><th>%s</th><td>%s</td></tr>" % (e(k), e(("%g" % v))) for k, v in sorted(raster.items()))
nav, body = [], []
for key, title in GROUPS:
    members = [p for p in parts if p["group"] == key]
    if not members:
        continue
    nav.append('<a href="#%s">%s</a>' % (key, e(title)))
    body.append('<section id="%s"><h2>%s</h2>' % (key, e(title)))
    for part in members:
        source = ' <span class="source">%s</span>' % e(part["source"]) if part.get("source") else ""
        body.append('<article id="%s"><h3>%s%s</h3>' % (e(part["name"]), e(part["name"]), source))
        if part["inits"]:
            body.append("<details><summary>Parameter</summary>" + "".join("<pre>%s</pre>" % e(s) for s in part["inits"]) + "</details>")
        body.append('<div class="states">')
        for state in part["states"]:
            body.append('<figure>%s<figcaption><b>%s</b> <span>%s × %s</span>%s</figcaption></figure>'
                        % (picture(state["images"], state["width"], part["name"] + " " + state["state"]), e(state["state"]),
                           "%g" % state["width"], "%g" % state["height"], values(state["values"])))
        body.append("</div></article>")
    body.append("</section>")

page = """<!doctype html>
<html lang="de">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Bauteilbogen</title>
<link rel="stylesheet" href="tokens.css">
<style>
:root { color-scheme: light dark; }
* { box-sizing: border-box; }
body { margin: 0; background: var(--color-ground, #fff); color: var(--color-ink, #171717);
  font: 13px/1.45 Geist, "SF Pro Text", system-ui, sans-serif; }
header, main { max-width: 1200px; margin: 0 auto; padding: 16px; }
header p { color: var(--color-inkTertiary, #6b6b6b); margin: 4px 0 12px; }
h1 { font-size: 22px; margin: 8px 0 0; font-weight: 600; }
h2 { font-size: 18px; margin: 40px 0 8px; padding-top: 12px; border-top: 1px solid var(--color-line, #e8e8e8); font-weight: 600; }
h3 { font-size: 14px; margin: 24px 0 8px; font-weight: 600; }
nav { display: flex; flex-wrap: wrap; gap: 6px; }
nav a { color: inherit; text-decoration: none; border: 1px solid var(--color-lineStrong, #d9d9d9); border-radius: 999px; padding: 2px 10px; }
.source { font-weight: 400; color: var(--color-inkTertiary, #6b6b6b); font-size: 12px; }
.states { display: flex; flex-wrap: wrap; gap: 16px; align-items: flex-start; }
figure { margin: 0; max-width: 100%%; }
img { display: block; max-width: 100%%; height: auto; border-radius: 6px; outline: 1px solid var(--color-line, #e8e8e8); }
figcaption { margin-top: 6px; font-size: 12px; color: var(--color-inkSecondary, #4d4d4d); max-width: 320px; }
figcaption span { color: var(--color-inkTertiary, #6b6b6b); }
dl { display: grid; grid-template-columns: auto 1fr; gap: 0 8px; margin: 4px 0 0; }
dt { color: var(--color-inkTertiary, #6b6b6b); }
dd { margin: 0; overflow-wrap: anywhere; }
details { margin: 0 0 10px; }
summary { cursor: pointer; color: var(--color-inkTertiary, #6b6b6b); }
pre { white-space: pre-wrap; overflow-wrap: anywhere; font: 11.5px/1.4 ui-monospace, Menlo, monospace; margin: 6px 0;
  padding: 8px; background: var(--color-well, #f5f5f5); border-radius: 6px; }
table { border-collapse: collapse; font-variant-numeric: tabular-nums; }
th, td { text-align: left; padding: 2px 16px 2px 0; border-bottom: 1px solid var(--color-line, #e8e8e8); font-weight: 400; }
th { color: var(--color-inkTertiary, #6b6b6b); }
.raster { overflow-x: auto; }
</style>
</head>
<body>
<header>
<h1>Bauteilbogen</h1>
<p>Aus dem Bau gezogen: %(app)s · Bau %(build)s · %(parts)d Bauteile · %(states)d Zustände · Bilder in %(scale)gx</p>
<nav><a href="worst.html">Echte Ansichten</a><a href="#raster">Raster</a>%(nav)s</nav>
</header>
<main>
<section id="raster"><h2>Raster</h2>
<div class="raster">%(raster)s</div>
<details><summary>Werte aus den Tokens</summary><table>%(rows)s</table></details>
</section>
%(body)s
</main>
</body>
</html>
""" % {
    "app": e(os.path.basename(app)), "build": e(manifest["build"]), "parts": len(parts), "states": states, "scale": manifest["scale"],
    "nav": "".join(nav), "raster": picture(manifest["rasterImages"], 0, "Raster").replace(' width="0"', ""), "rows": rows,
    "body": "\n".join(body),
}
open(os.path.join(out, "index.html"), "w", encoding="utf-8").write(page)
print("%s/index.html (%d Bauteile, %d Zustände)" % (out, len(parts), states))
PYTHON

python3 -I - "$OUT" <<'PYTHON'
import html
import json
import os
import sys

out = sys.argv[1]
worst = os.path.join(out, "worst")
runs = {}
for language, folder in (("de", ""), ("en", "en")):
    path = os.path.join(worst, folder, "worst.json")
    if os.path.exists(path):
        manifest = json.load(open(path, encoding="utf-8"))
        prefix = "worst/" + (folder + "/" if folder else "")
        for shot in manifest["shots"]:
            shot["images"] = {k: prefix + v for k, v in shot["images"].items()}
        runs[language] = manifest
first = runs["de"]
views = []
for shot in first["shots"]:
    key = (shot["area"], shot["view"])
    if key not in views:
        views.append(key)
data = {
    "states": first["states"], "widths": first["widths"], "languages": list(runs),
    "views": [{"area": a, "view": v} for a, v in views],
    "shots": {lang: {"|".join((s["area"], s["view"], s["state"], s["width"])): s for s in run["shots"]} for lang, run in runs.items()},
    "scrolls": {lang: run["scrolls"] for lang, run in runs.items()},
}
e = html.escape
page = """<!doctype html>
<html lang="de">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Echte Ansichten</title>
<link rel="stylesheet" href="tokens.css">
<style>
:root { color-scheme: light dark; }
* { box-sizing: border-box; }
body { margin: 0; background: var(--color-ground, #fff); color: var(--color-ink, #171717);
  font: 13px/1.45 Geist, "SF Pro Text", system-ui, sans-serif; padding-bottom: 96px; }
header, main { max-width: 1400px; margin: 0 auto; padding: 16px; }
header p { color: var(--color-inkTertiary, #6b6b6b); margin: 4px 0 12px; }
h1 { font-size: 22px; margin: 8px 0 0; font-weight: 600; }
h2 { font-size: 18px; margin: 32px 0 8px; padding-top: 12px; border-top: 1px solid var(--color-line, #e8e8e8); font-weight: 600; }
a { color: inherit; }
.switches { display: flex; flex-wrap: wrap; gap: 12px; align-items: center; }
.views { display: flex; flex-wrap: wrap; gap: 20px; align-items: flex-start; }
figure { margin: 0; max-width: 100%%; }
figure img { display: block; max-width: 100%%; height: auto; border-radius: 6px; outline: 1px solid var(--color-line, #e8e8e8); }
figcaption { margin-top: 6px; font-size: 12px; color: var(--color-inkSecondary, #4d4d4d); }
figcaption span { color: var(--color-inkTertiary, #6b6b6b); }
table { border-collapse: collapse; font-variant-numeric: tabular-nums; margin-top: 8px; }
th, td { text-align: left; padding: 2px 16px 2px 0; border-bottom: 1px solid var(--color-line, #e8e8e8); font-weight: 400; }
th { color: var(--color-inkTertiary, #6b6b6b); }
.segmented { display: inline-flex; gap: 2px; padding: 2px; border-radius: 8px; background: #e5e5e5; font: 12px/1 system-ui, sans-serif; }
.segmented button { border: 0; background: transparent; color: #333; padding: 6px 10px; border-radius: 6px; cursor: pointer; font: inherit; }
.segmented button[aria-pressed="true"] { background: #fff; color: #000; box-shadow: 0 1px 2px rgba(0, 0, 0, 0.15); }
.dock { position: fixed; left: 50%%; bottom: 16px; transform: translateX(-50%%); max-width: calc(100%% - 32px); overflow-x: auto; }
.dock .segmented { box-shadow: 0 2px 8px rgba(0, 0, 0, 0.18); }
</style>
</head>
<body>
<header>
<h1>Echte Ansichten</h1>
<p>Mail und Einstellungen, gezeichnet aus dem Bau mit Daten an derselben Grenze wie im Betrieb (Ports, SettingsState). Bau %(build)s · Bilder in %(scale)gx ·
<a href="index.html">Bauteilbogen</a></p>
<div class="switches">
<div class="segmented" id="width" aria-label="Breite"></div>
<div class="segmented" id="theme" aria-label="Erscheinung"></div>
<div class="segmented" id="language" aria-label="Sprache"></div>
</div>
</header>
<main id="main"></main>
<div class="dock"><div class="segmented" id="state" aria-label="Zustand"></div></div>
<script>
const DATA = %(data)s;
const LABELS = { schmal: "schmal", standard: "Standard", breit: "breit", light: "Hell", dark: "Dunkel", de: "Deutsch", en: "Englisch" };
const choice = { state: DATA.states[0].file, width: "standard", theme: matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light", language: "de" };
function readHash() {
  for (const part of location.hash.slice(1).split("&")) {
    const [key, value] = part.split("=").map(decodeURIComponent);
    if (key in choice && value) choice[key] = value;
  }
}
function writeHash() {
  history.replaceState(null, "", "#" + Object.entries(choice).map(([k, v]) => k + "=" + encodeURIComponent(v)).join("&"));
}
function segmented(id, options) {
  const box = document.getElementById(id);
  box.textContent = "";
  for (const [value, label] of options) {
    const button = document.createElement("button");
    button.type = "button";
    button.textContent = label;
    button.setAttribute("aria-pressed", String(choice[id] === value));
    button.onclick = () => { choice[id] = value; writeHash(); render(); };
    box.appendChild(button);
  }
}
function render() {
  segmented("state", DATA.states.map(s => [s.file, s.name]));
  segmented("width", DATA.widths.map(w => [w, LABELS[w] || w]));
  segmented("theme", [["light", LABELS.light], ["dark", LABELS.dark]]);
  segmented("language", DATA.languages.map(l => [l, LABELS[l] || l]));
  const shots = DATA.shots[choice.language] || DATA.shots.de;
  const main = document.getElementById("main");
  main.textContent = "";
  let area = null, row = null;
  for (const view of DATA.views) {
    if (view.area !== area) {
      area = view.area;
      const head = document.createElement("h2");
      head.textContent = area;
      main.appendChild(head);
      row = document.createElement("div");
      row.className = "views";
      main.appendChild(row);
    }
    const shot = shots[[view.area, view.view, choice.state, choice.width].join("|")];
    if (!shot) continue;
    const figure = document.createElement("figure");
    const image = document.createElement("img");
    image.src = shot.images[choice.theme];
    image.width = shot.points;
    image.alt = view.area + " " + view.view;
    const caption = document.createElement("figcaption");
    caption.innerHTML = "<b></b> <span></span>";
    caption.querySelector("b").textContent = view.view;
    caption.querySelector("span").textContent = shot.points + " × " + shot.height + " pt · Aufbau " + Math.round(shot.millis) + " ms";
    figure.append(image, caption);
    row.appendChild(figure);
  }
  const scrolls = (DATA.scrolls[choice.language] || []).filter(s => s.state === choice.state);
  if (scrolls.length) {
    const head = document.createElement("h2");
    head.textContent = "Scrollen (gemessen ohne Bildschirm, 1 Schritt = 1 Fensterhöhe)";
    const table = document.createElement("table");
    table.innerHTML = "<tr><th>Ansicht</th><th>Breite</th><th>Zeilen</th><th>Inhaltshöhe</th><th>Schritte</th><th>Median</th><th>langsamster</th></tr>";
    for (const s of scrolls) {
      const line = document.createElement("tr");
      for (const cell of [s.area + " · " + s.view, s.width, s.rows ?? "–", Math.round(s.content) + " pt", s.steps,
                          s.median.toFixed(2) + " ms", s.slowest.toFixed(1) + " ms"]) {
        const td = document.createElement("td");
        td.textContent = cell;
        line.appendChild(td);
      }
      table.appendChild(line);
    }
    main.append(head, table);
  }
}
readHash();
window.addEventListener("hashchange", () => { readHash(); render(); });
render();
</script>
</body>
</html>
""" % {"build": e(first["build"]), "scale": first["scale"], "data": json.dumps(data, ensure_ascii=False).replace("</", "<\\/")}
open(os.path.join(out, "worst.html"), "w", encoding="utf-8").write(page)
print("%s/worst.html (%d Ansichten, %d Zustände, Sprachen %s)" % (out, len(views), len(first["states"]), ", ".join(runs)))
PYTHON
