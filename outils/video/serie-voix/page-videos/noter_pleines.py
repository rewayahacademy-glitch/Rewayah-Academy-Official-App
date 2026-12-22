"""Note dans <sortie>/pleines.json le numéro des vidéos envoyées en pleine définition pendant cette session (lu dans le journal, jamais retapé).
Usage : python noter_pleines.py <dossier de la page>      puis : usine.sh page <dossier>
"""
import glob, json, os, re, subprocess, sys
J = os.environ.get("JOURNAL") or max(glob.glob("/root/.claude/projects/*/*.jsonl"), key=os.path.getmtime)
vus = {}
for l in open(J, encoding="utf-8"):
    if "Assets uploaded" not in l or "_blob" not in l: continue
    try: c = json.loads(l).get("message", {}).get("content")
    except ValueError: continue
    for b in c if isinstance(c, list) else []:
        if b.get("type") != "tool_result": continue
        t = b["content"] if isinstance(b["content"], str) else "".join(x.get("text", "") for x in b["content"])
        for v, i in re.findall(r'"(?:[^"]*/)?(v\d+\w?)-fini\.mp4"[^\n]*?\(id ([0-9a-f]{32})\)', t): vus[v] = i     # le dernier envoi compte
print(subprocess.run([sys.executable, os.path.dirname(os.path.abspath(__file__)) + "/faire.py", sys.argv[1], "--pleines", *(f"{v}={i}" for v, i in vus.items())], capture_output=True, text=True).stdout.strip(), "·", len(vus), "lues")
