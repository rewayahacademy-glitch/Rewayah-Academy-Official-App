"""Prépare une publication : tout ce que l'outil demande, prêt à copier. Aucune vidéo ne passe par le dépôt GitHub.

Usage : python3 preparer.py v69 2026-12-23T09:00        heure de la Guinée (GMT) ; 09:00 le matin, 18:30 le soir
        python3 preparer.py --chercher v74 v18          rapporte les vidéos du dépôt privé (session neuve), donne leur taille
        python3 preparer.py --buffer v74 v18            ce que demande Buffer : texte, titre, image de couverture
        python3 preparer.py --couvertures planche.png   les images de couverture de toutes les vidéos, à regarder
        python3 preparer.py --facebook v14 2027-01-01T09:00   la même chose que la première ligne, pour Facebook seulement, avec sa vignette
Rend l'objet `info` de Metricool (outil createScheduledPost, blogId 7521895). L'adresse de la vidéo vient du dépôt privé
Hugging Face et ne marche qu'une heure : Metricool en garde aussitôt sa propre copie, il faut donc programmer sans attendre.
"""
import json, os, re, subprocess, sys
ICI = os.path.dirname(os.path.abspath(__file__)); STUDIO = ICI + "/../../studio"; T = STUDIO + "/src/pubs/serie2/textes"
DEPOT = "https://huggingface.co/datasets/rewayah/voix-rewayah/resolve/main/serie-2026-12/videos-2026-12-22/{}-fini.mp4"
VIGNETTES = "https://huggingface.co/datasets/rewayah/voix-rewayah/resolve/main/serie-2026-12/vignettes/{}.png"
sec = lambda h: sum(float(x) * k for x, k in zip(h.replace(",", ".").split(":"), (3600, 60, 1)))
DECALE = {"v73": -500}   # millisecondes : à l'instant calculé, les yeux sont fermés
texte = lambda v: json.load(open(f"{T}/{v}.json", encoding="utf-8"))


def couverture(v):
    """L'image où la première phrase vient d'être dite en entier : c'est l'accroche, écrite en grand."""
    mots = lambda s: re.sub(r"[^\w]", "", s.lower()); but = len(mots(texte(v)["lignes"][0]["texte"])); vu = 0
    for bloc in open(f"{STUDIO}/out/{v}.fr.srt", encoding="utf-8").read().strip().split("\n\n"):
        _, temps, *dit = bloc.split("\n"); vu += len(mots(" ".join(dit))); fin = sec(temps.split(" --> ")[1])
        if vu >= but * 0.95: break
    return int(fin * 1000) - 120 + DECALE.get(v, 0)


def passagere(adresse, nom):
    """Une adresse publique qui ne marche qu'une heure, pour un fichier du dépôt privé."""
    r = subprocess.run(["curl", "-s", "-o", "/dev/null", "-w", "%{redirect_url}", adresse], capture_output=True, text=True).stdout
    assert r.startswith("https://"), f"{nom} n'est pas dans le dépôt privé"
    return r


def facebook_avec_vignette(v, quand):
    """Facebook seul, avec notre image (24/12/2026) : l'autre outil, Buffer, ne prend pas d'image pour Facebook. Seulement pour une vignette que le directeur a gardée."""
    d = info(v, quand); d["providers"] = [{"network": "facebook"}]; d.pop("tiktokData"); d.pop("videoCoverMilliseconds")
    d["videoThumbnailUrl"] = passagere(VIGNETTES.format(v), f"la vignette {v}")
    return d


def info(v, quand):
    d = texte(v); adresse = passagere(DEPOT.format(v), v)
    return {"autoPublish": True, "draft": False, "firstCommentText": "", "hasNotReadNotes": False, "descendants": [], "shortener": False, "media": [adresse], "mediaAltText": [],
            "videoCoverMilliseconds": couverture(v), "providers": [{"network": "tiktok"}, {"network": "facebook"}], "publicationDate": {"dateTime": quand + ":00", "timezone": "Africa/Conakry"}, "text": d["legende"],
            # voix de synthèse : on le dit. Une vidéo qui invite à s'inscrire porte la mention « contenu promotionnel », comme TikTok le demande.
            "tiktokData": {"disableComment": False, "disableDuet": False, "disableStitch": False, "privacyOption": "PUBLIC_TO_EVERYONE", "commercialContentThirdParty": False, "commercialContentOwnBrand": d["famille"] != "valeur", "title": d["titre"], "autoAddMusic": False, "photoCoverIndex": 0, "isAigc": True},
            "facebookData": {"type": "REEL", "title": d["titre"]}}


def tampon(v):
    """Ce que demande Buffer (outil create_post), le même texte pour les trois réseaux. YouTube : une vidéo par jour au plus (offre gratuite, 22/12/2026)."""
    d = texte(v); titres = json.load(open(ICI + "/titres_youtube.json", encoding="utf-8")); promo = d["famille"] != "valeur"
    return {"text": d["legende"], "couverture": couverture(v), "tiktok": {"title": d["titre"], "isAiGenerated": True, "isBrandOrganic": promo}, "facebook": {"type": "reel"},
            "youtube": {"type": "short", "title": titres.get(v, d["legende"].split("\n")[0])[:100], "categoryId": "27", "privacy": "public", "madeForKids": False, "isAiGenerated": True}}


if __name__ == "__main__":
    if sys.argv[1] == "--chercher":
        for v in sys.argv[2:]:
            for f in (f"{v}-fini.mp4", f"{v}.fr.srt"):
                c = f"{STUDIO}/out/{f}"; os.makedirs(STUDIO + "/out", exist_ok=True)
                if not os.path.exists(c): subprocess.run(["curl", "-sSfL", "-o", c, DEPOT.format(v).rsplit("/", 1)[0] + "/" + f], check=True)
            print(v, os.path.getsize(f"{STUDIO}/out/{v}-fini.mp4"), "octets")
    elif sys.argv[1] == "--buffer":
        for v in sys.argv[2:]: print(v, json.dumps(tampon(v), ensure_ascii=False))
    elif sys.argv[1] == "--couvertures":
        vs = sorted(f[:3] if f[3] in ".-" else f[:4] for f in os.listdir(STUDIO + "/out") if re.match(r"v\d\d\w?-fini\.mp4$", f)); vs = [v for v in vs if texte(v).get("legende")]; d = sys.argv[2] + ".d"; os.makedirs(d, exist_ok=True)
        for v in vs: subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-ss", str(couverture(v) / 1000), "-i", f"{STUDIO}/out/{v}-fini.mp4", "-frames:v", "1", "-vf", "scale=200:-2,drawtext=text=" + v + ":x=6:y=h-24:fontsize=18:fontcolor=white", f"{d}/{v}.png"], check=True)
        subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-pattern_type", "glob", "-i", f"{d}/v*.png", "-vf", "tile=10x8", "-frames:v", "1", sys.argv[2]], check=True); print(len(vs), "couvertures :", sys.argv[2])
    elif sys.argv[1] == "--facebook": print(json.dumps(facebook_avec_vignette(sys.argv[2], sys.argv[3]), ensure_ascii=False))
    else: print(json.dumps(info(sys.argv[1], sys.argv[2]), ensure_ascii=False))
