# Herleitung: Gesamtpreise zerlegen mit Einzelpreisen aus anderen Angeboten.
# Aufruf: python3 -I herleiten.py ARBEITSORDNER AUSGABEORDNER [AUSGABEORDNER ...]
# Schreibt ARBEITSORDNER/herleitung/{vergleichspreise,zerlegung,teile}.json und druckt eine Übersicht.
#
# Die Belege der Leser bleiben unverändert. Alles hier ist hergeleitet und trägt Rechenweg und Quellen:
# 1. Typ je Preisatom aus seinem Wortlaut (Regeln in TYPEN, erste passende gewinnt).
# 2. Vergleichspreis je Typ: Median der Einzelpreise, die Angebote für diesen Typ selbst nennen.
#    Leistungen (Montage, Lieferung, Aufmaß, Planung, Reise) als Anteil am Netto ihres Angebots.
# 3. Zerlegung je Gesamtpreis: zuerst die Leistungen mit ihrem Anteil, den Rest auf die Teile
#    im Verhältnis Anzahl x Vergleichspreis. Teile ohne Vergleichspreis bleiben ohne Wert und werden gezählt.
import json, sys, os, re, glob, statistics, collections

W = sys.argv[1]; AUS = sys.argv[2:]
OUT = os.path.join(W, 'herleitung'); os.makedirs(OUT, exist_ok=True)

TYPEN = [
    ('ausschluss',        r'bauseit|nicht enthalten|nicht im angebot|kein bestandteil'),
    ('waschtisch',        r'waschtisch'),
    ('armatur',           r'armatur|mischer|quooker'),
    ('muellauszug',       r'müll|abfall|peka|oeko|separato|wertstoff'),
    ('apothekerauszug',   r'apotheker|cargo|pleno|hochschrankauszug'),
    ('geraeteschrank',    r'(korpus|schrank|nische|umbau)[^,;]{0,40}(kühl|gefrier|backofen|dampfgar|geschirrsp|spülmasch|mikrowelle|kaffee|weinklima)|(kühl|gefrier|backofen|geschirrsp|spülmasch)[^,;]{0,25}(korpus|schrank|nische|umbau)'),
    ('hochschrank',       r'hochschrank|hochkorpus|vorratsschrank|hochschrankzeile'),
    ('oberschrank',       r'oberschrank|hängeschrank|wandschrank|oberkorpus'),
    ('spuelenschrank',    r'spül(en)?(unter)?(schrank|korpus)|spülenkorpus|becken(unter)?schrank'),
    ('sonderschrank',     r'eckschrank|schuhschrank|garderobe|kleiderschrank|verkleidung|sideboard|anlage'),
    ('unterschrank',      r'unterschrank|unterkorpus|\bkorpus\b'),
    ('innenschub',        r'innen ?(schub|lade|auszug)|innenliegende? schub'),
    ('schubkasten',       r'schubk[aä]st|schublade|\bladen?\b|legrabox|tandembox|merivobox|antaro|schübe|\bschub\b'),
    ('klappe',            r'\bklappe|aventos|lift'),
    ('blech',             r'blech'),
    ('tuer',              r'\btür|drehtür|schiebetür|falttür'),
    ('front',             r'\bfront|blende|wange|passleiste|deckseite|seitenblende'),
    ('sockel',            r'sockel'),
    ('boden',             r'fachb[oö]d|einlegeb[oö]d|regalb[oö]d|\bboden\b|böden'),
    ('regal',             r'\bregal'),
    ('griffmulde',        r'griffmulde|grifffräs|griffleiste|griffausschnitt|griffprofil|griffkante'),
    ('griff',             r'\bgriff|knopf|knöpfe|armac|buster|bügelgriff|muschelgriff'),
    ('fraesung',          r'fräs|v-cut|nut\b|kannelur|riffel'),
    ('licht',             r'\bled|licht|leuchte|spot|loox|trafo|netzteil'),
    ('ausschnitt',        r'ausschnitt'),
    ('bohrung',           r'bohrung'),
    ('arbeitsplatte',     r'arbeitsplatte|küchenarbeitsplatt|platte .*(stein|quarz|dekton|keramik|granit|marmor|edelstahl)|unmaßplatte'),
    ('rueckwand',         r'rückwand|spritzschutz|nischenverkleidung'),
    ('becken',            r'becken|spüle\b|spülbecken'),
    ('montage',           r'montage|einbau|aufbau|verlegen|vertragen und auflegen'),
    ('lieferung',         r'lieferung|transport|fracht|logistik|anlieferung|verpackung'),
    ('aufmass',           r'aufmaß|aufmass|ausmessen|naturmaß|servicepauschale'),
    ('planung',           r'planung|konstruktion|werkplan|werkliste|zeichnung'),
    ('reise',             r'übernachtung|hotel|fahrtkosten|anfahrt|reise|spesen'),
    ('zulage',            r'zulage|aufpreis|mehrpreis|mehrkosten|zuschlag'),
]
LEISTUNG = {'montage', 'lieferung', 'aufmass', 'planung', 'reise', 'stunden'}
NICHT_TEIL = {'ausschluss', 'zulage', 'merkmal'}
KORPUS = {'hochschrank', 'oberschrank', 'unterschrank', 'spuelenschrank', 'geraeteschrank', 'sonderschrank', 'regal'}
VORSPANN = re.compile(r'^\s*((bau|herstellung|fertigung|lieferung|montage|und|liefern|montieren|,|\s)+)(eine[rsn]?\s+)?')
MERKMAL = re.compile(r'^(alle|sämtliche)\b|material|oberfläche|beschicht|furnier|lackier|linoleum|valchromat|massivholz|geölt|umleimer|kante\b|schubkästen|fronten|türen|blenden|auszüge|beschläge')

def typ(a):
    # Typ aus dem Gegenstand: der Begriff, der zuerst im Text steht, gewinnt.
    t = (a.get('gegenstand') or a.get('wortlaut') or '').lower()
    if (a.get('einheit') or '').lower()[:3] in ('std', 'h', 'stu'): return 'stunden'
    t = VORSPANN.sub('', t) or t
    best = None
    for i, (name, rx) in enumerate(TYPEN):
        m = re.search(rx, t)
        if m and (best is None or (m.start(), i) < best[0]): best = ((m.start(), i), name)
    return best[1] if best else 'sonst'

def ist_merkmal(a, t):
    # Ein Teil ohne Anzahl, das nur Material oder Ausführung beschreibt, ist ein Merkmal des Gesamtpreises.
    g = (a.get('gegenstand') or '').lower()
    ohne_zahl = not zahl(a.get('menge')) and not re.match(r'\s*\d', g)
    return ohne_zahl and t not in LEISTUNG | KORPUS and bool(MERKMAL.search(g))

def zahl(s):
    if s is None: return None
    if isinstance(s, (int, float)): return float(s)
    s = str(s).replace('€', '').replace('EUR', '').strip()
    m = re.search(r'-?\d[\d\.\s]*,\d+|-?\d[\d\.]*', s)
    if not m: return None
    x = m.group(0).replace(' ', '')
    if ',' in x: x = x.replace('.', '').replace(',', '.')
    elif re.fullmatch(r'-?\d{1,3}(\.\d{3})+', x): x = x.replace('.', '')
    try: return float(x)
    except ValueError: return None

def anzahl(a):
    m = zahl(a.get('menge'))
    if m and m > 0 and (a.get('einheit') or '').lower()[:2] in ('', 'st', 'sc', 'nr', 'ps', 'pa'):
        return m
    g = (a.get('gegenstand') or '').lower()
    m = re.match(r'\s*(\d{1,2})\s*(x\s|stk|stck|stück|st\.|\s)', g) or \
        re.search(r'(\d{1,2})\s*(korpen|korpusse|schränke|hochschränke|unterschränke|stück|stk)\b', g)
    return float(m.group(1)) if m else 1.0

MASS = re.compile(r'(\d{3,4})\s*[x×]\s*(\d{3,4})(?:\s*[x×]\s*(\d{2,4}))?')
def frontflaeche(a):
    # Fläche aus den ersten beiden Maßen b x h (Reihenfolge wie im Dokument, die Tiefe steht zuletzt), in m².
    m = MASS.search((a.get('gegenstand') or '') + ' ' + (a.get('masse_wortlaut') or ''))
    return int(m.group(1)) * int(m.group(2)) / 1e6 if m else None

def preis(a):
    g = zahl(a.get('gesamtpreis')); e = zahl(a.get('einzelpreis'))
    return g if g is not None else e

def norm(p):
    return re.sub(r'^0+(?=\d)', '', str(p or '').strip().lower().replace('pos.', '').replace('position', '').strip())

jahr = {}
gg = os.path.join(W, 'runde1', 'grundgesamtheit.json')
if os.path.exists(gg):
    for x in json.load(open(gg)): jahr[x['sha'][:16]] = x['jahr']

docs = []
for a in AUS:
    for f in sorted(glob.glob(os.path.join(a, '*.json'))):
        b = os.path.basename(f)
        if '__' in b or b.startswith('abgleich_'): continue
        try: d = json.load(open(f))
        except Exception: continue
        if 'kein_angebot' in d: continue
        docs.append(d)

# Art des Angebots: Möbel (enthält Korpen), Platte (Arbeitsplatte ohne Korpen) oder sonst.
# Leistungsanteile gelten nur innerhalb derselben Art: Montage beim Steinmetz ist nicht Montage beim Tischler.
def art_von(atome):
    ts = {typ(a) for a in atome}
    return 'moebel' if ts & KORPUS else 'platte' if 'arbeitsplatte' in ts else 'sonst'
for d in docs: d['_art'] = art_von(d.get('preisatome', []))

# 2. Vergleichspreise
direkt = collections.defaultdict(list)
for d in docs:
    did = d.get('doc_id', ''); an = (d.get('anbieter') or {}).get('name', '')
    netto = zahl((d.get('summen') or {}).get('netto'))
    # Ein Preis, zu dem Korpen als Bündelteile gehören, ist ein Gesamtpreis mehrerer Möbel und kein Teilpreis.
    # Ein Korpus mit eigenen Front- oder Schubteilen bleibt ein Stückpreis.
    buendel = {norm(a.get('im_buendel_von')) for a in d.get('preisatome', []) if a.get('im_buendel_von') and typ(a) in KORPUS}
    for a in d.get('preisatome', []):
        p = preis(a); art = (a.get('preisart') or 'fest').lower()
        if p is None or p <= 0 or not art.startswith('fest'): continue
        if a.get('im_buendel_von') or (norm(a.get('pos_nr')) and norm(a.get('pos_nr')) in buendel): continue
        t = typ(a)
        if t in NICHT_TEIL or t == 'sonst': continue
        n = anzahl(a)
        q = {'doc_id': did, 'anbieter': an, 'jahr': jahr.get(did), 'wortlaut': (a.get('gegenstand') or '')[:120]}
        ganz = re.search(r'küchenzeile|kochinsel|einbauküche|kücheninsel|\bküche\b|gesamt|^alle |^sämtliche ', q['wortlaut'].lower())
        if t in LEISTUNG:
            if ganz: continue
            if netto and netto > p: direkt[(d['_art'], t)].append({**q, 'anteil': p / netto, 'betrag': p})
        else:
            # Ein Einzelpreis, der selbst ein ganzes Möbel ist (z. B. "Küchenzeile ... Pos. 1"), ist kein Teilpreis.
            if re.search(r'küchenzeile|kochinsel|einbauküche|kücheninsel|\bküche\b|gesamt|^alle |^sämtliche ', q['wortlaut'].lower()): continue
            direkt[t].append({**q, 'stueckpreis': p / n, 'anzahl': n})

def med(xs):
    xs = sorted(xs)
    if not xs: return None
    q = lambda f: xs[min(len(xs) - 1, int(f * (len(xs) - 1) + 0.5))]
    return {'median': statistics.median(xs), 'p25': q(.25), 'p75': q(.75), 'min': xs[0], 'max': xs[-1], 'n': len(xs),
            'anbieter': None}

vergleich = {}
for t, obs in direkt.items():
    if isinstance(t, tuple): t = t[1] + '@' + t[0]
    key = 'anteil' if '@' in t else 'stueckpreis'
    s = med([o[key] for o in obs]); s['einheit'] = 'Anteil am Netto' if '@' in t else '€ je Stück'
    s['anbieter'] = len({o['anbieter'] for o in obs}); s['belege'] = obs
    vergleich[t] = s

# Übliche Frontfläche je Korpus-Typ: Median aller Maße, die Atome dieses Typs nennen.
fl = collections.defaultdict(list)
for d in docs:
    for a in d.get('preisatome', []):
        t = typ(a); f = frontflaeche(a)
        if t in KORPUS and f: fl[t].append(f)
ueblich = {t: statistics.median(v) for t, v in fl.items()}

# 3. Zerlegung der Gesamtpreise
zerlegung = []; teile = collections.defaultdict(list)
for d in docs:
    did = d.get('doc_id', ''); an = (d.get('anbieter') or {}).get('name', '')
    gruppen = collections.defaultdict(list)
    for a in d.get('preisatome', []):
        if a.get('im_buendel_von') and preis(a) is None:
            gruppen[norm(a['im_buendel_von'])].append(a)
    for key, parts in gruppen.items():
        P = None; quelle = None
        for a in d.get('preisatome', []) + d.get('positionen', []):
            if preis(a) is None: continue
            if norm(a.get('pos_nr')) == key or (key and norm(a.get('gegenstand') or a.get('titel_oder_gruppe'))[:len(key)] == key):
                P = preis(a); quelle = a.get('gegenstand') or a.get('titel_oder_gruppe') or a.get('pos_nr'); break
        if not P or P <= 0: continue
        rest = P; z = []; leistungen = []; art = art_von(parts)
        for a in parts:
            t = typ(a)
            if ist_merkmal(a, t): t = 'merkmal'
            z.append({'gegenstand': a.get('gegenstand'), 'typ': t, 'anzahl': anzahl(a)})
        # Nennt der Gesamtpreis selbst Lieferung oder Montage, ohne sie als Teil aufzuführen, wird sie wie ein Teil abgezogen.
        for lt in ('montage', 'lieferung'):
            if re.search(lt, str(quelle).lower()) and not any(x['typ'] == lt for x in z):
                z.append({'gegenstand': f'{lt} (im Gesamtpreis genannt)', 'typ': lt, 'anzahl': 1.0})
        for x in z:
            k = x['typ'] + '@' + art
            if x['typ'] in LEISTUNG and k in vergleich and x['typ'] not in leistungen:
                x['wert'] = round(vergleich[k]['median'] * P, 2); rest -= x['wert']; leistungen.append(x['typ'])
                x['rechenweg'] = f"{vergleich[k]['median']:.1%} von {P:.0f} € (Anteil {k}, n={vergleich[k]['n']})"
        for x, a in zip(z, parts):
            x['flaeche_m2'] = frontflaeche(a) if x['typ'] in KORPUS else None
        mit = [x for x in z if 'wert' not in x and x['typ'] not in LEISTUNG | NICHT_TEIL | {'sonst'} and x['typ'] in vergleich]
        ohne = [x for x in z if 'wert' not in x and x['typ'] not in LEISTUNG | NICHT_TEIL | {'sonst'} and x['typ'] not in vergleich]
        # Korpen mit Maßen wiegen nach ihrer Frontfläche, gemessen an der üblichen Fläche ihres Typs.
        def gewicht(x):
            g = x['anzahl'] * vergleich[x['typ']]['median']
            f = x.get('flaeche_m2'); u = ueblich.get(x['typ'])
            return g * f / u if f and u else g
        summe = sum(gewicht(x) for x in mit)
        for x in mit:
            g = gewicht(x)
            x['wert'] = round(rest * g / summe, 2) if summe else None
            x['rechenweg'] = f"Rest {rest:.0f} € × Gewicht {g:.0f} / {summe:.0f}" + (f" (Front {x['flaeche_m2']:.2f} m² zu üblich {ueblich[x['typ']]:.2f} m²)" if x.get('flaeche_m2') and ueblich.get(x['typ']) else '')
            if x['wert']:
                teile[x['typ']].append({'stueckpreis': x['wert'] / x['anzahl'], 'je_m2_front': x['wert'] / x['anzahl'] / x['flaeche_m2'] if x.get('flaeche_m2') else None, 'doc_id': did, 'anbieter': an,
                                        'jahr': jahr.get(did), 'wortlaut': (x['gegenstand'] or '')[:120]})
        zerlegung.append({'doc_id': did, 'anbieter': an, 'jahr': jahr.get(did), 'gesamtpreis': P, 'quelle': quelle,
                          'teile_mit_vergleich': len(mit), 'teile_ohne_vergleich': [x['typ'] + ': ' + (x['gegenstand'] or '')[:60] for x in ohne],
                          'teile': z})

hergeleitet = {t: {**med([o['stueckpreis'] for o in obs]), 'je_m2_front': med([o['je_m2_front'] for o in obs if o.get('je_m2_front')]), 'anbieter': len({o['anbieter'] for o in obs}), 'belege': obs}
               for t, obs in teile.items()}
json.dump(vergleich, open(os.path.join(OUT, 'vergleichspreise.json'), 'w'), ensure_ascii=False, indent=1)
json.dump(zerlegung, open(os.path.join(OUT, 'zerlegung.json'), 'w'), ensure_ascii=False, indent=1)
json.dump(hergeleitet, open(os.path.join(OUT, 'teile.json'), 'w'), ensure_ascii=False, indent=1)

print(f'Angebote {len(docs)}, Gesamtpreise zerlegt {len(zerlegung)}')
print(f"{'Typ':18} {'belegt: Median':>14} {'Spanne':>17} {'n':>3} {'Anb':>3} | {'hergeleitet: Median':>19} {'Spanne':>17} {'n':>3}")
for t in sorted(set(vergleich) | set(hergeleitet)):
    v = vergleich.get(t); h = hergeleitet.get(t); L = '@' in t
    fv = (f"{v['median']:.1%}" if L else f"{v['median']:.0f} €") if v else ''
    sv = ((f"{v['p25']:.1%}–{v['p75']:.1%}" if L else f"{v['p25']:.0f}–{v['p75']:.0f}") if v else '')
    print(f"{t:18} {fv:>14} {sv:>17} {v['n'] if v else '':>3} {v['anbieter'] if v else '':>3} | "
          f"{(str(round(h['median'])) + ' €') if h else '':>19} {(str(round(h['p25'])) + '–' + str(round(h['p75']))) if h else '':>17} {h['n'] if h else '':>3}"
          + (f" | {h['je_m2_front']['median']:.0f} €/m² Front ({h['je_m2_front']['p25']:.0f}–{h['je_m2_front']['p75']:.0f}, n={h['je_m2_front']['n']})" if h and h.get('je_m2_front') else ''))
