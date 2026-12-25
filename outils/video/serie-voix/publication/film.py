"""Prépare la sortie d'un petit film du film des parents : textes, image, réglages. Tout vient de sortie-film-parents.json.

Usage : python3 film.py metricool bien tiktok 2100      l'objet `info` de Metricool (createScheduledPost, blogId 7521895) ; 2100 : l'instant de la couverture TikTok, en millisecondes
        python3 film.py metricool argent facebook       la même chose pour Facebook, avec notre image
        python3 film.py buffer bien                     ce que demande Buffer pour YouTube : adresse du film (upload_asset), texte, titre, réglages
Les films et leurs images sont dans le dépôt privé, serie-2026-12/courts-parents/ ; leurs adresses ne marchent qu'une heure, il faut donc créer la publication sans attendre.
Plus court (24/12/2026) : envoyer le film à Buffer (upload_asset, `file`, puis curl PUT) ; il lui donne une adresse courte et durable (`source`), que Metricool accepte aussi. Contrôler ensuite que la copie gardée
par Metricool (static.metricool.com) a la même empreinte que le film.
"""
import json, os, re, sys
from preparer import passagere
ICI = os.path.dirname(os.path.abspath(__file__))
DEPOT = "https://huggingface.co/datasets/rewayah/voix-rewayah/resolve/main/serie-2026-12/courts-parents/"
FILMS = {f["film"]: f for f in json.load(open(ICI + "/sortie-film-parents.json", encoding="utf-8"))["films"]}
VOIX = "Vrais écrans de l'application, données d'exemple. Personnages dessinés, voix de synthèse : %s."      # la licence de l'outil de voix demande de le nommer ; le film le montre aussi à la fin (« voix » dans le fichier : les mêmes mots)
MOTS = re.compile(r"\s(#\w+( #\w+)*)$")


def suivi(texte, reseau, film):      # demandé par le directeur le 24/12/2026 : l'application compte alors les visites que chaque vidéo amène (« fb-bien », « yt-film »)
    return re.sub(r"(https://)?rewayahacademy\.com(?!/)", f"https://rewayahacademy.com/l/{reseau}-{film}", texte)


def a_tous(film, texte):      # le directeur, 25/12/2026 : l'académie n'est pas que pour les enfants. Une vidéo qui parle à tous finit par « Les inscriptions sont ouvertes, pour enfants et adultes : … »
    assert FILMS[film]["public"] == "enfant" or not re.search(r"inscri\w+ votre enfant", texte, re.I), f"{film} parle à tous, et son texte dit « Inscrivez votre enfant » : écrire « pour enfants et adultes » (regles, sortie-film-parents.json)"
    return texte


def fichier(f, reseau):      # « Où va l'argent ? » a sa version pour TikTok, sans le passage des cartes. Une nouvelle vidéo ne sort jamais avant « Je garde » du directeur ; l'ancienne version, elle, ne va plus sur TikTok
    v = f.get("version_tiktok") if reseau == "tiktok" else None
    assert not v or v["accord"], f"{f['titre']} sur TikTok : la version sans les cartes attend l'accord du directeur (version_tiktok, sortie-film-parents.json). Ne rien poser d'ici là"
    return (v or f)["fichier"]


def metricool(film, reseau, couverture=None):
    f = FILMS[film]; heure = re.match(r"\d\d:\d\d", f[reseau]).group(); court = f.get("titre_public", f["titre"]).strip("« »").strip()
    d = {"autoPublish": True, "draft": False, "firstCommentText": "", "hasNotReadNotes": False, "descendants": [], "shortener": False, "media": [passagere(DEPOT + fichier(f, reseau), film)], "mediaAltText": [],
         "providers": [{"network": reseau}], "publicationDate": {"dateTime": f"{f['jour']}T{heure}:00", "timezone": "Africa/Conakry"}, "text": f["textes"][reseau]}
    if reseau == "facebook":
        d["videoThumbnailUrl"] = passagere(DEPOT + f["vignette"], f["vignette"]); d["facebookData"] = {"type": f.get("facebook_type", "REEL"), "title": court}      # POST : une vidéo de plus de 90 secondes, refusée en réel
        d["text"] = suivi(d["text"], "fb", film)
    else:
        assert couverture, "TikTok : donner l'instant de la couverture, en millisecondes"
        d["videoCoverMilliseconds"] = int(couverture)
        d["tiktokData"] = {"disableComment": False, "disableDuet": False, "disableStitch": False, "privacyOption": "PUBLIC_TO_EVERYONE", "commercialContentThirdParty": False, "commercialContentOwnBrand": True, "title": court,
                           "autoAddMusic": False, "photoCoverIndex": 0, "isAigc": True}
    a_tous(film, d["text"])
    return d


def chapitres(f):      # « 0:31 Une petite classe… » : YouTube en fait des chapitres ; les temps viennent de chapitres_film.py
    return "".join(["\n\n" + "\n".join(f"{c['temps']} {c['titre']}" for c in f["chapitres"])] if f.get("chapitres") else [])


LOGO = {"enfant": "Pour inscrire votre enfant", "tous": "Pour vous inscrire, vous ou votre enfant"}
SUITE = " : touchez notre logo juste au-dessus, puis le lien sous notre nom.\n\n"      # vidéo longue seulement : une adresse ne s'y touche pas tant que la chaîne n'est pas vérifiée (25/12/2026) ; dans un court, la phrase serait fausse


def buffer(film):
    f = FILMS[film]; heure = re.match(r"\d\d:\d\d", f["youtube"]).group(); t = f["textes"]; mots = MOTS.search(t["tiktok"]).group(1)
    return {"url": passagere(DEPOT + f.get("fichier_youtube", f["fichier"]), film), "name": f"{film}.mp4", "dueAt": f"{f['jour']}T{heure}:00+00:00", "text": (LOGO[f["public"]] + SUITE if f.get("youtube_type") == "regularVideo" else "") + suivi(a_tous(film, t.get("youtube", t["facebook"])), "yt", film) + chapitres(f) + "\n\n" + VOIX % f.get("voix", "Kyutai TTS (CC BY 4.0)") + "\n\n" + mots,
            "youtube": {"type": f.get("youtube_type", "short"), "title": t["titre_youtube"][:100], "categoryId": "27", "privacy": "public", "madeForKids": False, "isAiGenerated": True}}


if __name__ == "__main__":
    quoi, film, *reste = sys.argv[1:]
    print(json.dumps(metricool(film, *reste) if quoi == "metricool" else buffer(film), ensure_ascii=False, indent=1))
