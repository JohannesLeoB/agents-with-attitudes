"""tokens.json -> CSS custom properties for the Bau-Canvas Schablonenkasten.

Only transfers values. Nothing estimated. Run with: python3 -I tokens2css.py <tokens.json> <commit>
"""
import json
import sys

src, commit = sys.argv[1], sys.argv[2]
t = json.load(open(src))


def name(path):
    return "--" + "-".join(path)


def color(v):
    if isinstance(v, dict) and "components" in v:
        a = v.get("alpha", 1)
        if a == 1 and v.get("hex"):
            return v["hex"]
        r, g, b = (round(c * 255) for c in v["components"])
        return f"rgba({r}, {g}, {b}, {a})"
    return None


def dim(v):
    if isinstance(v, dict) and "unit" in v:
        n = v["value"]
        n = int(n) if float(n).is_integer() else n
        return f"{n}{v['unit']}"
    return None


def ref(v):
    if isinstance(v, str) and v.startswith("{") and v.endswith("}"):
        path = v[1:-1].split(".")
        if path[0] == "color" and path[1] in ("light", "dark"):
            path = [path[0]] + path[2:]  # themed: resolved by the look block
        return f"var({name(path)})"
    return None


def shadow(layers):
    out = []
    for l in layers:
        parts = ["inset"] if l.get("inset") else []
        parts += [dim(l["offsetX"]), dim(l["offsetY"]), dim(l["blur"]), dim(l["spread"]), color(l["color"]) or ref(l["color"])]
        out.append(" ".join(parts))
    return ", ".join(out) if out else "none"


def value(node):
    v, typ = node["$value"], node.get("$type")
    if typ == "shadow":
        return shadow(v)
    for f in (ref, color, dim):
        r = f(v)
        if r:
            return r
    if typ == "cubicBezier":
        return "cubic-bezier(" + ", ".join(str(x) for x in v) + ")"
    if typ == "fontFamily":
        return ", ".join(f'"{x}"' if " " in x else x for x in v) + ", sans-serif"
    if isinstance(v, (int, float)):
        return str(v)
    return None  # composite: handled elsewhere


def walk(node, path, out):
    if isinstance(node, dict) and "$value" in node:
        out.append((path, node))
    elif isinstance(node, dict):
        for k, c in node.items():
            if not k.startswith("$"):
                walk(c, path + [k], out)


def block(pairs, prefix_drop):
    lines = []
    for path, node in pairs:
        v = value(node)
        if v is None:
            continue
        p = [x for i, x in enumerate(path) if i not in prefix_drop]
        lines.append(f"  {name(p)}: {v};")
    return "\n".join(lines)


themed = {"light": [], "dark": [], "lightGray": []}
plain = []

for top, node in t.items():
    if top in ("stack", "constants"):
        continue
    pairs = []
    walk(node, [top], pairs)
    for path, n in pairs:
        if top in ("color", "shadow") and len(path) > 1 and path[1] in ("light", "dark", "lightGrayOverrides"):
            key = {"light": "light", "dark": "dark", "lightGrayOverrides": "lightGray"}[path[1]]
            themed[key].append(([path[0]] + path[2:], n))
        elif top == "surface" and path[1] in ("light", "dark"):
            themed[path[1]].append(([path[0]] + path[2:], n))
        elif top == "color" and path[1] == "mood":
            plain.append((path + ["light"], {"$type": "color", "$value": None}))
        else:
            plain.append((path, n))

# mood colors carry {light, dark} hex strings
mood_light, mood_dark = [], []
for k, v in t["color"]["mood"].items():
    mood_light.append(f"  --color-mood-{k}: {v['$value']['light']};")
    mood_dark.append(f"  --color-mood-{k}: {v['$value']['dark']};")
plain = [p for p in plain if not (p[0][0] == "color" and p[0][1] == "mood")]

# stack depths
stack_light, stack_dark = [], []
for theme, acc in (("light", stack_light), ("dark", stack_dark)):
    for d in t["stack"][theme]:
        acc.append(f"  --stack-{d['depth']}-surface: {color(d['surface']['$value'])};")
        acc.append(f"  --stack-{d['depth']}-ink: {color(d['ink']['$value'])};")

# text styles -> classes
styles = []
for k, node in t["typography"]["textStyle"].items():
    v = node["$value"]
    decl = []
    for prop, css in (("fontFamily", "font-family"), ("fontSize", "font-size"), ("fontWeight", "font-weight"), ("lineHeight", "line-height"), ("letterSpacing", "letter-spacing")):
        if prop not in v:
            continue
        x = v[prop]
        r = ref(x) if isinstance(x, str) else None
        if r is None:
            r = dim(x) if isinstance(x, dict) else (f"{x}em" if prop == "letterSpacing" and x else str(x))
        if prop == "letterSpacing" and r.startswith("var("):
            r = f"calc({r} * 1em)"  # tracking is a fraction of the font size (Typeface.swift: tracking * size)
        decl.append(f"{css}: {r}")
    styles.append(f".alfa .t-{k} {{ {'; '.join(decl)}; }}")

print(f"""/* Schablonenkasten — Werte. Übertragen aus Resources/tokens.json, Code-Stand {commit}.
   Nicht von Hand ändern: Ein fehlender Wert ist eine neue Zeile in tokens.json. */

.alfa {{
{block(plain, set())}
{chr(10).join(mood_light)}
}}

/* Erscheinung hell */
.alfa, .alfa[data-look="light"] {{
{block(themed['light'], set())}
{chr(10).join(stack_light)}
}}

/* Erscheinung hellgrau: hell plus Überschreibungen */
.alfa[data-look="lightGray"] {{
{block(themed['lightGray'], set())}
}}

/* Erscheinung dunkel */
.alfa[data-look="dark"] {{
{block(themed['dark'], set())}
{chr(10).join(stack_dark)}
{chr(10).join(mood_dark)}
}}

{chr(10).join(styles)}
""")
