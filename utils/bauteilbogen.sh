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
<nav><a href="#raster">Raster</a>%(nav)s</nav>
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
