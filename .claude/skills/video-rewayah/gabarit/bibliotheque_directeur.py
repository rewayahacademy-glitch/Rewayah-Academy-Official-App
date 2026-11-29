"""Bibliothèque d'états du directeur : reconstruit, depuis les prises, tous les segments propres, détourés une fois (cache).

    python3 -I bibliotheque_directeur.py construire --prises <dossier> [<dossier> ...] --sortie <bibliotheque> [--fils 4] [--partie 1/2]
    python3 -I bibliotheque_directeur.py proposer --sortie <bibliotheque>      (propose des segments propres depuis l'analyse ; à regarder avant de les retenir)

- Les segments retenus sont dans bibliotheque_segments.json (à côté de ce script) : une ligne par segment, regardé à la main.
- <bibliotheque> (hors du dépôt, par exemple $S/bibliotheque_directeur) reçoit :
    analyse.json      l'analyse MediaPipe de chaque prise, à 15 i/s (bibliotheque_analyse.py, lancée si elle manque)
    cache/<prise>/%06d.png   les images détourées (RGBA 1080 x 1920), numérotées par l'indice absolu à 30 i/s dans la prise : un détourage ne se refait jamais
    index.json        la bibliothèque : une entrée par (état, segment) avec source, de, a, miroir, qualité, regard, tête (place et taille du visage), luminosité
    controle/<état>.jpg   une planche par état, sur violet, pour juger le détourage
- Détourage : RobustVideoMatting (voir detourer_directeur.py pour l'installation), RVM_DEPOT et RVM_POIDS.
"""
import glob, hashlib, json, os, subprocess, sys, time

AICI = os.path.dirname(os.path.abspath(__file__))
FPS = 30


def arg(nom, defaut=None, liste=False):
    if "--" + nom not in sys.argv: return defaut
    i = sys.argv.index("--" + nom) + 1
    if not liste: return sys.argv[i]
    out = []
    while i < len(sys.argv) and not sys.argv[i].startswith("--"): out.append(sys.argv[i]); i += 1
    return out


def charger_segments():
    return json.load(open(os.path.join(AICI, "bibliotheque_segments.json"), encoding="utf-8"))


def chemin_prise(nom, dossiers):
    for d in dossiers:
        for f in (os.path.join(d, nom + ".mp4"), os.path.join(d, "src", nom + ".mp4")):
            if os.path.exists(f): return f
    raise SystemExit(f"prise « {nom} » introuvable dans {dossiers}")


def construire():
    import numpy as np
    from PIL import Image
    sortie = os.path.abspath(arg("sortie")); dossiers = arg("prises", liste=True) or []
    os.makedirs(os.path.join(sortie, "cache"), exist_ok=True)
    cfg = charger_segments(); noms = cfg["prises"]
    chemins = {c: chemin_prise(n, dossiers) for c, n in noms.items()}
    fa = os.path.join(sortie, "analyse.json")
    if not os.path.exists(fa):
        subprocess.run([sys.executable, "-I", os.path.join(AICI, "bibliotheque_analyse.py"), fa, *chemins.values()], check=True)
    analyse = json.load(open(fa))
    segs = cfg["segments"]
    if arg("partie"):
        i, n = map(int, arg("partie").split("/")); segs = [s for k, s in enumerate(segs) if k % n == i - 1]
    import torch
    torch.set_num_threads(int(arg("fils", "4")))
    sys.path.insert(0, os.environ.get("RVM_DEPOT", "/tmp/rvm/repo"))
    from model import MattingNetwork
    m = MattingNetwork("resnet50").eval()
    m.load_state_dict(torch.load(os.environ.get("RVM_POIDS", "/tmp/rvm/rvm_resnet50.pth"), map_location="cpu"))
    tens = lambda a: torch.from_numpy(a).permute(2, 0, 1).float().div(255)[None]
    t0 = time.time()
    for s in segs:
        cle = noms[s["prise"]]; cd = os.path.join(sortie, "cache", cle); os.makedirs(cd, exist_ok=True)
        k0 = int(round(s["de"] * FPS)); n = int(round((s["a"] - s["de"]) * FPS))
        manque = [k for k in range(k0, k0 + n) if not os.path.exists(os.path.join(cd, f"{k:06d}.png"))]
        if not manque: print(s["id"], "déjà en cache", flush=True); continue
        tmp = os.path.join(sortie, "travail", s["id"]); os.makedirs(tmp, exist_ok=True)
        for f in glob.glob(tmp + "/*.png"): os.unlink(f)
        a, b = manque[0], manque[-1] + 1
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", f"{a / FPS:.4f}", "-i", chemins[s["prise"]], "-frames:v", str(b - a), "-vf",
                        "fps=30,scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920", "-an", tmp + "/%06d.png"], check=True)
        fs = sorted(glob.glob(tmp + "/*.png")); rec = [None] * 4
        with torch.no_grad():
            t = tens(np.array(Image.open(fs[0]).convert("RGB")))
            for _ in range(12): _, _, *rec = m(t, *rec, 0.4)
            for j, f in enumerate(fs):
                k = a + j; rgb = np.array(Image.open(f).convert("RGB"))
                _, pha, *rec = m(tens(rgb), *rec, 0.4)
                if k not in manque: continue
                al = np.clip((pha[0, 0].clamp(0, 1).numpy() - 0.03) / 0.94, 0, 1)
                Image.fromarray(np.dstack([rgb, (al * 255 + 0.5).astype(np.uint8)]), "RGBA").save(os.path.join(cd, f"{k:06d}.png"), compress_level=1)
        for f in fs: os.unlink(f)
        print(s["id"], s["prise"], s["de"], s["a"], len(fs), "images", "%.0fs" % (time.time() - t0), flush=True)
    if arg("partie"): return  # l'index et les planches se font en un seul passage, à la fin, sans --partie
    index(sortie, cfg, noms, analyse)


def index(sortie, cfg, noms, analyse):
    import numpy as np
    from PIL import Image
    ent = []
    for s in cfg["segments"]:
        cle = noms[s["prise"]]; a = analyse[cle]
        xs = [x for x in a if s["de"] <= x["t"] < s["a"] and x["face"]]
        if not xs: print("ALERTE : aucune analyse de visage pour", s["id"]); continue
        moy = lambda q: float(np.mean([x[q] for x in xs]))
        k0 = int(round(s["de"] * FPS)); n = int(round((s["a"] - s["de"]) * FPS))
        cd = os.path.join(sortie, "cache", cle)
        manque = [k for k in range(k0, k0 + n) if not os.path.exists(os.path.join(cd, f"{k:06d}.png"))]
        if manque: print("ALERTE :", s["id"], len(manque), "images absentes du cache"); continue
        lum = []
        for k in range(k0, k0 + n, max(1, n // 6)):
            im = np.array(Image.open(os.path.join(cd, f"{k:06d}.png")).convert("RGBA").resize((135, 240)), dtype=np.float32)
            msk = im[..., 3] > 240
            if msk.any(): lum.append(float((im[..., :3].mean(-1)[msk]).mean()))
        qa = {"regard_bas": round(float(np.mean([x["bas"] > 0.55 for x in xs])), 2), "bouche_ouverte": round(float(np.mean([x["bouche"] > 0.2 for x in xs])), 2),
              "tete_basse_max": round(max(x["pitch"] for x in xs), 1)}
        for etat in s["etats"]:
            miroir = bool(etat == "regarde_praxis" and s.get("regard") == "droite")  # Praxis est à gauche de l'écran
            ent.append({"id": s["id"], "etat": etat, "source": noms[s["prise"]], "prise": s["prise"], "de": s["de"], "a": s["a"], "k0": k0, "images": n,
                        "miroir": miroir, "role": s.get("role"), "tourne": bool(s.get("tourne")), "qualite": s["qualite"], "regard": s.get("regard", "camera"), "note": s.get("note", ""),
                        "tete": {"nx": round(moy("nx"), 4), "ny": round(moy("ny"), 4), "ipd": round(moy("ipd"), 4), "yaw": round(moy("yaw"), 1), "pitch": round(moy("pitch"), 1)},
                        "luminosite": round(float(np.mean(lum)), 1) if lum else None, "qa": qa})
    json.dump({"fps": FPS, "cache": "cache", "segments": ent}, open(os.path.join(sortie, "index.json"), "w"), indent=1, ensure_ascii=False)
    os.makedirs(os.path.join(sortie, "controle"), exist_ok=True)
    for etat in sorted({e["etat"] for e in ent}):
        L = [e for e in ent if e["etat"] == etat]
        pl = Image.new("RGB", (108 * 8, 192 * len(L)), (134, 82, 230))
        for r, e in enumerate(L):
            for c in range(8):
                k = e["k0"] + int((e["images"] - 1) * c / 7)
                im = Image.open(os.path.join(sortie, "cache", e["source"], f"{k:06d}.png")).resize((108, 192))
                if e["miroir"]: im = im.transpose(Image.FLIP_LEFT_RIGHT)
                pl.paste(im, (c * 108, r * 192), im)
        pl.save(os.path.join(sortie, "controle", etat + ".jpg"), quality=86)
    print(len(ent), "entrées ; index :", os.path.join(sortie, "index.json"))
    for e in ent: print(" ", e["etat"].ljust(14), e["id"], e["source"][-6:], f'{e["de"]}-{e["a"]}', "miroir" if e["miroir"] else "      ", e["qualite"], "lum", e["luminosite"], e["qa"])


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "construire": construire()
    else: raise SystemExit(__doc__)
