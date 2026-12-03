#!/usr/bin/env python3
"""Erzeugt aus blob.tokens.json die Plattform-Dateien des Blob-Vertrags.

    python3 utils/blob_tokens.py Resources/blob

Schreibt neben die Quelle:
  blob.tokens.css    CSS-Variablen, hell als Grund, dunkel per prefers-color-scheme und [data-theme]
  blob.tokens.js     ein flaches Objekt BLOB_TOKENS (Web, Artifacts, Prototypen)
  BlobTokens.swift   enum BlobTokens für SwiftUI/AppKit (Werte, Kurven, Federn)

Die JSON-Datei ist die einzige Quelle. Erzeugtes nie von Hand ändern.
"""
import json, os, re, sys


def flat(node, path=()):
    """Alle Tokens als (pfad, token) – Gruppen ohne $type werden durchlaufen."""
    if isinstance(node, dict) and "$type" in node:
        yield path, node
        return
    if isinstance(node, dict):
        for k, v in node.items():
            if not k.startswith("$"):
                yield from flat(v, path + (k,))


def kebab(path):
    return "-".join(re.sub(r"([a-z0-9])([A-Z])", r"\1-\2", p).lower() for p in path)


def camel(path):
    s = "".join(p[:1].upper() + p[1:] for p in path)
    return s[:1].lower() + s[1:]


def css_value(tok):
    t, v = tok["$type"], tok["$value"]
    if t == "color":
        r, g, b = (round(c * 255) for c in v["components"])
        return f"rgba({r}, {g}, {b}, {v['alpha']})"
    if t in ("dimension", "duration"):
        return f"{v['value']}{v['unit']}"
    if t == "cubicBezier":
        return "cubic-bezier(" + ", ".join(str(x) for x in v) + ")"
    if t == "number":
        return str(v)
    if t == "shadow":
        parts = []
        for s in v:
            c = s["color"]; r, g, b = (round(x * 255) for x in c["components"])
            parts.append(f"{s['offsetX']['value']}px {s['offsetY']['value']}px {s['blur']['value']}px {s['spread']['value']}px rgba({r}, {g}, {b}, {c['alpha']})")
        return ", ".join(parts)
    if t == "spring":
        return f"{v['response']['value']}ms {v['dampingFraction']}"
    if t == "transition":
        def ref(x):
            return "var(--" + kebab(tuple(x.strip("{}").split("."))) + ")" if isinstance(x, str) else f"{x['value']}{x['unit']}"
        return f"{ref(v['duration'])} {ref(v['timingFunction'])} {ref(v['delay'])}"
    if t in ("blobEyeCurve", "blobLook"):
        return " ".join(str(x) for x in v)
    raise ValueError(t)


def js_value(tok):
    t, v = tok["$type"], tok["$value"]
    if t == "color":
        return css_value(tok)
    if t in ("dimension", "duration"):
        return v["value"]
    if t == "spring":
        d = tok["$extensions"]["app.alfa.blob"]["derived"]
        return {"response": v["response"]["value"], "dampingFraction": v["dampingFraction"], "stiffness": d["stiffness"], "damping": d["damping"], "mass": 1}
    if t == "transition":
        return {"duration": v["duration"], "easing": v["timingFunction"], "delay": v["delay"]["value"]}
    if t == "shadow":
        return css_value(tok)
    return v


def swift_value(tok):
    t, v = tok["$type"], tok["$value"]
    if t == "color":
        c = v["components"]
        return f"BlobColor(r: {c[0]}, g: {c[1]}, b: {c[2]}, a: {v['alpha']})"
    if t == "dimension":
        return f"{float(v['value'])}"
    if t == "duration":
        return f"{v['value'] / 1000}"  # Sekunden
    if t == "number":
        return f"{float(v)}"
    if t == "cubicBezier":
        return "BlobCurve(" + ", ".join(f"{float(x)}" for x in v) + ")"
    if t == "spring":
        return f"BlobSpring(response: {v['response']['value'] / 1000}, dampingFraction: {float(v['dampingFraction'])})"
    if t in ("blobEyeCurve", "blobLook"):
        return "[" + ", ".join(f"{float(x)}" for x in v) + "]"
    return None


def main(folder):
    src = os.path.join(folder, "blob.tokens.json")
    data = json.load(open(src, encoding="utf-8"))["blob"]
    items = list(flat(data))

    # CSS
    light, dark, rest = [], [], []
    for path, tok in items:
        if tok["$type"] == "transition":
            continue
        name = "--blob-" + kebab(path)
        if path[:2] == ("color", "dark") or path[:2] == ("shadow", "dark"):
            dark.append(f"  --blob-{kebab((path[0],) + path[2:])}: {css_value(tok)};")
        elif path[:2] == ("color", "light") or path[:2] == ("shadow", "light"):
            light.append(f"  --blob-{kebab((path[0],) + path[2:])}: {css_value(tok)};")
        else:
            rest.append(f"  {name}: {css_value(tok)};")
    trans = [f"  --blob-{kebab(p)}: {css_value(t)};" for p, t in items if t["$type"] == "transition"]
    css = ["/* Erzeugt aus blob.tokens.json mit utils/blob_tokens.py. Nicht von Hand ändern. */",
           ":root {", *light, *rest, *trans, "}",
           "@media (prefers-color-scheme: dark) {", "  :root:not([data-theme=\"light\"]) {", *["  " + l for l in dark], "  }", "}",
           ":root[data-theme=\"dark\"] {", *dark, "}", ""]
    open(os.path.join(folder, "blob.tokens.css"), "w", encoding="utf-8").write("\n".join(css))

    # JS
    obj = {}
    for path, tok in items:
        cur = obj
        for p in path[:-1]:
            cur = cur.setdefault(p, {})
        cur[path[-1]] = js_value(tok)
    js = "// Erzeugt aus blob.tokens.json mit utils/blob_tokens.py. Nicht von Hand ändern.\n" \
         "// Längen in px, Zeiten in ms, Federn als response (ms) + dampingFraction und umgerechnet in stiffness/damping/mass.\n" \
         "const BLOB_TOKENS = " + json.dumps(obj, ensure_ascii=False, indent=1) + ";\n" \
         "if (typeof module !== \"undefined\") module.exports = BLOB_TOKENS;\n"
    open(os.path.join(folder, "blob.tokens.js"), "w", encoding="utf-8").write(js)

    # Swift
    groups = {}
    for path, tok in items:
        val = swift_value(tok)
        if val is None:
            continue
        groups.setdefault(path[0], []).append((camel(path[1:]), val, tok.get("$description", "")))
    sw = ["// Erzeugt aus blob.tokens.json mit utils/blob_tokens.py. Nicht von Hand ändern.",
          "// Längen in pt, Zeiten in Sekunden.",
          "", "public struct BlobColor: Sendable, Equatable { public let r, g, b, a: Double }",
          "public struct BlobCurve: Sendable, Equatable { public let x1, y1, x2, y2: Double; public init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) { self.x1 = x1; self.y1 = y1; self.x2 = x2; self.y2 = y2 } }",
          "public struct BlobSpring: Sendable, Equatable { public let response, dampingFraction: Double }",
          "", "public enum BlobTokens {"]
    for g, rows in groups.items():
        name = {"color": "Palette"}.get(g, g[:1].upper() + g[1:])  # nicht SwiftUI.Color verdecken
        sw.append(f"    public enum {name} {{")
        for n, v, d in rows:
            if d:
                sw.append(f"        /// {d}")
            sw.append(f"        public static let {n} = {v}")
        sw.append("    }")
    sw.append("}")
    sw.append("")
    open(os.path.join(folder, "BlobTokens.swift"), "w", encoding="utf-8").write("\n".join(sw))
    print(f"{len(items)} Tokens → blob.tokens.css, blob.tokens.js, BlobTokens.swift")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "Resources/blob")
