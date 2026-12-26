"""Combien de temps dure chaque verset, dans la même lecture découpée verset par verset (EveryAyah) : un contrôle, jamais un son repris.
python durees.py <sortie.json> [sourates]"""
import json,sys,subprocess
from concurrent.futures import ThreadPoolExecutor
N={1:7,78:40,79:46,80:42,81:29,82:19,83:36,84:25,85:22,86:17,87:19,88:26,89:30,90:20,91:15,92:21,93:11,94:8,95:8,96:19,97:5,98:8,99:8,100:11,101:11,102:8,103:3,104:9,105:5,106:4,107:7,108:3,109:6,110:3,111:5,112:4,113:5,114:6}
def d(k):
    s,v=k; u=f"https://everyayah.com/data/Minshawy_Teacher_128kbps/{s:03d}{v:03d}.mp3"
    for _ in range(3):
        t=subprocess.run(["curl","-sI","-m","20",u],capture_output=True,text=True).stdout.lower()
        n=[l for l in t.split("\n") if l.startswith("content-length")]
        if " 200" in t and n: return k,round(int(n[0].split(":")[1])*8/128000,3)
    return k,None
N={s:n for s,n in N.items() if not sys.argv[2:] or str(s) in sys.argv[2:]}; K=[(s,v) for s in N for v in range(1,N[s]+1)]
with ThreadPoolExecutor(8) as p: R=dict(p.map(d,K))
json.dump({str(s):[R[(s,v)] for v in range(1,N[s]+1)] for s in N},open(sys.argv[1],"w")); print(len(K),"versets,",sum(1 for x in R.values() if x is None),"sans durée")
