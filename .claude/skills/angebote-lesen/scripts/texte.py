# Text jeder PDF aus dem Inventar per pdftotext -layout.
# Aufruf: python3 -I texte.py PROJEKTE_ORDNER ARBEITSORDNER
# Liest ARBEITSORDNER/inv/angebot_paths.txt, schreibt ARBEITSORDNER/stufe1/texts/<sha16>.txt
# und ARBEITSORDNER/stufe1/index.jsonl (sha, pfad relativ zu PROJEKTE, bytes, zeichen).
# Hier wird nichts klassifiziert: ob ein Dokument ein Angebot ist, entscheidet der Leser.
import os, sys, json, hashlib, subprocess, concurrent.futures as cf

P, W = sys.argv[1], sys.argv[2]
OUT = os.path.join(W, 'stufe1')
os.makedirs(os.path.join(OUT, 'texts'), exist_ok=True)
L = [l.strip() for l in open(os.path.join(W, 'inv', 'angebot_paths.txt')) if l.strip().lower().endswith('.pdf')]

def one(p):
    try:
        b = open(p, 'rb').read()
    except Exception as e:
        return {'pfad': os.path.relpath(p, P), 'fehler': str(e)}
    h = hashlib.sha256(b).hexdigest()
    tf = os.path.join(OUT, 'texts', h[:16] + '.txt')
    if not os.path.exists(tf):
        subprocess.run(['pdftotext', '-layout', p, tf], capture_output=True, timeout=120)
    t = open(tf, errors='replace').read() if os.path.exists(tf) else ''
    return {'sha': h, 'pfad': os.path.relpath(p, P), 'bytes': len(b), 'zeichen': len(t)}

res = []
with cf.ThreadPoolExecutor(6) as ex:
    for i, r in enumerate(ex.map(one, L)):
        res.append(r)
        if i % 200 == 0:
            print(i, flush=True)
with open(os.path.join(OUT, 'index.jsonl'), 'w') as f:
    for r in res:
        f.write(json.dumps(r, ensure_ascii=False) + '\n')
print('fertig', len(res))
