"""Le calage est-il juste ? Quatre contrôles qui ne se connaissent pas. Rien n'est corrigé ici : on montre où regarder.
Usage : python voix/coran/controler.py <dossier>          (coupes.json, texte.json, cale.json, em/ et les lectures)
1. les enfants répètent aussi longtemps que le cheikh ;  2. la hauteur des voix place les tours au même endroit ;
3. aucune voix entendue entre deux passages ne reste sans explication ;  4. les repères de versets publiés par mp3quran.net pour cette lecture."""
import json, os, sys, time, urllib.request
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")); import caler_coran as C
D = sys.argv[1]; lis = lambda f: json.load(open(f"{D}/{f}", encoding="utf-8")); R, T, H, F = lis("cale.json"), lis("texte.json"), lis("coupes.json"), C.F; milieu = lambda L: sorted(L)[len(L) // 2]
rapports, tours, oublis, reperes, loin = [], [], [], [], []
for s in sorted(R, key=int):
    V = sorted(R[s]["v"].items(), key=lambda x: int(x[0])); J = C.niveau(f"{D}/menshawi_{int(s):03d}.mp3", len(np.load(f"{D}/em/{int(s):03d}.npy", mmap_mode="r"))); B = []
    for v, P in [("0", R[s]["avant"])] + V:
        fin = 0
        for p in P:
            if v != "0": assert p["i"] <= fin, f"{s}:{v} un mot manque"; fin = p["i"] + len(p["m"])
            k = (p["e"][1] - p["e"][0]) / (p["m"][-1][1] - p["m"][0][0]); rapports.append((k, f"{s}:{v}"))
            if p.get("j"): q = R[s]["v"][str(int(v) + 1)][0]; B += [(v, p["m"][0][0], q["m"][-1][1]), (v, p["e"][0], q["e"][1])]
            elif "z" not in p: B += [(v, p["m"][0][0], p["m"][-1][1]), (v, *p["e"])]
        if v != "0": assert fin == len(T[s]["v"][int(v) - 1].split()), f"{s}:{v} incomplet"
        h = H[s]["versets"][int(v) - 1] if v != "0" else []
        if h and P: tours.append((abs(P[0]["m"][0][0] - h[0][1]), f"{s}:{v}"))
    for (v, _, z), (_, a, _) in zip(B, B[1:]):  # une voix qui commence et finit entre deux passages
        g = (J[int(z / F):int(a / F) - 5] > -16).astype(int); o = np.flatnonzero(np.diff(np.concatenate([[1], g, [0]])))
        oublis += [f"{s}:{v} vers {z + o[c] * F:.1f} s" for c in range(1 if len(o) % 2 else 0, len(o) - 1, 2) if o[c + 1] - o[c] >= 9]
    f = f"{D}/reperes/{int(s):03d}.json"; os.makedirs(f"{D}/reperes", exist_ok=True)
    try:
        if not os.path.exists(f): open(f, "wb").write(urllib.request.urlopen(urllib.request.Request(f"https://www.mp3quran.net/api/v3/ayat_timing?surah={int(s)}&read=114", headers={"User-Agent": "Mozilla/5.0"}), timeout=30).read()); time.sleep(.4)
        E = {x["ayah"]: x["start_time"] / 1000 for x in json.load(open(f))}; L = [(P[0]["m"][0][0] - E[int(v)], v) for v, P in V if int(v) in E and "z" not in P[0]]; m = milieu([d for d, _ in L]); reperes += [abs(d - m) for d, _ in L]; loin += [f"{s}:{v} ({d - m:+.1f} s)" for d, v in L if abs(d - m) > .5]
    except Exception as e: print("repères absents pour la sourate", s, ":", e)
q = lambda L, k: round(sorted(L)[min(len(L) - 1, int(k * len(L)))], 2); r = [k for k, _ in rapports]
print(f"{len(R)} sourates, {len(rapports)} phrases, tous les mots y sont.")
print(f"1. enfants / cheikh : milieu {q(r, .5)}, 95 % entre {q(r, .025)} et {q(r, .975)} ; à écouter : {[n for k, n in rapports if not .7 < k < 1.6]}")
print(f"2. hauteur des voix : milieu {q([x for x, _ in tours], .5)} s, 95 % sous {q([x for x, _ in tours], .95)} s ; à écouter : {[n for x, n in tours if x > 1.1]}")
print(f"3. voix sans explication : {oublis}")
if reperes: print(f"4. repères publiés : milieu {q(reperes, .5)} s, 95 % sous {q(reperes, .95)} s ; à écouter : {loin}")
