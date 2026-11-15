# Token-Atlas: liest Werte und Token-Namen aus mehreren Ständen und legt sie nebeneinander.
# Aufruf: python3 -I atlas_auszug.py <staende.json> <atlas.json>
# staende.json: {"staende": [{"id": "code", "name": "Code", "datum": "", "dateien": ["/pfad/tokens.json", ...]}, ...], "funde": ["Satz", ...]}
# Gelesen werden nur Werte und Token-Namen, nie Fließtext.
import json, math, re, sys
from collections import defaultdict

ROLLEN = [
    ("Grund", "farbe", ["color.light.ground", "--color-ground", "--c-ground", "--color-background-window", "--ground", "js.ground"]),
    ("Bahn", "farbe", ["color.light.lane", "--color-lane", "--c-lane", "--color-background-container", "--panel", "js.lane"]),
    ("Mulde", "farbe", ["color.light.well", "--color-well", "--c-well", "--color-background-control", "--well"]),
    ("Tinte", "farbe", ["color.light.ink", "--color-ink", "--c-ink", "--color-text-primary", "--ink", "js.ink"]),
    ("Tinte 2", "farbe", ["color.light.inkSecondary", "--color-inkSecondary", "--c-ink-2", "--color-text-secondary", "--ink-2"]),
    ("Tinte 3", "farbe", ["color.light.inkTertiary", "--color-inkTertiary", "--c-ink-3", "--color-text-tertiary", "--ink-3", "js.ink3"]),
    ("Linie", "farbe", ["color.light.line", "--color-line", "--c-line", "--color-line-separator", "--line", "js.line"]),
    ("Auswahl", "farbe", ["color.light.inverse", "--color-inverse", "--c-inv", "--color-background-inverted", "--inverted", "js.inv"]),
    ("Signal", "farbe", ["color.light.signal", "--color-signal", "--c-signal", "--color-status-destructive", "--destructive"]),
    ("Radius Bahn", "mass", ["radius.lane", "--radius-lane", "--component-lane-radius"]),
    ("Radius Karte", "mass", ["radius.card", "--radius-card", "--radius-cardContent"]),
    ("Radius Zeile", "mass", ["radius.row", "--radius-row"]),
    ("Kopfhöhe", "mass", ["size.headerHeight", "--size-headerHeight", "--component-lane-header-height", "--lane-header"]),
    ("Zeilenhöhe", "mass", ["size.rowHeight", "--size-rowHeight", "--component-row-height"]),
    ("Fensterrand", "mass", ["size.edge", "--size-edge", "--layout-window-margin", "--window-margin"]),
    ("Fuge", "mass", ["size.gutter", "--size-gutter", "--component-lane-handle-width", "--handle-width"]),
    ("Blob-Höhe", "mass", ["size.blobHeight", "--size-blobHeight", "--component-blob-height", "--blob-height"]),
    ("Schrift", "text", ["typography.family.text", "--typography-family-text", "--font", "--font-sans"]),
    ("Grundgröße", "mass", ["typography.size.body", "--typography-size-body"]),
    ("Kurve", "text", ["motion.easing.standard", "--motion-easing-standard", "--motion-curve-standard", "--curve-standard"]),
]

STOP = {"c", "m", "sh", "px", "color", "light", "dark", "value", "type", "the", "of", "on", "a", "s", "l", "xl", "xs", "xx", "xxl", "md", "lg", "sm"}


def hex6(h):
    h = h.lower().lstrip("#")
    if len(h) == 3:
        h = "".join(c * 2 for c in h)
    return "#" + h[:6] if len(h) >= 6 else None


def oklch_hex(L, C, H):
    a, b = C * math.cos(math.radians(H)), C * math.sin(math.radians(H))
    l_, m_, s_ = L + 0.3963377774 * a + 0.2158037573 * b, L - 0.1055613458 * a - 0.0638541728 * b, L - 0.0894841775 * a - 1.2914855480 * b
    l, m, s = l_ ** 3, m_ ** 3, s_ ** 3
    rgb = [4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s, -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s, -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s]
    enc = lambda x: 12.92 * x if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055
    return "#" + "".join("%02x" % round(max(0, min(1, enc(max(0, c)))) * 255) for c in rgb)


def lab(hx):
    r, g, b = (int(hx[i:i + 2], 16) / 255 for i in (1, 3, 5))
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = lin(r), lin(g), lin(b)
    x, y, z = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047, 0.2126 * r + 0.7152 * g + 0.0722 * b, (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
    f = lambda t: t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    return 116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z))


def de(a, b):
    return math.dist(lab(a), lab(b))


def farben_in(txt):
    out = []
    for m in re.finditer(r"#[0-9a-fA-F]{6}\b|#[0-9a-fA-F]{3}\b", txt):
        h = hex6(m.group(0))
        if h:
            out.append(h)
    for m in re.finditer(r"rgba?\(\s*(\d+)[ ,]+(\d+)[ ,]+(\d+)\s*(?:[,/]\s*([\d.]+))?\s*\)", txt):
        a = float(m.group(4)) if m.group(4) else 1
        if a >= 0.999:
            out.append("#%02x%02x%02x" % tuple(int(m.group(i)) for i in (1, 2, 3)))
    for m in re.finditer(r"oklch\(\s*([\d.]+)\s+([\d.]+)\s+([\d.]+)", txt):
        out.append(oklch_hex(float(m.group(1)), float(m.group(2)), float(m.group(3))))
    return out


def woerter(name):
    name = re.sub(r"^(--|json:|js\.)", "", name)
    parts = re.split(r"[-._]", name)
    w = []
    for p in parts:
        w += re.findall(r"[A-Z]?[a-z]+|[A-Z]+(?![a-z])", p)
    return [x.lower() for x in w if x.lower() not in STOP and len(x) > 1]


def lies_json(obj, pfad, vars_, dunkel):
    if isinstance(obj, dict):
        if "$value" in obj:
            v = obj["$value"]
            name = ".".join(pfad)
            if isinstance(v, dict) and "hex" in v:
                val = v["hex"].lower() if (v.get("alpha", 1) >= 0.999) else "rgba"
            elif isinstance(v, dict) and "components" in v:
                c = v["components"]
                val = "#%02x%02x%02x" % tuple(round(x * 255) for x in c[:3]) if v.get("alpha", 1) >= 0.999 else "rgba"
            elif isinstance(v, dict) and "value" in v:
                val = "%g%s" % (v["value"], v.get("unit", ""))
            elif isinstance(v, dict) and "light" in v:
                val = str(v["light"]).lower()
            elif isinstance(v, list) and v and all(isinstance(x, (int, float)) for x in v):
                val = "cubic-bezier(%s)" % ", ".join("%g" % x for x in v)
            elif isinstance(v, (str, int, float)):
                val = str(v)
            else:
                val = json.dumps(v)[:80]
            (dunkel if ".dark." in "." + name + "." else vars_)[name] = val
            return
        for k, x in obj.items():
            if not k.startswith("$"):
                lies_json(x, pfad + [k], vars_, dunkel)


def lies_css(txt, vars_, dunkel):
    for blk in re.finditer(r"([^{}]*)\{([^{}]*)\}", txt):
        sel = blk.group(1)
        ziel = dunkel if "dark" in sel and "light" not in sel else vars_
        for m in re.finditer(r"(--[A-Za-z0-9_-]+)\s*:\s*([^;}]+)", blk.group(2)):
            ziel.setdefault(m.group(1), m.group(2).strip())


def aufloesen(v, vars_, tiefe=0):
    m = re.fullmatch(r"var\((--[A-Za-z0-9_-]+)(?:,[^)]*)?\)", v.strip())
    if m and tiefe < 6 and m.group(1) in vars_:
        return aufloesen(vars_[m.group(1)], vars_, tiefe + 1)
    return v.strip()


def normal(v, art):
    if art == "farbe":
        f = farben_in(v)
        return f[0] if f else v
    if art == "mass":
        m = re.match(r"([\d.]+)\s*px", v)
        return "%gpx" % float(m.group(1)) if m else v
    return re.sub(r"\s+", " ", re.sub(r"[\[\]\"']", "", v)).strip()


def main():
    cfg = json.load(open(sys.argv[1]))
    staende = []
    for st in cfg["staende"]:
        vars_, dunkel, js = {}, {}, {}
        lit = defaultdict(list)
        for p in st["dateien"]:
            txt = open(p, encoding="utf-8", errors="ignore").read()
            if p.endswith(".json"):
                try:
                    lies_json(json.loads(txt), [], vars_, dunkel)
                except ValueError:
                    pass
                continue
            if p.endswith(".js") or p.endswith(".css"):
                styles = txt
            else:
                styles = "\n".join(re.findall(r"<style[^>]*>(.*?)</style>", txt, re.S)) + "\n" + "\n".join(re.findall(r'style="([^"]*)"', txt))
                # Farbobjekte im Skript (hell, dunkel, Druck): das hellste Grund mit dunkelster Auswahl gilt als hell.
                best = None
                for blk in re.findall(r"\{([^{}]*\bground\s*:\s*'#[0-9a-fA-F]{3,6}'[^{}]*)\}", txt):
                    d = {k: hex6(v) for k, v in re.findall(r"(\w+)\s*:\s*'(#[0-9a-fA-F]{3,6})'", blk)}
                    sc = lab(d["ground"])[0] - (lab(d["inv"])[0] if d.get("inv") else 50)
                    if best is None or sc > best[0]:
                        best = (sc, d)
                if best:
                    for k, v in best[1].items():
                        js.setdefault("js." + k, v)
            lies_css(styles if p.endswith(".css") else styles + "\n" + "\n".join(re.findall(r"<style[^>]*>(.*?)</style>", txt, re.S)), vars_, dunkel)
            quelle = txt if not p.endswith(".json") else ""
            lit["farbe"] += farben_in(quelle)
            for prop, key in (("border-radius", "radius"), ("font-size", "schriftgroesse"), ("height", "hoehe"), ("letter-spacing", "laufweite")):
                for m in re.finditer(r"(?<![\w-])" + prop + r"\s*:\s*(-?[\d.]+)(px|em)", quelle):
                    lit[key].append("%g%s" % (float(m.group(1)), m.group(2)))
            lit["dauer"] += ["%sms" % m.group(1) for m in re.finditer(r"(?<![\w.])(\d{2,5})ms\b", quelle)]
            lit["kurve"] += ["cubic-bezier(%s)" % ", ".join("%g" % float(x) for x in m.groups()) for m in re.finditer(r"cubic-bezier\(\s*([-\d.]+)\s*,\s*([-\d.]+)\s*,\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\)", quelle)]
            lit["schrift"] += [re.sub(r"\s+", " ", m.group(1).replace('"', "").replace("'", "")).strip() for m in re.finditer(r"font-family\s*:\s*([^;\"}]+)", quelle)]
            lit["glas"] += [m.group(0) for m in re.finditer(r"backdrop-filter|blur\(", quelle)]
            lit["schatten"] += [re.sub(r"\s+", " ", m.group(1)).strip() for m in re.finditer(r"box-shadow\s*:\s*([^;\"}]+)", quelle)]
        for v in vars_.values():
            m = re.fullmatch(r"cubic-bezier\(\s*([-\d.]+)\s*,\s*([-\d.]+)\s*,\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\)", v.strip())
            if m:
                lit["kurve"].append("cubic-bezier(%s)" % ", ".join("%g" % float(x) for x in m.groups()))
        alle = dict(vars_)
        alle.update(js)
        rollen = {}
        for rolle, art, kand in ROLLEN:
            for k in kand:
                if k in alle:
                    rollen[rolle] = {"wert": normal(aufloesen(alle[k], alle), art), "name": k}
                    break
        namen = defaultdict(int)
        for n in list(vars_) + list(dunkel):
            for w in set(woerter(n)):
                namen[w] += 1
        staende.append({"id": st["id"], "name": st["name"], "datum": st.get("datum", ""), "rollen": rollen,
                        "zahl_tokens": len(vars_), "zahl_dunkel": len(dunkel), "namen": dict(namen),
                        "literale": {k: sorted(set(v)) for k, v in lit.items()},
                        "literal_haeufig": {k: sorted(((v.count(x), x) for x in set(v)), reverse=True)[:12] for k, v in lit.items()},
                        "farben_tokens": sorted({normal(aufloesen(v, alle), "farbe") for v in vars_.values() if farben_in(aufloesen(v, alle))})})
    ids = [s["id"] for s in staende]

    # Werte-Wolke Farben: Literale und Tokens zusammen, Gruppen nach ΔE < 2, gezählt nach Ständen.
    gruppen = []
    for s in staende:
        for h in set(s["literale"].get("farbe", [])) | set(s["farben_tokens"]):
            if not re.fullmatch(r"#[0-9a-f]{6}", h):
                continue
            for g in gruppen:
                if de(g["hex"], h) < 2:
                    g["staende"].add(s["id"])
                    g["varianten"].add(h)
                    break
            else:
                gruppen.append({"hex": h, "staende": {s["id"]}, "varianten": {h}})
    farbwolke = sorted(({"hex": g["hex"], "n": len(g["staende"]), "staende": sorted(g["staende"], key=ids.index), "varianten": sorted(g["varianten"])} for g in gruppen), key=lambda g: (-g["n"], lab(g["hex"])[0]))

    def wolke(key):
        z = defaultdict(set)
        for s in staende:
            for v in s["literale"].get(key, []):
                z[v].add(s["id"])
        return sorted(({"wert": k, "n": len(v), "staende": sorted(v, key=ids.index)} for k, v in z.items()), key=lambda x: (-x["n"], x["wert"]))

    nw = defaultdict(set)
    for s in staende:
        for w in s["namen"]:
            nw[w].add(s["id"])
    namenwolke = sorted(({"wort": k, "n": len(v), "staende": sorted(v, key=ids.index)} for k, v in nw.items()), key=lambda x: (-x["n"], x["wort"]))

    matrix = []
    for rolle, art, _ in ROLLEN:
        werte = {s["id"]: s["rollen"].get(rolle) for s in staende}
        zaehl = defaultdict(int)
        for v in werte.values():
            if v:
                zaehl[v["wert"]] += 1
        mehrheit = max(zaehl.items(), key=lambda x: x[1])[0] if zaehl else None
        matrix.append({"rolle": rolle, "art": art, "mehrheit": mehrheit, "anteil": (zaehl.get(mehrheit, 0), sum(1 for v in werte.values() if v)), "werte": werte})

    json.dump({"staende": [{k: s[k] for k in ("id", "name", "datum", "zahl_tokens", "zahl_dunkel", "literal_haeufig")} for s in staende],
               "matrix": matrix, "farbwolke": farbwolke, "namenwolke": namenwolke[:120],
               "radien": wolke("radius"), "hoehen": wolke("hoehe"), "schriftgroessen": wolke("schriftgroesse"),
               "laufweiten": wolke("laufweite"), "dauern": wolke("dauer"), "kurven": wolke("kurve"), "schriften": wolke("schrift"),
               "funde": cfg.get("funde", []),
               "glas": {s["id"]: len(s["literale"].get("glas", [])) for s in staende},
               "schatten": {s["id"]: len(s["literale"].get("schatten", [])) for s in staende}},
              open(sys.argv[2], "w"), ensure_ascii=False, indent=1)
    print("Stände", len(staende), "· Farbgruppen", len(farbwolke), "· Namen", len(namenwolke))


main()
