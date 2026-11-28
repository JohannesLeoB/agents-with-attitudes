# Prüft Zeichnungsdateien der Leser gegen die Textebene ihrer PDF.
# Aufruf: python3 -I zeichnungen_pruefen.py ARBEITSORDNER AUSGABEORDNER
# Je Datei: wie viele Maßzahlen aus `bauteile` auch in der Textebene der PDF stehen.
# Ohne Textebene (Scan) ist nichts prüfbar; dann muss das Bild gelesen worden sein.
# Eine niedrige Quote heißt: Bauteile prüfen oder die Zeichnung neu lesen lassen.
import json, sys, os, re, glob, hashlib, subprocess

W, AUS = sys.argv[1], sys.argv[2]
CACHE = os.path.join(W, 'zeichnung_texte'); os.makedirs(CACHE, exist_ok=True)

def textebene(pdf):
    tf = os.path.join(CACHE, hashlib.sha256(pdf.encode()).hexdigest()[:16] + '.txt')
    if not os.path.exists(tf):
        subprocess.run(['pdftotext', pdf, tf], capture_output=True, timeout=120)
    return open(tf, errors='replace').read() if os.path.exists(tf) else ''

zeilen = []
for f in sorted(glob.glob(os.path.join(AUS, '*__zeichnung_*.json'))):
    try: d = json.load(open(f))
    except Exception as e:
        zeilen.append((os.path.basename(f), 'kaputt', str(e))); continue
    pdf = d.get('pdf') or ''
    if d.get('nicht_gelesen'):
        zeilen.append((os.path.basename(f), 'nicht_gelesen', d['nicht_gelesen'][:50])); continue
    bt = json.dumps(d.get('bauteile', []), ensure_ascii=False)
    zahlen = set(re.findall(r'(?<![\d,.])\d{2,5}(?![\d])', bt))
    if not os.path.exists(pdf):
        zeilen.append((os.path.basename(f), 'pdf fehlt', pdf[-60:])); continue
    t = textebene(pdf)
    tz = set(re.findall(r'\d{2,5}', t))
    if len(t.strip()) < 50:
        zeilen.append((os.path.basename(f), 'ohne Textebene', f'{len(zahlen)} Maßzahlen, nur per Bild prüfbar')); continue
    hit = len(zahlen & tz)
    q = hit / len(zahlen) if zahlen else None
    zeilen.append((os.path.basename(f), f'{q:.0%}' if q is not None else 'keine Maße', f'{hit}/{len(zahlen)} Maßzahlen in der Textebene'))

for z in zeilen:
    print(f'{z[0][:60]:60} {z[1]:>15}  {z[2]}')
