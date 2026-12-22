"""Envoie des vidéos à Buffer, puis recopie dans le calendrier les publications créées. Rien n'est retapé : tout se lit dans le journal de la session.

1. Outil Buffer `upload_asset`, une fois par vidéo, avec `file` : {"name": "v74.mp4", "size": <octets de studio/out/v74-fini.mp4>}
2. python3 envoyer_buffer.py            envoie les fichiers (les adresses valent trente minutes)
3. Outil Buffer `create_post`, une fois par réseau (textes : preparer.py --buffer v74 …)
4. python3 envoyer_buffer.py --noter    écrit calendrier.json
Le journal : le plus récent de /root/.claude/projects/, ou JOURNAL=<fichier>. Les numéros des fichiers restent dans buffer_fichiers.json.
"""
import glob, json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
ICI = os.path.dirname(os.path.abspath(__file__)); OUT = ICI + "/../../studio/out"; F = ICI + "/buffer_fichiers.json"; C = ICI + "/calendrier.json"
J = os.environ.get("JOURNAL") or max(glob.glob("/root/.claude/projects/*/*.jsonl"), key=os.path.getmtime)


def resultats(outil):
    """(ce qu'on a demandé, ce que Buffer a répondu) pour chaque appel de cet outil dans la session."""
    ap = {}
    for l in open(J, encoding="utf-8"):
        if outil not in l and "tool_result" not in l: continue
        try: c = json.loads(l).get("message", {}).get("content")
        except ValueError: continue
        for b in c if isinstance(c, list) else []:
            if b.get("type") == "tool_use" and b["name"].endswith(outil): ap[b["id"]] = b["input"]
            if b.get("type") == "tool_result" and b.get("tool_use_id") in ap:
                t = b["content"] if isinstance(b["content"], str) else "".join(x.get("text", "") for x in b["content"])
                try: yield ap[b["tool_use_id"]], json.JSONDecoder().raw_decode(t[t.index("{"):])[0]
                except ValueError: pass


ids = json.load(open(F)) if os.path.exists(F) else {}
if sys.argv[1:] == ["--noter"]:
    qui = {i: v for v, i in ids.items()}; cal = {x["video"]: x for x in json.load(open(C, encoding="utf-8"))}; n = 0
    for _, d in resultats("Buffer__create_post"):
        if d.get("status") != "scheduled": continue
        v, r, q = qui[d["assets"][0]["id"]], d["channelService"], d["dueAt"][:16]; e = cal.setdefault(v, {"video": v}); n += 1
        if r == "youtube": e["youtube"] = {"quand": q, "numero": d["id"]}
        else: e["quand"], e["outil"] = q, "buffer"; e["numero"] = {**(e["numero"] if isinstance(e.get("numero"), dict) else {}), r: d["id"]}
    json.dump(sorted(cal.values(), key=lambda x: x.get("quand") or x["youtube"]["quand"]), open(C, "w", encoding="utf-8"), ensure_ascii=False, indent=1); print(n, "publications notées"); sys.exit()


def put(v, i, u):
    r = subprocess.run(["curl", "-sS", "--fail-with-body", "-m", "170", "-X", "PUT", "--data-binary", f"@{OUT}/{v}-fini.mp4", u], capture_output=True, text=True)
    if r.returncode == 0: ids[v] = i
    return v, "envoyée" if r.returncode == 0 else "RATE " + (r.stdout + r.stderr)[:160]


faire = []
for q, d in resultats("Buffer__upload_asset"):
    v = ((q.get("file") or {}).get("name") or q.get("name") or "")[:-4]
    if d.get("upload"): faire.append((v, d["id"], d["upload"]["url"]))
    elif d.get("status") == "ready": ids[v] = d["id"]
faire = [x for x in {x[0]: x for x in faire}.values() if ids.get(x[0]) != x[1]]
with ThreadPoolExecutor(5) as p:
    for x in p.map(lambda x: put(*x), faire): print(*x)
json.dump(ids, open(F, "w"), indent=1); print(len(ids), "fichiers dans Buffer")
