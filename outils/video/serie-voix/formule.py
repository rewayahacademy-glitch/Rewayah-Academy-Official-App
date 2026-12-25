"""« Paix et salut sur lui », dit par la voix : est-ce bien prononcé ?

Le directeur, 25/12/2026 : « Oui une voix de synthèse peut le dire tant que c'est bien prononcé. »

    python formule.py v15 v26 …                     les répliques en service ; sans nom : toutes les vidéos où la voix le dit
    python formule.py --prises <répliques> v15:l3   chaque prise de cette réplique, pour choisir la bonne

Trois contrôles sur chaque passage : un trou au milieu (« paix… et salut sur lui » : plus de 0,3 s, à refaire), un vrai « t » entre « paix » et « et »,
des sons perdus ou changés. Une petite coupure entre « paix » et « et » est normale : une machine la prend parfois pour un « t ». Un vrai « t » souffle
des aigus avant que la voix reprenne (26 ms au milieu de nos vrais « t »), une coupure de gorge non (0 à 8 ms dans nos 27 répliques).
Avec /opt/outils-video/.venv, comme `prononciation.py`.
"""
import glob, json, os, re, sys
import numpy as np, soundfile as sf
import prononciation as p

T, SON = p.S + "src/pubs/serie2/textes/", p.S + "public/audio/"
FAUX = {"« pè salut »": ("paix et salut", "paix salut"), "« salute »": ("salut sur", "salute sur"), "« su lui »": ("sur lui", "su lui"), "« sou lui »": ("sur lui", "sou lui")}


def repliques(v):
    for l in json.load(open(f"{T}{v}.json", encoding="utf-8"))["lignes"]:
        if l.get("muet"): continue
        dit = (l.get("dit") or l["texte"]).replace("ﷺ", "paix et salut sur lui")
        if re.search("paix et salut sur lui", dit, re.I): yield l["id"], dit


def forces(x, sr):
    n, h = int(sr * .008), max(1, int(sr * .001)); F = np.fft.rfftfreq(1024, 1 / sr)
    S = np.abs(np.fft.rfft(np.stack([x[i:i + n] * np.hanning(n) for i in range(0, len(x) - n, h)]), 1024, axis=1)) ** 2
    return [10 * np.log10(S[:, (F >= a) & (F < b)].sum(1) + 1e-10) for a, b in ((100, 1000), (3000, 8000))]


def juger(f, dit):
    bon, *faux = p.attendus([dit] + [dit.replace(a, b) for a, b in FAUX.values()]); mots = bon.split(" "); s, q = [], []
    for i, m in enumerate(mots): u = p.ids(m); s += u; q += [i] * len(u)
    j = next(i for i, m in enumerate(mots[:-4]) if m.startswith("pɛ") and mots[i + 2].startswith("sal"))
    lp, lp2 = p.ecouter(f), p.ecouter(f, True); w = np.array(p.caler(lp, s))
    quand = lambda k: float(np.where(w == 2 * k + 1)[0].mean()) * .02 + .0125
    rang = lambda i: [k for k in range(len(s)) if q[k] == i]
    y, sr = sf.read(f, dtype="float32"); y = y if y.ndim == 1 else y.mean(1); a, b = quand(rang(j)[0]), quand(rang(j + 4)[-1])
    # le plus long silence à l'intérieur
    n = int(sr * .01); e = 20 * np.log10(np.sqrt((y[:len(y) // n * n].reshape(-1, n) ** 2).mean(1)) + 1e-6); bas = e < np.percentile(e, 90) - 28
    trou = long = 0
    for t in range(int(a * 100), int(b * 100)): long = long + 1 if bas[t] else 0; trou = max(trou, long)
    # entre « paix » et « et » : des aigus pendant que la voix est encore coupée ?
    c, d = quand(rang(j)[-1]), quand(rang(j + 1)[0]); g, h = forces(y[int(c * sr):int((d + .03) * sr)], sr); voix = max(g[:10].max(), g[-20:].max())
    i = int(g.argmin()); r = np.where(g[i:] > voix - 10)[0]; r = i + (int(r[0]) if len(r) else len(g) - i); souffle = int((h[i:r] > max(h[:8].mean(), h[-20:].mean()) - 8).sum())
    m1, m2 = p.cout(lp, p.ids(bon)), p.cout(lp2, p.ids2(bon), p.BL2)
    mal = [nom for nom, z in zip(FAUX, faux) if p.cout(lp, p.ids(z)) < m1 and p.cout(lp2, p.ids2(z), p.BL2) < m2]   # une faute seulement si les deux l'entendent
    if trou > 30: mal.insert(0, "un trou au milieu")
    if souffle > 12: mal.insert(0, "un « t » de trop")
    return f"{b - a:.2f} s, plus long silence {trou * 10} ms, souffle {souffle} ms : " + ("À REFAIRE, " + ", ".join(mal) if mal else "bien prononcé")


if __name__ == "__main__":
    A = sys.argv[1:]; prises = None
    if A[:1] == ["--prises"]: prises, A = A[1], A[2:]
    V = A or [v for v in sorted(os.path.basename(f)[:-5] for f in glob.glob(T + "*.json")) if any(True for _ in repliques(v))]
    p.charger()
    for v in V:
        v, _, seule = v.partition(":")
        for l, dit in repliques(v):
            if seule and l != seule: continue
            for f in sorted(glob.glob(f"{prises}/{v}/{l}.p*.wav")) if prises else [f"{SON}{v}/{l}.wav"]:
                print(f"{v} {l}{' ' + os.path.basename(f)[len(l) + 1:-4] if prises else ''} : {juger(f, dit) if os.path.exists(f) else 'voix absente'}", flush=True)
