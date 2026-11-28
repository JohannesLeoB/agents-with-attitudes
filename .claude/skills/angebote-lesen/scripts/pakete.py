# Pakete für die Leser: etwa 10 Angebote je Paket, ein Projekt wird nicht geteilt,
# dazu die Werkszeichnungen desselben Projekts.
# Aufruf: python3 -I pakete.py PROJEKTE_ORDNER ARBEITSORDNER SEED
# Liest runde1/ziehung_<SEED>.json und inv/werkzeichnung_ordner.txt,
# schreibt runde1/pakete_<SEED>/paket_NN.json und legt runde1/ausgabe_<SEED>/ an.
import json, sys, os, collections, glob

P, W, SEED = sys.argv[1], sys.argv[2], sys.argv[3]
R1 = os.path.join(W, 'runde1')
PK = os.path.join(R1, f'pakete_{SEED}'); AUS = os.path.join(R1, f'ausgabe_{SEED}')
os.makedirs(PK, exist_ok=True); os.makedirs(AUS, exist_ok=True)
Z = json.load(open(os.path.join(R1, f'ziehung_{SEED}.json')))
zei = [l.rstrip('\n') for l in open(os.path.join(W, 'inv', 'werkzeichnung_ordner.txt')) if l.strip()]

# Was schon in einer anderen Ausgabe gelesen ist, wird nicht noch einmal gelesen.
gelesen = {os.path.basename(f)[:-5] for f in glob.glob(os.path.join(R1, 'ausgabe_*', '*.json'))
           if not f.startswith(AUS + os.sep)}
# Ebenso, was schon im Paket eines anderen Seeds steht.
for f in glob.glob(os.path.join(R1, 'pakete_*', 'paket_*.json')):
    if not f.startswith(PK + os.sep):
        gelesen |= {a['doc_id'] for a in json.load(open(f))['angebote']}
byp = collections.OrderedDict()
for d in Z:
    if d['sha'][:16] in gelesen: continue
    byp.setdefault(d['projekt'], []).append(d)

pak = []; cur = []; n = 0
for p, ds in byp.items():
    if n >= 10:
        pak.append(cur); cur = []; n = 0
    cur.append((p, ds)); n += len(ds)
if cur: pak.append(cur)

for i, pk in enumerate(pak, 1):
    ang = []; zz = []
    for p, ds in pk:
        for d in ds:
            t = os.path.join(W, 'stufe1', 'texts', d['sha'][:16] + '.txt')
            ang.append({'doc_id': d['sha'][:16], 'projekt': p, 'pdf': os.path.join(P, d['pfad']),
                        'text': t if os.path.exists(t) else None})
        zz += [{'projekt': p, 'pdf': z} for z in zei if f'/{p}/' in z]
    json.dump({'ausgabe': AUS, 'angebote': ang, 'zeichnungen': zz},
              open(os.path.join(PK, f'paket_{i:02d}.json'), 'w'), ensure_ascii=False, indent=1)
    leer = sum(1 for a in ang if not a['text'] or os.path.getsize(a['text']) < 200)
    print(f'paket {i:02d}: {len(ang)} Angebote, {len(zz)} Zeichnungen, {leer} ohne lesbaren Text, {len(pk)} Projekte')
