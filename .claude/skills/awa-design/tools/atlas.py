# Seite „Atlas“: Werte und Namen aus mehreren Ständen nebeneinander. Runs inside bau.py after stash.py.
# Daten aus atlas_auszug.py; Pfad in ATLAS_JSON. Ohne die Datei entfällt die Seite.

ATLAS = os.environ.get("ATLAS_JSON")
if ATLAS and os.path.exists(ATLAS):
    A = json.load(open(ATLAS))
    IDS = [s["id"] for s in A["staende"]]
    KURZ = {s["id"]: s["name"] for s in A["staende"]}
    AW, AH = 1800, 1130

    def kopfzeile(titel, satz):
        return (f'<div class="atlas-kopf"><span class="atlas-titel">{titel}</span><span class="atlas-satz">{satz}</span></div>')

    def legende():
        return ('<div class="atlas-legende"><sc-for list="{{staende}}" as="s"><span><b>{{s.id}}</b> {{s.name}} · {{s.datum}} · {{s.n}} Tokens</span></sc-for></div>')

    staende_js = [{"id": s["id"], "name": s["name"], "datum": s["datum"], "n": s["zahl_tokens"]} for s in A["staende"]]

    # A1 · Werte-Wolke Farben
    farben = [{"hex": f["hex"], "n": f["n"], "wer": " ".join(f["staende"]), "gr": "w%d" % f["n"], "var": len(f["varianten"]) > 1} for f in A["farbwolke"] if f["n"] >= 2]
    selten = sum(1 for f in A["farbwolke"] if f["n"] == 1)
    einzeln = [{"hex": f["hex"], "wer": f["staende"][0]} for f in A["farbwolke"] if f["n"] == 1]
    a1 = ('<div class="atlas">' + kopfzeile("Werte-Wolke · Farben", f"Größe = Zahl der Stände, in denen eine Farbe vorkommt (ΔE &lt; 2 zusammengelegt). {len(farben)} Farben in mindestens zwei Ständen, {selten} nur in einem.")
          + legende() + '<div class="atlas-wolke"><sc-for list="{{farben}}" as="f"><span class="atlas-farbe {{f.gr}}"><i style="background: {{f.hex}}"></i><span class="hx">{{f.hex}}</span><span class="wer">{{f.wer}}</span></span></sc-for></div>'
          + '<div class="atlas-satz">Nur in einem Stand</div><div class="atlas-wolke einzeln"><sc-for list="{{einzeln}}" as="f"><span class="atlas-punkt" title="{{f.hex}} · {{f.wer}}"><i style="background: {{f.hex}}"></i><span class="wer">{{f.wer}}</span></span></sc-for></div></div>')
    etage("A1-Werte-Wolke.dc.html", "Atlas · Werte-Wolke", "atlas", band("VERGLEICH", "Token-Atlas · nur Werte und Token-Namen, kein Inhalt") + a1, AW, AH, (0, 0),
          json.dumps({"staende": staende_js, "farben": farben, "einzeln": einzeln}, ensure_ascii=False))

    # A2 · Namen-Wolke und ein Ding unter vielen Namen
    namen = [{"w": n["wort"], "gr": "w%d" % n["n"], "wer": " ".join(n["staende"])} for n in A["namenwolke"] if n["n"] >= 2][:110]
    viele = []
    for r in A["matrix"]:
        ns = {}
        for i in IDS:
            v = r["werte"].get(i)
            if v:
                ns.setdefault(v["name"], []).append(i)
        if len(ns) > 1:
            viele.append({"rolle": r["rolle"], "namen": [{"n": k, "wer": " ".join(v)} for k, v in ns.items()]})
    a2 = ('<div class="atlas">' + kopfzeile("Namen-Wolke", "Wörter aus Token-Namen, Größe = Zahl der Stände. Rechts: dieselbe Rolle unter verschiedenen Namen.")
          + legende() + '<div style="display: flex; gap: 32px; min-height: 0; flex: 1">'
          + '<div class="atlas-wolke worte" style="flex: 1"><sc-for list="{{namen}}" as="n"><span class="atlas-wort {{n.gr}}" title="{{n.wer}}">{{n.w}}</span></sc-for></div>'
          + '<div class="atlas-viele"><sc-for list="{{viele}}" as="r"><div class="zeile"><span class="rolle">{{r.rolle}}</span><span class="namen"><sc-for list="{{r.namen}}" as="x"><span class="nm"><code>{{x.n}}</code> <span class="wer">{{x.wer}}</span></span></sc-for></span></div></sc-for></div></div></div>')
    etage("A2-Namen-Wolke.dc.html", "Atlas · Namen-Wolke", "atlas", band("VERGLEICH", "Token-Atlas · Namen") + a2, AW, AH, (AW + 160, 0),
          json.dumps({"staende": staende_js, "namen": namen, "viele": viele}, ensure_ascii=False))

    # A3 · Nenner und Matrix
    zeilen = []
    for r in A["matrix"]:
        zellen = []
        for i in IDS:
            v = r["werte"].get(i)
            if not v:
                zellen.append({"leer": True})
                continue
            w = v["wert"]
            zellen.append({"leer": False, "w": w, "farbe": r["art"] == "farbe" and w.startswith("#"), "kl": "" if w == r["mehrheit"] else "ab", "ist": True})
        zeilen.append({"rolle": r["rolle"], "mehr": r["mehrheit"] or "—", "anteil": "%d von %d" % tuple(r["anteil"]), "z": zellen,
                       "code": (r["werte"].get("code") or {}).get("wert", "—"), "gleich": "ja" if (r["werte"].get("code") or {}).get("wert") == r["mehrheit"] else "nein"})
    a3 = ('<div class="atlas">' + kopfzeile("Nenner und Matrix", "Je Kernrolle: Wert der Mehrheit, Anteil, und jeder Stand. Rot umrandet: weicht von der Mehrheit ab. Leer: Stand nennt die Rolle nicht.")
          + '<div class="atlas-matrix"><div class="mz kopf"><span>Rolle</span><span>Mehrheit</span><span>Anteil</span>'
          + "".join(f'<span title="{KURZ[i]}">{i}</span>' for i in IDS) + '</div>'
          + '<sc-for list="{{zeilen}}" as="r"><div class="mz"><span class="rolle">{{r.rolle}}</span><span class="mehr">{{r.mehr}}</span><span class="ant">{{r.anteil}}</span>'
          + '<sc-for list="{{r.z}}" as="c"><span class="zelle {{c.kl}}"><sc-if value="{{c.farbe}}"><i style="background: {{c.w}}"></i></sc-if><sc-if value="{{c.ist}}">{{c.w}}</sc-if><sc-if value="{{c.leer}}">·</sc-if></span></sc-for></div></sc-for></div></div>')
    etage("A3-Nenner-Matrix.dc.html", "Atlas · Nenner und Matrix", "atlas", band("VERGLEICH", "Token-Atlas · Kernrollen, Referenz ist Code main") + a3, AW, AH, (0, AH + BAND + 160),
          json.dumps({"zeilen": zeilen}, ensure_ascii=False))

    # A4 · Querfunde
    def liste_von(key, n=10, mindest=1):
        return [{"w": x["wert"], "wer": " ".join(x["staende"])} for x in A[key] if x["n"] >= mindest][:n]
    quer = [
        {"t": "Kurven", "s": "cubic-bezier, gezählt nach Ständen", "l": liste_von("kurven", 12)},
        {"t": "Laufweiten", "s": "letter-spacing", "l": liste_von("laufweiten", 12, 2)},
        {"t": "Radien als Literal", "s": "border-radius außerhalb der Tokens", "l": liste_von("radien", 12)},
        {"t": "Schriftgrößen als Literal", "s": "font-size", "l": liste_von("schriftgroessen", 12, 2)},
        {"t": "Schriften", "s": "font-family", "l": liste_von("schriften", 8)},
        {"t": "Was auffällt", "s": "beobachtet von awa_design, keine Entscheidung", "l": [{"w": t, "wer": ""} for t in A.get("funde", [])]},
        {"t": "Glas und Schatten", "s": "Fundstellen je Stand", "l": [{"w": "%s: %d Unschärfe, %d Schatten" % (i, A["glas"][i], A["schatten"][i]), "wer": ""} for i in IDS]},
    ]
    a4 = ('<div class="atlas">' + kopfzeile("Querfunde", "Achsen, nach denen bisher nicht gesucht wurde. Werte mit den Ständen, in denen sie vorkommen.")
          + '<div class="atlas-quer"><sc-for list="{{quer}}" as="q"><div class="q"><div class="qt">{{q.t}}</div><div class="qs">{{q.s}}</div>'
          + '<sc-for list="{{q.l}}" as="x"><div class="qz"><code>{{x.w}}</code><span class="wer">{{x.wer}}</span></div></sc-for></div></sc-for></div></div>')
    etage("A4-Querfunde.dc.html", "Atlas · Querfunde", "atlas", band("VERGLEICH", "Token-Atlas · quer gelesen") + a4, AW, AH, (AW + 160, AH + BAND + 160),
          json.dumps({"quer": quer}, ensure_ascii=False))
