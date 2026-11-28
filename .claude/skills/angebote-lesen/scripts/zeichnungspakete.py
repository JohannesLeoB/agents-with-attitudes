# Zeichnungspakete: höchstens 4 Zeichnungs-PDFs je Leser, weil eine Sitzung nur begrenzt viele Bilder sieht.
# Aufruf: python3 -I zeichnungspakete.py ARBEITSORDNER SEED
# Nimmt jede Zeichnung aus runde1/pakete_<SEED>/paket_*.json, die noch keine geprüfte Datei hat:
# keine Datei, `nicht_gelesen`, keine Maße, keine Textebene (nur per Bild prüfbar) oder unter 85 % Maßzahlen in der Textebene.
# Schreibt runde1/pakete_<SEED>/zeichnungen_NN.json mit Zieldatei je Zeichnung und den Angebotsdateien des Projekts.
import json, sys, os, re, glob, hashlib, subprocess, collections, unicodedata

W, SEED = sys.argv[1], sys.argv[2]
PK = os.path.join(W, 'runde1', f'pakete_{SEED}'); AUS = os.path.join(W, 'runde1', f'ausgabe_{SEED}')
CACHE = os.path.join(W, 'zeichnung_texte'); os.makedirs(CACHE, exist_ok=True)

def textebene(pdf):
    tf = os.path.join(CACHE, hashlib.sha256(pdf.encode()).hexdigest()[:16] + '.txt')
    if not os.path.exists(tf):
        subprocess.run(['pdftotext', pdf, tf], capture_output=True, timeout=120)
    return open(tf, errors='replace').read() if os.path.exists(tf) else ''

def key(pdf):
    # Leser schreiben Umlaute teils anders zusammengesetzt als das Dateisystem; verglichen wird in NFC.
    return unicodedata.normalize('NFC', pdf or '')

vorhanden = {}
for f in glob.glob(os.path.join(AUS, '*__zeichnung_*.json')):
    try: d = json.load(open(f))
    except Exception: continue
    vorhanden[key(d.get('pdf'))] = (f, d)

def geprueft(pdf):
    if key(pdf) not in vorhanden: return False
    f, d = vorhanden[key(pdf)]
    if d.get('nicht_gelesen') or d.get('masse_unlesbar'): return False
    # Ein Zeichnungs-Leser, der jede Seite als Bild gelesen hat, bestätigt das; handschriftliche Maße fehlen der Textebene.
    if d.get('gelesen_als_bild') is True: return True
    zahlen = set(re.findall(r'(?<![\d,.])\d{2,5}(?![\d])', json.dumps(d.get('bauteile', []), ensure_ascii=False)))
    t = textebene(pdf)
    if not zahlen or len(t.strip()) < 50: return False
    return len(zahlen & set(re.findall(r'\d{2,5}', t))) / len(zahlen) >= 0.85

offen = collections.OrderedDict(); angebote = collections.defaultdict(list)
for p in sorted(glob.glob(os.path.join(PK, 'paket_*.json'))):
    P = json.load(open(p))
    for a in P['angebote']:
        angebote[a['projekt']].append(os.path.join(AUS, a['doc_id'] + '.json'))
    for z in P['zeichnungen']:
        if not geprueft(z['pdf']):
            ziel = vorhanden[key(z['pdf'])][0] if key(z['pdf']) in vorhanden else \
                os.path.join(AUS, f"{z['projekt']}__zeichnung_{hashlib.sha256(z['pdf'].encode()).hexdigest()[:8]}.json")
            offen.setdefault(z['projekt'], []).append({'pdf': z['pdf'], 'zieldatei': ziel})

for f in glob.glob(os.path.join(PK, 'zeichnungen_*.json')): os.remove(f)
n = 0
for projekt, zs in offen.items():
    for k in range(0, len(zs), 4):
        n += 1
        teil = zs[k:k + 4]
        json.dump({'ausgabe': AUS, 'projekt': projekt,
                   'angebotsdateien': [a for a in angebote[projekt] if os.path.exists(a)],
                   'abgleich_datei': os.path.join(AUS, f'abgleich_{projekt}' + (f'_{k // 4 + 1}' if len(zs) > 4 else '') + '.json'),
                   'zeichnungen': teil},
                  open(os.path.join(PK, f'zeichnungen_{n:02d}.json'), 'w'), ensure_ascii=False, indent=1)
        print(f'zeichnungen_{n:02d}: {projekt}, {len(teil)} PDFs')
print('offen', sum(len(v) for v in offen.values()), 'Zeichnungen in', n, 'Paketen')
