"""Après une publication : la vidéo est-elle vraiment en ligne, et que voit-on ? Ne lit que des pages publiques, n'écrit rien.

    python3 voir.py v75=https://www.tiktok.com/@rewayah.academy/video/7722568836779642133 v75=https://facebook.com/reel/1834322635359813 v69=https://www.youtube.com/shorts/j32mH3cwi-0

    python3 voir.py --compte       combien de vidéos TikTok compte sur notre page (une de plus après une sortie), et l'adresse des dernières visibles d'ici (États-Unis) : la vraie, sans attendre l'outil

Pour chaque adresse : en ligne ou absente, l'heure de sortie, les réactions quand la page les donne, et l'instant du film montré en couverture (si `studio/out/vNN-fini.mp4` est là).
L'adresse TikTok à donner est `publicUrl`, quand Metricool dit `PUBLISHED`. Tant qu'il dit `AWAITING_CONFIRMATION`, le numéro qu'il montre est provisoire : sa page répond « item doesn't
exist » alors que la vidéo est en ligne sous un autre (la 75, le 23/12/2026 ; le grand film, le 25/12, surveillé trois heures sous un faux numéro). `provisoire` le reconnaît et refuse de conclure. L'adresse `oembed` de TikTok répond oui même pour un numéro inventé : elle ne prouve rien.
BLOQUÉE DANS UN PAYS (le grand film, 25/12/2026 : visible en Arabie saoudite, bloquée en France, Belgique, Guinée, au Sénégal, au Royaume-Uni et aux États-Unis, alors que nos onze autres s'ouvrent). Le compte et TikTok Studio
n'en disent rien : ils sont lus depuis Riyad. Après chaque sortie TikTok, regarder au moins la France et la Guinée : outil Bright Data `web_fetch`, l'adresse suivie de `?is_from_webapp=1`, `country` fr puis gn, `format` text. « Cette vidéo n'est pas
disponible dans ton pays » : bloquée ; le texte de la vidéo : visible ; page vide ou délai dépassé : ne prouve rien, recommencer. Règle de TikTok (contenus commerciaux, 30/10/2026) : les services financiers et les cartes de crédit ne sont montrés que
dans le pays de publication. Donc aucune marque de carte ni de paiement, dite ou écrite, dans une vidéo pour TikTok (explication très probable, pas prouvée).
Facebook choisit lui-même sa couverture quand on ne lui donne pas d'image : la première image du film pour la 36, la 69 et la 75, un moment du milieu (21,5 s) pour la 2 (24/12/2026).
Quand Metricool lui joint notre vignette, il la montre exactement (la 40, 24/12/2026) : ici, « aucune image du film ne lui ressemble » est alors une bonne nouvelle, à confirmer de ses yeux.
Code de sortie : 0 si toutes sont en ligne, 1 sinon.
"""
import html, io, json, os, re, subprocess, sys, tempfile, threading
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
ICI = os.path.dirname(os.path.abspath(__file__)); SORTIES = ICI + "/../../studio/out"
NAVIGATEUR = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Safari/537.36"
FIL = threading.local()       # un fichier de cookies par adresse : TikTok ne donne la couverture qu'à celui qui vient de lire la page
heure = lambda t: datetime.fromtimestamp(int(t), timezone.utc).strftime("%d/%m à %H h %M")


def lire(adresse, *plus):
    if not hasattr(FIL, "cookies"): FIL.cookies = tempfile.NamedTemporaryFile(suffix=".txt").name
    return subprocess.run(["curl", "-s", "-L", "-m", "30", "-A", NAVIGATEUR, "-H", "Accept-Language: fr", "-H", "Accept: text/html,*/*", "-H", "Sec-Fetch-Mode: navigate", "-b", FIL.cookies, "-c", FIL.cookies, *plus, adresse], capture_output=True).stdout


def instant(video, image):
    """L'instant du film qui ressemble le plus à la couverture en ligne."""
    film = f"{SORTIES}/{video}-fini.mp4"
    if not image or not os.path.exists(film): return ""
    try:
        import numpy as np
        from PIL import Image
        i = Image.open(io.BytesIO(image)).convert("L")
    except Exception: return ""
    l, h = i.size; c = min(l, h * 9 / 16); i = i.crop(((l - c) / 2, 0, (l + c) / 2, h)).resize((90, 160))       # une vignette large porte le film au milieu
    a = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", film, "-vf", "scale=90:160,format=gray", "-f", "rawvideo", "-"], capture_output=True).stdout, np.uint8).reshape(-1, 160, 90).astype(float)
    i = np.asarray(i, float); e = np.abs((a - a.mean((1, 2), keepdims=True)) - (i - i.mean())).mean((1, 2)); n = int(e.argmin())      # sans la clarté moyenne : YouTube éclaircit un peu
    return f" · couverture : {n / 30:.1f} s du film".replace(".", ",") + (" (toute première image)" if n < 2 else "") if e[n] < 6 else " · couverture : aucune image du film ne lui ressemble"


def provisoire(n):
    """Un numéro d'attente donné par l'outil, pas celui d'une vidéo. Le même morceau du numéro vaut 13 pour nos onze vidéos, 8 pour l'attente du grand film (25/12/2026)."""
    return (int(n) >> 8) & 63 != 13


def dernieres(nom="rewayah.academy", n=4):
    """Les dernières vidéos que le lecteur du compte montre dans ce pays, avec leur vraie adresse. Une vidéo comptée mais absente d'ici est bloquée dans ce pays (ou pas encore dans la liste)."""
    L = {x["id"]: x for x in (json.loads("{" + t + "}") for t in re.findall(r'"id":"\d{19}","desc":"(?:[^"\\]|\\.)*"', lire(f"https://www.tiktok.com/embed/@{nom}").decode("utf-8", "replace")))}
    return [f"   {heure(int(i) >> 32)} · https://www.tiktok.com/@{nom}/video/{i} · {L[i]['desc'][:60]}" for i in sorted(L, reverse=True)[:n]] or ["   liste illisible, réessayer plus tard"]


def compte(nom="rewayah.academy"):
    m = re.search(r'<script id="__UNIVERSAL_DATA_FOR_REHYDRATION__"[^>]*>(.*?)</script>', lire("https://www.tiktok.com/@" + nom).decode("utf-8", "replace"), re.S)
    s = ((json.loads(m.group(1))["__DEFAULT_SCOPE__"].get("webapp.user-detail") or {}).get("userInfo") or {}).get("stats") if m else None
    return f"TikTok : {s['videoCount']} vidéos visibles, {s['followerCount']} abonnés, {s['heartCount']} cœurs" if s else "TikTok : page du compte illisible, réessayer plus tard"


def tiktok(v, a):
    n = re.search(r"\d{15,}", a)
    if not n or provisoire(n.group(0)): return None, "ce numéro est provisoire, ce n'est pas l'adresse de la vidéo : on ne peut rien en conclure. Compter les vidéos du compte (python3 voir.py --compte), et attendre `publicUrl` dans l'outil"
    m = re.search(r'<script id="__UNIVERSAL_DATA_FOR_REHYDRATION__"[^>]*>(.*?)</script>', lire(a).decode("utf-8", "replace"), re.S)
    if not m: return None, "page illisible, réessayer plus tard"
    d = json.loads(m.group(1))["__DEFAULT_SCOPE__"].get("webapp.video-detail") or {}
    if d.get("statusCode") == 10231: return False, "TikTok l'a acceptée mais la BLOQUE dans ce pays (cette machine est aux États-Unis) : il ne la montre que dans le pays d'où elle est publiée. Regarder pays par pays, voir en haut de ce fichier"
    if d.get("statusCode") or not d.get("itemInfo"): return False, f"TikTok répond « {d.get('statusMsg') or 'rien'} »"
    x = d["itemInfo"]["itemStruct"]; s = x["stats"]
    return True, (f"sortie le {heure(x['createTime'])} · vues {s['playCount']}, cœurs {s['diggCount']}, commentaires {s['commentCount']}, partages {s['shareCount']}, enregistrements {s['collectCount']}"
                  f" · compte : {x['authorStats']['followerCount']} abonnés" + instant(v, lire(x["video"]["originCover"], "-e", "https://www.tiktok.com/")))


def facebook(v, a):
    p = lire(a).decode("utf-8", "replace"); t = re.search(r'<meta property="og:title" content="([^"]*)', p); i = re.search(r'<meta property="og:image" content="([^"]*)', p)
    if not t or not i: return False, "Facebook ne montre pas la vidéo à une personne qui n'a pas de compte"
    h = re.search(r'"creation_time":(\d+)', p); n = re.search(r"\d{12,}", a).group(0)
    # La page porte aussi d'autres vidéos du compte, avec leurs propres comptes : ne lire que le bloc de celle-ci.
    b = next((x for x in p.split('"RelayPrefetchedStreamCache"') if "FBReelsFeedbackBar_feedback" in x and f'"video":{{"id":"{n}"' in x), "")
    r = [f"{mot} {m.group(1)}" for mot, m in ((mot, re.search(cle + r'"?(\d+)', b)) for mot, cle in (("j'aime", '"likers":{"count":'), ("commentaires", '"total_comment_count":'), ("partages", '"share_count_reduced":'))) if m]
    return True, (f"sortie le {heure(h.group(1))}" if h else "heure inconnue") + (" · " + ", ".join(r) if r else "") + instant(v, lire(html.unescape(i.group(1)))) + f" · « {html.unescape(t.group(1))[:60]}… »"


def youtube(v, a):
    n = re.search(r"(?:shorts/|v=|youtu\.be/)([\w-]{11})", a).group(1); r = lire(f"https://www.youtube.com/oembed?format=json&url=https://www.youtube.com/watch?v={n}")
    try: t = json.loads(r)["title"]
    except ValueError: return False, f"YouTube répond « {r.decode('utf-8', 'replace')[:60]} »"
    return True, f"« {t} »" + instant(v, lire(f"https://i.ytimg.com/vi/{n}/oardefault.jpg"))


if __name__ == "__main__":
    if sys.argv[1:] == ["--compte"]: sys.exit(print("\n".join([compte(), *dernieres()])))
    if len(sys.argv) < 2 or not all(re.match(r"v\d+=https://", x) for x in sys.argv[1:]): sys.exit(__doc__)
    def une(x):
        v, a = x.split("=", 1); nom, f = next(((n, f) for n, f in (("TikTok", tiktok), ("Facebook", facebook), ("YouTube", youtube)) if n.lower().replace("youtube", "youtu") in a), (None, None))
        ok, mot = f(v, a) if f else (None, "réseau inconnu")
        return ok is True, f"{v} {nom or '?'} : {'EN LIGNE' if ok else 'ABSENTE' if ok is False else 'INCONNU'} · {mot}"
    with ThreadPoolExecutor(4) as tous: R = list(tous.map(une, sys.argv[1:]))       # quatre adresses à la fois
    for _, ligne in R: print(ligne)
    sys.exit(0 if all(ok for ok, _ in R) else 1)
