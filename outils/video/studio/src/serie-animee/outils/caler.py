"""Mini-série animée : cale les voix d'un épisode sur ses mots et sur la bouche des personnages.
Usage : python caler.py <fiche.json> <dossier des voix brutes> <dossier des voix coupées> <mesures.json>      (avec /opt/outils-video/.venv)
Lit   : la fiche que lisent aussi l'image et le mélange du son ; une voix par réplique, `<id>.wav`.
Écrit : `<id>.wav` coupée au plus juste, et les mesures (des nombres seulement) : durée, instant de chaque mot, forme des lèvres et force, image par image.
Les règles des lèvres sont celles de `serie-voix/caler2.py`, copiées telles quelles. Une réplique `muet` (un rire, un souffle) suit seulement sa force."""
import json, os, re, sys, unicodedata
import numpy as np, soundfile as sf, torch, torchaudio as ta

IPS = 30
torch.set_num_threads(int(os.environ.get("FILS", "2")))
DIRE = (("ﷺ", "paix et salut sur lui"),)


def sans_accent(s):
    s = s.replace("œ", "oe").replace("æ", "ae").replace("’", "'")
    return "".join(c for c in unicodedata.normalize("NFD", s.lower()) if unicodedata.category(c) != "Mn")


def lettres(m):
    return re.sub(r"[^a-z]", "", sans_accent(m))


def jetons(t):
    """Les mots tels qu'ils s'affichent : la ponctuation double reste collée au mot (espace insécable), comme dans le moteur."""
    t = re.sub(r" ([?!:;»…])", "\u00a0\\1", t).replace("« ", "«\u00a0")
    return t.split(" ")


# ---------- La forme des lèvres, lettre par lettre (français) ----------
VOY = "aeiouy"


def levres_du_mot(m):
    """Une forme par lettre de `lettres(m)`."""
    b = lettres(m)
    brut = [c for c in unicodedata.normalize("NFC", m.lower().replace("œ", "oe").replace("’", "'")) if sans_accent(c).isalpha()]
    acc = [c for c in brut for _ in lettres(c)]
    f, i, n = [None] * len(b), 0, len(b)
    pose = lambda k, l, v: f.__setitem__(slice(k, k + l), [v] * l)
    while i < n:
        r, suiv = b[i:], b[i + 1] if i + 1 < n else ""
        apres = lambda l: b[i + l] if i + l < n else ""
        e_acc = i < len(acc) and acc[i] in "éèêë"
        if r.startswith("eau"): pose(i, 3, "O"); i += 3
        elif r.startswith("oeu"): pose(i, 3, "O"); i += 3
        elif r[:2] == "au": pose(i, 2, "O"); i += 2
        elif r[:2] == "ou": pose(i, 2, "U"); i += 2
        elif r[:2] == "oi": f[i], f[i + 1] = "U", "A"; i += 2
        elif r[:2] in ("on", "om") and apres(2) not in tuple(VOY) + ("n", "m") or (r[:2] in ("on", "om") and n == i + 2): pose(i, 2, "O"); i += 2
        elif r[:2] in ("an", "am", "en", "em") and not e_acc and (n == i + 2 or apres(2) not in tuple(VOY) + ("n", "m")): pose(i, 2, "A"); i += 2
        elif r[:3] in ("ain", "ein") and apres(3) not in tuple(VOY): pose(i, 3, "E"); i += 3
        elif r[:2] in ("in", "im", "un", "yn") and (n == i + 2 or apres(2) not in tuple(VOY) + ("n", "m")): pose(i, 2, "E"); i += 2
        elif r[:2] == "eu": pose(i, 2, "O"); i += 2
        elif r[:2] in ("ai", "ei"): pose(i, 2, "E"); i += 2
        elif r[:2] == "ch": pose(i, 2, "U"); i += 2
        elif r[:2] == "ph": pose(i, 2, "F"); i += 2
        elif r[:2] == "qu": pose(i, 2, "E"); i += 2
        elif r[:2] == "gn": pose(i, 2, "I"); i += 2
        elif r[0] == "a": f[i] = "A"; i += 1
        elif r[0] == "e":
            muet = not e_acc and n > 2 and (i == n - 1 or (i == n - 2 and b[-1] in "s"))
            f[i] = "s" if muet else "E"; i += 1
        elif r[0] in "iy": f[i] = "I"; i += 1
        elif r[0] == "o": f[i] = "O"; i += 1
        elif r[0] == "u": f[i] = "U"; i += 1
        elif r[0] in "mbp": f[i] = "M" if not (r[0] == "p" and i == n - 1) else "s"; i += 1
        elif r[0] in "fv": f[i] = "F"; i += 1
        elif r[0] == "j" or (r[0] == "g" and suiv in ("e", "i", "y")): f[i] = "U"; i += 1
        elif r[0] == "w": f[i] = "U"; i += 1
        elif i == n - 1 and n > 1 and r[0] in "stdxz": f[i] = "s"; i += 1
        elif r[0] in "rkqgch": f[i] = "E"; i += 1
        else: f[i] = "S"; i += 1
    return b, f


def main(fiche, brut, coupe, sortie):
    F = json.load(open(fiche, encoding="utf-8")); os.makedirs(coupe, exist_ok=True); mesures = json.load(open(sortie, encoding="utf-8")) if os.path.exists(sortie) else {}
    paquet = ta.pipelines.MMS_FA; modele, dico = paquet.get_model(with_star=False).eval(), paquet.get_dict(star=None)
    for l in F["lignes"]:
        src = f"{brut}/{l['id']}.wav"
        if not os.path.exists(src): print(l["id"], "ABSENT"); continue
        x, sr = sf.read(src, always_2d=True); mono = x.mean(1); pas = sr // 100
        e = np.array([np.sqrt(np.mean(mono[i:i + pas] ** 2) + 1e-12) for i in range(0, len(mono) - pas, pas)]); on = np.where(e > max(0.005, e.max() * 0.04))[0]
        a, b = max(0, on[0] * pas - int(0.05 * sr)), min(len(mono), (on[-1] + 1) * pas + int(0.13 * sr)); y = mono[a:b].copy(); n1, n2 = int(0.012 * sr), int(0.05 * sr)
        y[:n1] *= np.linspace(0, 1, n1); y[-n2:] *= np.linspace(1, 0, n2)
        niveau = lambda t0, t1: 20 * np.log10(np.sqrt(np.mean(y[int(t0 * sr):max(int(t0 * sr) + 1, int(t1 * sr))] ** 2) + 1e-12))
        t_mots, piste, note = [], None, 1.0
        if not l.get("muet"):
            dit = l.get("dit") or l["texte"]
            for u, v in DIRE: dit = dit.replace(u, v)
            mots = [m for m in jetons(dit) if lettres(m)]; suite, formes, bornes = [], [], []
            for m in mots: p, q = levres_du_mot(m); bornes.append((len(suite), len(suite) + len(p))); suite += list(p); formes += q
            with torch.inference_mode(): em, _ = modele(ta.functional.resample(torch.tensor(y, dtype=torch.float32)[None], sr, 16000))
            ali, sc = ta.functional.forced_align(em, torch.tensor([[dico[c] for c in suite]], dtype=torch.int32), blank=0); spans = ta.functional.merge_tokens(ali[0], sc[0].exp())
            r = len(y) / sr / em.shape[1]; deb, fin = [s.start * r for s in spans], [s.end * r for s in spans]; note = float(np.mean([s.score for s in spans]))
            # Un souffle ajouté après le dernier mot se coupe au premier vrai silence.
            c, voix = fin[-1] + 0.02, niveau(deb[0], fin[-1])
            while c + 0.05 < len(y) / sr and niveau(c, c + 0.05) > voix - 24 and c < fin[-1] + 0.6: c += 0.02
            if len(y) / sr - c > 0.2: y = y[: int((c + 0.1) * sr)]; y[-n2:] *= np.linspace(1, 0, n2)
        duree = len(y) / sr; N = int(np.ceil(duree * IPS)) + 1
        db = np.array([20 * np.log10(np.sqrt(np.mean(y[int(i * sr / IPS):int((i + 1) * sr / IPS)] ** 2) + 1e-12)) if int(i * sr / IPS) < len(y) - 1 else -99 for i in range(N)]); haut = np.percentile(db[db > -90], 92)
        force = np.clip((db - haut + 24) / 24, 0, 1)
        if l.get("muet"): piste = ["A" if v > 0.62 else "E" if v > 0.3 else "X" for v in force]
        else:
            for k, (i0, i1) in enumerate(bornes): s1 = deb[bornes[k + 1][0]] if k + 1 < len(bornes) else duree - 0.1; f0 = fin[i1 - 1]; t_mots.append([deb[i0], s1 if s1 - f0 < 0.16 else min(s1, f0 + 0.12)])
            piste = ["X"] * N
            for k in range(len(suite)):
                g = deb[k] if k == 0 or deb[k] - fin[k - 1] > 0.28 else (fin[k - 1] + deb[k]) / 2; d = fin[k] + 0.09 if k + 1 == len(suite) or deb[k + 1] - fin[k] > 0.28 else (fin[k] + deb[k + 1]) / 2; f = formes[k]
                if f == "s": f = formes[k - 1] if k and formes[k - 1] not in ("M", "F", "s") else "S"
                i0 = max(0, int(round((g - 0.033) * IPS)))
                for i in range(i0, min(N, max(i0 + 1, int(round((d - 0.033) * IPS))))): piste[i] = f
                if f in "MF":
                    for i in (int(round(((deb[k] + fin[k]) / 2 - 0.033) * IPS)) - 1, int(round(((deb[k] + fin[k]) / 2 - 0.033) * IPS))):
                        if 0 <= i < N: piste[i] = f
            ecrits = jetons(l["texte"])
            if len(ecrits) != len(t_mots):
                pl = [max(1, len(lettres(m))) for m in ecrits]; q = np.cumsum([0] + pl) / sum(pl); t0, t1 = t_mots[0][0], t_mots[-1][1]; t_mots = [[t0 + (t1 - t0) * q[i], t0 + (t1 - t0) * q[i + 1]] for i in range(len(ecrits))]
        sf.write(f"{coupe}/{l['id']}.wav", y, sr, subtype="PCM_16")
        mesures[l["id"]] = {"duree": round(duree, 3), "mots": [[round(p, 3), round(q, 3)] for p, q in t_mots], "levres": "".join(piste), "force": "".join(str(int(round(v * 9))) for v in force)}
        print(f"{l['id']} {l['qui']:8s} {duree:5.2f} s  note {note:.2f}  {l['texte']}", flush=True)
    json.dump(mesures, open(sortie, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":")); print("CALE", sortie)


if __name__ == "__main__": main(*sys.argv[1:5])
