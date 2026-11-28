# Auswahl der Angebote mit Einzelpreisen für Möbelteile (vom Bauherrn freigegebener Filter, 2026-11).
# Aufruf: python3 -I einzelpreise.py ARBEITSORDNER
# Aus der Grundgesamtheit ohne die gezogenen Dokumente nimmt es jedes, dessen Text
#  - mindestens 3 Beträge hat, in deren Nähe (die Zeile und 3 Zeilen darüber) ein Möbelteil steht, oder
#  - mindestens 1 Betrag, in dessen Nähe Mehr-, Minder-, Aufpreis, Zulage oder Alternative und ein Möbelteil stehen.
# Positionen stehen oft mehrzeilig, der Betrag rechts unter dem Text; deshalb die Nähe statt derselben Zeile.
# Die Auswahl entscheidet nur, was gelesen wird; gelesen wird jedes Dokument ganz.
# Schreibt runde1/ziehung_ep.json im Format der Ziehungen, damit pakete.py es mit SEED ep packt.
import json, sys, os, re, glob, collections

W = sys.argv[1]
R1 = os.path.join(W, 'runde1')
pop = json.load(open(os.path.join(R1, 'grundgesamtheit.json')))
gezogen = set()
for f in glob.glob(os.path.join(R1, 'ziehung_*.json')):
    if not f.endswith('ziehung_ep.json'):
        gezogen |= {x['sha'] for x in json.load(open(f))}

# Möbelteile bis hinunter zum Schub, dazu einzeln bepreiste Möbel (Zeile, Insel, Regal) und Leistungen beim Tischler.
TEIL = re.compile(r'zeile\b|zeile\s|insel|nischenschrank|regal|aufmaß|aufmass|montage|unterschr|hochschr|oberschr|hängeschr|schubk|schublade|auszug|auszüge|\bfront|\btür|korpus|korpen|blende|wange|griff|\bled\b|apotheker|müll|sockel|fachb[oö]d|einlegeb[oö]d|legrabox|tandembox|linoleum|furnier|lack', re.I)
BETRAG = re.compile(r'\d{1,3}(?:\.\d{3})*,\d{2}')
DIFF = re.compile(r'mehrpreis|minderpreis|aufpreis|zulage|alternativ|mehrkosten|minderkosten|option', re.I)

wahl = []; stat = collections.Counter()
for x in pop:
    if x['sha'] in gezogen: continue
    tf = os.path.join(W, 'stufe1', 'texts', x['sha'][:16] + '.txt')
    if not os.path.exists(tf): continue
    zeilen = open(tf, errors='replace').read().splitlines()
    teilpreis = diff = 0
    for i, z in enumerate(zeilen):
        if not BETRAG.search(z): continue
        nah = ' '.join(zeilen[max(0, i - 3):i + 1])
        if TEIL.search(nah):
            teilpreis += 1
            if DIFF.search(nah): diff += 1
    if teilpreis >= 3 or diff >= 1:
        wahl.append({**x, 'teilpreis_zeilen': teilpreis, 'differenz_zeilen': diff})
        stat[x['jahr']] += 1
json.dump(wahl, open(os.path.join(R1, 'ziehung_ep.json'), 'w'), ensure_ascii=False, indent=1)
print('ausgewählt', len(wahl), 'von', len(pop) - len(gezogen), 'nicht gezogenen Dokumenten')
print(dict(sorted(stat.items(), key=lambda kv: (kv[0] is None, kv[0] or 0))))
print('Projekte', len({x['projekt'] for x in wahl}))
