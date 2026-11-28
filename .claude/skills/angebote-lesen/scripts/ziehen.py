# Grundgesamtheit und drei geschichtete Ziehungen.
# Aufruf: python3 -I ziehen.py ARBEITSORDNER [N=100]
# Grundgesamtheit: Pfad enthält "eingehend" und nicht "ausgehend", ohne Dubletten (gleicher sha).
# Jahr nur aus dem Pfad: Archivordner, Projektnummer 20JJ_nnn_ oder Projektkürzel XX_JJnnn_.
# Schreibt ARBEITSORDNER/runde1/grundgesamtheit.json und ziehung_<seed>.json.
import json, re, random, collections, sys, os, itertools

W = sys.argv[1]
N = int(sys.argv[2]) if len(sys.argv) > 2 else 100
JAHRE = range(2020, 2027)
SEEDS = (11, 22, 33)
os.makedirs(os.path.join(W, 'runde1'), exist_ok=True)

def jahr(p):
    m = re.match(r'_PROJEKTE_ARCHIV/(20\d\d)/', p)
    if m: return int(m.group(1)), 'Archivordner'
    m = re.match(r'(20\d\d)_\d{3}_', p)
    if m: return int(m.group(1)), 'Projektnummer'
    m = re.search(r'/(?:[A-ZÄÖÜ]{1,2}_)(\d{2})\d{3}_', p) or re.search(r'/(?:[A-ZÄÖÜ]{1,2}_)(\d{2})_', p)
    if m: return 2000 + int(m.group(1)), 'Projektkürzel'
    return None, 'unbekannt'

def projekt(p):
    parts = p.split('/')
    for i, x in enumerate(parts):
        if x.lower() in ('01 infos', '01 info', 'infos'): return parts[i - 1]
    return parts[-3] if len(parts) > 2 else parts[0]

R = [json.loads(l) for l in open(os.path.join(W, 'stufe1', 'index.jsonl'))]
seen = set(); pop = []
for r in R:
    if 'sha' not in r or r['sha'] in seen: continue
    seen.add(r['sha']); p = r['pfad']; pl = p.lower()
    if 'eingehend' not in pl or 'ausgehend' in pl: continue
    y, q = jahr(p)
    pop.append(dict(sha=r['sha'], pfad=p, jahr=y, jahr_quelle=q, projekt=projekt(p)))
print('Grundgesamtheit:', len(pop))
c = collections.Counter(x['jahr'] for x in pop)
print(sorted(c.items(), key=lambda kv: (kv[0] is None, kv[0] or 0)))
json.dump(pop, open(os.path.join(W, 'runde1', 'grundgesamtheit.json'), 'w'), ensure_ascii=False)

pro_jahr = {y: [x for x in pop if x['jahr'] == y] for y in JAHRE}
draws = {}
for seed in SEEDS:
    rnd = random.Random(seed); d = []
    base = N // len(JAHRE); rest = N - base * len(JAHRE)
    extra = set(rnd.sample(list(JAHRE), rest))
    for y in JAHRE:
        k = min(len(pro_jahr[y]), base + (1 if y in extra else 0))
        d += rnd.sample(pro_jahr[y], k)
    draws[seed] = d
    json.dump(d, open(os.path.join(W, 'runde1', f'ziehung_{seed}.json'), 'w'), ensure_ascii=False, indent=1)
for s, d in draws.items():
    print('Ziehung', s, len(d), 'Projekte', len({x['projekt'] for x in d}),
          dict(sorted(collections.Counter(x['jahr'] for x in d).items())))
for a, b in itertools.combinations(draws, 2):
    A = {x['sha'] for x in draws[a]}; B = {x['sha'] for x in draws[b]}
    gp = {x['projekt'] for x in draws[a]} & {x['projekt'] for x in draws[b]}
    print(f'Überschneidung {a}/{b}: {len(A & B)} Dokumente, {len(gp)} gemeinsame Projekte')
