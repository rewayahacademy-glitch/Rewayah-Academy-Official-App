"""Mesure les voix d'une vidéo : l'instant de chaque mot écrit, la forme des lèvres et la force, image par image.

Usage : python caler2.py <video> <dossier des voix>
        python caler2.py --serie <dossier> v12 v13 …      (voix dans <dossier>/v12, <dossier>/v13…)
Lit   : studio/src/pubs/serie2/textes/<video>.json
Écrit : studio/public/audio/<video>/<id>.wav (voix coupée au plus juste, jamais versionnée)
        studio/src/pubs/serie2/mesures/<video>.json (des nombres seulement)

Les mots sont calés lettre par lettre sur le son (alignement forcé MMS, torchaudio), pas devinés : les sous-titres et la
bouche suivent vraiment la voix. La forme des lèvres vient des lettres du français (ou, on, ch, m, f…).
"""
import difflib, json, os, re, sys, unicodedata
import numpy as np, soundfile as sf, torch, torchaudio as ta
import muet

ICI = os.path.dirname(os.path.abspath(__file__))
STUDIO = os.path.join(ICI, "..", "studio")
IPS = 30
torch.set_num_threads(int(os.environ.get("FILS", "2")))

DIRE = (("Rewayah", "Riwaya"), ("Sayyid ", "Sayyide "), ("point com", "point comme"), ("ﷺ", "paix et salut sur lui"))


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


print("chargement de l'alignement…", flush=True)
paquet = ta.pipelines.MMS_FA
modele, dico = paquet.get_model(with_star=False).eval(), paquet.get_dict(star=None)

def faire(video, voix):
    lignes = json.load(open(f"{STUDIO}/src/pubs/serie2/textes/{video}.json", encoding="utf-8"))["lignes"]
    os.makedirs(f"{STUDIO}/public/audio/{video}", exist_ok=True)
    os.makedirs(f"{STUDIO}/src/pubs/serie2/mesures", exist_ok=True)
    sortie = f"{STUDIO}/src/pubs/serie2/mesures/{video}.json"
    mesures = {}
    coupes = {}  # ce qu'on a gardé de chaque fichier [début, durée] : une autre voix sur la même parole se coupe pareil

    muet.taire(video)
    for l in lignes:
        if l.get("muet"): mesures[l["id"]] = muet.mesure(l); print(l["id"], "la voix se tait", mesures[l["id"]]["duree"], "s"); continue
        src = f"{voix}/{l['id']}.wav"
        if not os.path.exists(src):
            print(l["id"], "ABSENT"); continue
        x, sr = sf.read(src, always_2d=True)
        mono = x.mean(1)
        # Couper au plus juste : la parole, 50 ms avant, 130 ms après.
        pas = sr // 100
        e = np.array([np.sqrt(np.mean(mono[i:i + pas] ** 2) + 1e-12) for i in range(0, len(mono) - pas, pas)])
        seuil = max(0.006, e.max() * 0.045)
        on = np.where(e > seuil)[0]
        a, b = max(0, on[0] * pas - int(0.05 * sr)), min(len(mono), (on[-1] + 1) * pas + int(0.13 * sr))
        y = x[a:b].copy()
        n1, n2 = int(0.012 * sr), int(0.05 * sr)
        y[:n1] *= np.linspace(0, 1, n1)[:, None]; y[-n2:] *= np.linspace(1, 0, n2)[:, None]
        sf.write(f"{STUDIO}/public/audio/{video}/{l['id']}.wav", y, sr, subtype="PCM_16")
        mono = y.mean(1); duree = len(mono) / sr

        dit = l.get("dit") or l["texte"]
        for u, v in DIRE:
            dit = dit.replace(u, v)
        mots_dits = [m for m in jetons(dit) if lettres(m)]
        suite, formes, bornes = [], [], []
        for m in mots_dits:
            b_, f_ = levres_du_mot(m)
            bornes.append((len(suite), len(suite) + len(b_))); suite += list(b_); formes += f_
        w16 = ta.functional.resample(torch.tensor(mono, dtype=torch.float32)[None], sr, 16000)
        with torch.inference_mode():
            em, _ = modele(w16)
        cibles = torch.tensor([[dico[c] for c in suite]], dtype=torch.int32)
        ali, sc = ta.functional.forced_align(em, cibles, blank=0)
        spans = ta.functional.merge_tokens(ali[0], sc[0].exp())
        ratio = duree / em.shape[1]
        deb = [s.start * ratio for s in spans]; fin = [s.end * ratio for s in spans]
        note = float(np.mean([s.score for s in spans]))
        # La voix de synthèse ajoute parfois un souffle ou un bruit après le dernier mot : on coupe au premier vrai silence.
        niveau = lambda t0, t1: 20 * np.log10(np.sqrt(np.mean(mono[int(t0 * sr):max(int(t0 * sr) + 1, int(t1 * sr))] ** 2) + 1e-12))
        voix_db = niveau(deb[0], fin[-1])
        c = fin[-1] + 0.02
        while c + 0.05 < duree and niveau(c, c + 0.05) > voix_db - 26 and c < fin[-1] + 0.6:
            c += 0.02
        if duree - c > 0.22:
            print(f"    {l['id']} : {duree - c - 0.1:.2f} s de bruit ou de vide coupées après le dernier mot", flush=True)
            y = y[: int((c + 0.1) * sr)]
            y[-n2:] *= np.linspace(1, 0, n2)[:, None]
            sf.write(f"{STUDIO}/public/audio/{video}/{l['id']}.wav", y, sr, subtype="PCM_16")
            mono = y.mean(1); duree = len(mono) / sr
        coupes[l["id"]] = [round(a / sr, 4), round(duree, 4)]
        # Un bruit au milieu d'une pause se signale, il ne se coupe pas tout seul.
        for k in range(len(bornes) - 1):
            g0, g1 = fin[bornes[k][1] - 1] + 0.14, deb[bornes[k + 1][0]] - 0.04
            if g1 - g0 > 0.12 and np.median([niveau(q, q + 0.04) for q in np.arange(g0, g1 - 0.02, 0.04)]) > voix_db - 20:
                print(f"    {l['id']} : à écouter, un son entre « {mots_dits[k]} » et « {mots_dits[k + 1]} » ({g0:.2f} à {g1:.2f} s)", flush=True)
        # La fin d'un mot : jusqu'au mot suivant s'il arrive vite, sinon là où la voix retombe.
        t_mots = []
        for k, (i0, i1) in enumerate(bornes):
            d0 = deb[i0]
            f0 = fin[i1 - 1]
            s1 = deb[bornes[k + 1][0]] if k + 1 < len(bornes) else duree - 0.1
            t_mots.append([d0, s1 if s1 - f0 < 0.16 else min(s1, f0 + 0.12)])
        # Des mots dits aux mots écrits.
        ecrits = jetons(l["texte"])
        cle = [lettres(m.replace(".com", "")) if m not in ("ﷺ",) else "ﷺ" for m in ecrits]
        dits = [lettres(m) for m in mots_dits]
        norm = lambda s: s.replace("riwaya", "rewayah").replace("sayyide", "sayyid")
        t_ecrits = [None] * len(ecrits)
        for op, i1, i2, j1, j2 in difflib.SequenceMatcher(None, [norm(c) for c in cle], [norm(c) for c in dits], autojunk=False).get_opcodes():
            if op == "equal":
                for i, j in zip(range(i1, i2), range(j1, j2)): t_ecrits[i] = t_mots[j]
            elif op == "replace":
                t0, t1 = t_mots[j1][0], t_mots[j2 - 1][1]
                poids = np.cumsum([0] + [max(1, len(cle[i])) for i in range(i1, i2)]); poids = poids / poids[-1]
                for k, i in enumerate(range(i1, i2)): t_ecrits[i] = [t0 + (t1 - t0) * poids[k], t0 + (t1 - t0) * poids[k + 1]]
        for i, v in enumerate(t_ecrits):
            if v is None:
                p = t_ecrits[i - 1][1] if i else 0.0
                t_ecrits[i] = [p, p]
        # Les lèvres : chaque lettre va du milieu de l'écart précédent au milieu de l'écart suivant ; silences = repos.
        N = int(np.ceil(duree * IPS)) + 1
        piste = ["X"] * N
        for k in range(len(suite)):
            g = deb[k] if k == 0 or deb[k] - fin[k - 1] > 0.28 else (fin[k - 1] + deb[k]) / 2
            d = fin[k] + 0.09 if k + 1 == len(suite) or deb[k + 1] - fin[k] > 0.28 else (fin[k] + deb[k + 1]) / 2
            forme = formes[k]
            if forme == "s":
                forme = formes[k - 1] if k and formes[k - 1] not in ("M", "F", "s") else "S"
            # La bouche devance un peu le son (une image), comme en animation.
            for i in range(max(0, int(round((g - 0.033) * IPS))), min(N, max(int(round((g - 0.033) * IPS)) + 1, int(round((d - 0.033) * IPS))))):
                piste[i] = forme
            if forme in "MF":
                c = int(round(((deb[k] + fin[k]) / 2 - 0.033) * IPS))
                for i in (c - 1, c):
                    if 0 <= i < N: piste[i] = forme
        r = np.array([np.sqrt(np.mean(mono[int(i * sr / IPS):int((i + 1) * sr / IPS)] ** 2) + 1e-12) if int(i * sr / IPS) < len(mono) else 1e-6 for i in range(N)])
        db = 20 * np.log10(r + 1e-9)
        force = np.clip((db + 42) / 26, 0, 1)
        mesures[l["id"]] = {"duree": round(duree, 3), "mots": [[round(p, 3), round(q, 3)] for p, q in t_ecrits], "levres": "".join(piste), "force": "".join(str(int(round(v * 9))) for v in force)}
        print(f"{l['id']} {duree:.2f}s note={note:.2f} {' '.join(f'{m}@{t[0]:.2f}' for m, t in zip(ecrits, t_ecrits))}", flush=True)
        print("   ", "".join(piste), flush=True)

    json.dump(coupes, open(f"{voix}/coupes.json", "w"))
    json.dump(mesures, open(sortie, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    print("CALE", sortie)


if sys.argv[1] == "--serie":
    for v in sys.argv[3:]: faire(v, f"{sys.argv[2]}/{v}")
else: faire(sys.argv[1], sys.argv[2])
