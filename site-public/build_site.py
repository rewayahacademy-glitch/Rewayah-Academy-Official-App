"""Build the public site beside the Flutter Web bundle (build/web).

Production (the `main` build, served on rewayahacademy.com) is indexed: robots,
sitemap and canonical URLs on the domain. Any other build is a preview and stays
noindex. Host rules in build/web/vercel.json send the app to app.rewayahacademy.com.

Art direction: one motif, the arch of the brand symbol (an arch shaped like a
book, an open door; decision M-21). It masks every picture, shapes the hero and
opens the home page's scroll scene. Layout per page lives in
content/direction.json; the pictures and their alt text in content/images.json.
"""

from __future__ import annotations

import argparse
import functools
import hashlib
import html
import importlib.util
import json
import os
import re
import shutil
import sys
from datetime import date
from pathlib import Path
from urllib.parse import urlparse


ROOT = Path(__file__).resolve().parent


def _load_module(name: str):
    spec = importlib.util.spec_from_file_location(name, ROOT / f"{name}.py")
    if spec is None or spec.loader is None:
        raise ImportError(name)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


# Prix lus dans la base au build (public.tarifs_publics), repli sur la decision.
tarifs_mod = _load_module("bloc_tarifs")
# Combien de fois et combien de temps un parent peut ecouter une seance : les reglages, dits dans chaque langue.
visites_mod = _load_module("bloc_visites")
# Les images du site : de vrais ecrans de l'application sur l'arche de la marque (cadres.py), une composition par emplacement.
cadres_mod = _load_module("cadres")
# Combien de temps durent les bases, par age (content/programme.json, compare a REGLAGES.md par les tests).
programme_mod = _load_module("bloc_programme")
# Avis publies lus dans la base au build (public.avis_publics), repli sur content/avis.json.
avis_mod = _load_module("bloc_avis")
# La page « Verifier un document » de chaque langue, legere et autonome.
verifier_mod = _load_module("page_verifier")
# Langues du site (K-41) : une adresse par langue, pages statiques, aucun script de traduction (fiche SITE-LANGUES).
langues_mod = _load_module("langues")
# Les dates s'ecrivent partout de la meme facon : les mois viennent des avis, et une phrase datee est reconnue comme traduite.
tarifs_mod.MOIS_LANGUES = avis_mod.MOIS_LANGUES
langues_mod.TEXTES_DES_MODULES[:] = [avis_mod.TEXTES, avis_mod.TEXTES_REPLI, tarifs_mod.PHRASES_DATE,
                                     {l: {"mois": "\n".join(f"{m}\nde {m} de" for m in mois)} for l, mois in avis_mod.MOIS_LANGUES.items()}]
# Chaque page porte la seule mise en forme qui peut y jouer, au lieu d'attendre la feuille entiere (23/12/2026).
feuille_mod = _load_module("feuille")
partage_mod = _load_module("partage")
# Contexte de la page en cours de rendu : sa langue, et les langues presentes dans cette construction.
_LANGUE = {"code": "fr", "disponibles": ["fr"]}
CONTENT = ROOT / "content" / "pages.json"
DIRECTION = ROOT / "content" / "direction.json"
IMAGES = ROOT / "content" / "images.json"
REQUIRED = {
    "/fr/",
    "/fr/familles",
    "/fr/cours",
    "/fr/comment-ca-marche",
    "/fr/tarifs",
    "/fr/academie",
    "/fr/articles",
    "/fr/aide",
    "/fr/avis",
    "/fr/recrutement",
    "/fr/contact",
    "/fr/protection-des-enfants",
    "/fr/legal/mentions",
    "/fr/legal/conditions",
    "/fr/legal/annulation-remboursement",
    "/fr/legal/confidentialite",
    "/fr/legal/cookies",
    "/fr/accessibilite",
}
APP_LINKS = {"/connexion"}
# Formule institutionnelle publiable telle quelle (registre de marque M-19, 29/09 et 14/10/2026).
PIED_ACCROCHE = "Rewayah Academy enseigne le Coran en ligne depuis le 1er mai 2024."

NAV = (
    ("Cours", "/fr/cours"),
    ("Familles", "/fr/familles"),
    ("Tarifs", "/fr/tarifs"),
    ("Articles", "/fr/articles"),
    ("Avis", "/fr/avis"),   # directeur, 06/11/2026 : les avis se voient, pas caches au pied de page
    ("Se connecter", "/connexion"),
)
FOOTER = (
    ("Comment ça marche", "/fr/comment-ca-marche"),
    ("Académie", "/fr/academie"),
    ("Recrutement", "/fr/recrutement"),
    ("Aide", "/fr/aide"),
    ("Contact", "/fr/contact"),
    ("Protection des enfants", "/fr/protection-des-enfants"),
    ("Mentions légales", "/fr/legal/mentions"),
    ("Conditions", "/fr/legal/conditions"),
    ("Annulation et remboursement", "/fr/legal/annulation-remboursement"),
    ("Confidentialité", "/fr/legal/confidentialite"),
    ("Cookies", "/fr/legal/cookies"),
    ("Accessibilité", "/fr/accessibilite"),
)
ASSETS = "/fr/assets"
# Domaine (directeur, 23/10/2026) : le site public a la racine du domaine, l'application et sa PWA sur app.
# Un seul projet Vercel sert les deux noms ; build/web/vercel.json aiguille selon le nom demande.
DOMAINE_SITE = "rewayahacademy.com"
DOMAINE_APP = "app." + DOMAINE_SITE
DOMAINE_WWW = "www." + DOMAINE_SITE
ORIGINE_SITE = "https://" + DOMAINE_SITE
ORIGINE_APP = "https://" + DOMAINE_APP
# L'alias de production d'avant le domaine : il reste servi (le workflow le controle), jamais indexe.
ALIAS_VERCEL = "rewayah-academy.vercel.app"
# Les pages qu'une personne dit a voix haute, ou tape sans la langue (rewayahacademy.com/tarifs). Une liste exacte, jamais une regle
# large : toute autre adresse sans langue part vers l'application. Aucune de celles-ci n'y existe (« avis » y existe : elle n'y est pas).
PAGES_SANS_LANGUE = ("academie", "adultes", "aide", "articles", "comment-ca-marche", "contact", "cours", "familles", "poular", "recrutement", "tarifs", "verifier")
# REF-SUIVI (directeur, 22/11/2026) : l'organisation qui a envoye la famille (?ref=chingford-londres dans un courriel de
# mosquee) est gardee 30 jours dans le navigateur (cle rw_ref, « ref|date »), la premiere gagne ; chaque lien vers la
# connexion de l'application la porte alors. Sans stockage, le ref de l'adresse courante sert quand meme a cette page.
SCRIPT_REF = (
    "(function(){var R=/^[a-z0-9-]{1,48}$/,K='rw_ref',J=2592e6,v=null,r=null,s=null;"
    "try{r=new URLSearchParams(location.search).get('ref');if(!(r&&R.test(r)))r=null;s=window.localStorage;"
    "var o=s.getItem(K),p=o?o.split('|'):[],t=Date.parse(p[1]);"
    "if(p[0]&&R.test(p[0])&&t&&Date.now()-t<J)v=p[0];"
    "if(!v&&r){s.setItem(K,r+'|'+new Date().toISOString());}}catch(e){}"
    "v=v||r;if(!v)return;"
    "document.addEventListener('DOMContentLoaded',function(){"
    "document.querySelectorAll('a[href]').forEach(function(a){try{"
    "var u=new URL(a.getAttribute('href'),location.href);"
    "if((u.hostname===location.hostname&&u.pathname.indexOf('/connexion')===0)||u.hostname==='" + DOMAINE_APP + "'){"
    "if(!u.searchParams.has('ref')){u.searchParams.set('ref',v);a.href=u.href}}}catch(e){}})})})();"
)

# LIENS-PROMOTION (directeur, 22/12/2026) : un lien partagé compte une visite, puis un clic vers l'inscription, une fois
# par jour et par navigateur. Le site envoie la fin du lien et rien d'autre : ni adresse, ni appareil, ni personne. Les
# robots d'aperçu (WhatsApp, Facebook) ne jouent pas les scripts : ils ne comptent pas.
SCRIPT_PASSAGE = (
    "(function(){var A=%s,R=/^[a-z0-9-]{1,48}$/;"
    "function n(g,r){var k='rw_vu_'+g,m=r+'|'+new Date().toISOString().slice(0,10);"
    "try{if(localStorage.getItem(k)===m)return;localStorage.setItem(k,m)}catch(e){}"
    "try{fetch(A.url,{method:'POST',keepalive:true,headers:{apikey:A.cle,'Content-Type':'application/json'},"
    "body:JSON.stringify({p_ref:r,p_geste:g})}).catch(function(){})}catch(e){}}"
    "var r=null;try{r=new URLSearchParams(location.search).get('ref')}catch(e){}"
    "if(r&&R.test(r))n('visite',r);"
    "document.addEventListener('click',function(e){var a=e.target&&e.target.closest?e.target.closest('a[href]'):null;"
    "if(!a)return;try{var u=new URL(a.href),v=u.searchParams.get('ref');"
    "if(v&&R.test(v)&&u.pathname.indexOf('/connexion')===0)n('inscription',v)}catch(x){}},true)})();"
)


def script_passage() -> str:
    """Le compteur, ou rien quand la construction n'a pas l'adresse publique du serveur (poste local)."""
    source = _AVIS_SOURCE["v"]
    if not source:
        return ""
    adresse = {"url": source["url"].rsplit("/", 1)[0] + "/lien_promotion_passage", "cle": source["cle"]}
    return "<script>" + SCRIPT_PASSAGE % json.dumps(adresse, separators=(",", ":")).replace("<", "\\u003c") + "</script>"


# Les quatre fichiers officiels du logo (assets/brand/logo/), copies telles quelles.
LOGO = {
    "horizontal": ("logo-horizontal.svg", 1027, 287),
    "horizontal-blanc": ("logo-horizontal-white.svg", 1027, 287),
    "horizontal-encre": ("logo-horizontal-ink.svg", 1027, 287),
    "symbole": ("symbole.svg", 716, 707),
    "symbole-blanc": ("symbole-white.svg", 716, 707),
}


# Textes ecrits dans le code (menus, pied de page, questions de l'accueil...) : pour une autre langue, content/ui.<langue>.json
# donne la traduction de chaque phrase francaise, mot pour mot. Un texte absent reste en francais : le test de completude
# d'une langue (tests/test_langues.py) refuse alors la construction de production de cette langue.
_UI: dict[str, str] = {}


_NOMS_FR: dict[str, str] = {}        # nom d'une personne dans la langue de la page -> son nom francais (cle des portraits de direction.json)


def _alias_noms(fr, autre) -> None:
    """Fait correspondre les noms de personnes d'une page traduite (ecrits dans la langue de la page) a ceux du francais."""
    if isinstance(fr, dict) and isinstance(autre, dict):
        for cle, valeur in fr.items():
            if cle == "nom" and isinstance(valeur, str) and isinstance(autre.get(cle), str):
                _NOMS_FR[autre[cle]] = valeur
            elif cle in autre:
                _alias_noms(valeur, autre[cle])
    elif isinstance(fr, list) and isinstance(autre, list):
        for x, y in zip(fr, autre):
            _alias_noms(x, y)


_MANQUES: dict[str, set[str]] = {}   # phrases du code sans traduction, par langue (rapport de construction)
# Une phrase francaise a traduire : des lettres latines, et une majuscule ou une espace ou un accent (ni classe CSS, ni adresse).
_PHRASE = re.compile(r"^(?=.*[A-Za-zÀ-ÿ]{2,})(?:[A-ZÀ-Ý]|.*[ à-ÿ’]).*$", re.S)


def _t(value: str) -> str:
    if _LANGUE["code"] == "fr":
        return value
    # Les espaces insecables du code (« Votre\u00a0classe ») valent des espaces dans le dictionnaire.
    cle = value.replace("\u00a0", " ").replace("\u202f", " ")
    traduit = _UI.get(cle)
    if traduit is not None:
        return traduit
    if _PHRASE.search(cle) and not langues_mod.deja_traduit(cle, _LANGUE["code"]) and not cle.startswith(("/", "#", "http", "mailto", "(")) and "__" not in cle and "--" not in cle:
        _MANQUES.setdefault(_LANGUE["code"], set()).add(cle)
    return value


# Guillemets de chaque langue : l'anglais ecrit “ ”, l'espagnol, le portugais et l'arabe « » sans espace.
GUILLEMETS = {"fr": ("« ", " »"), "ar": ("«", "»"), "en": ("“", "”"), "es": ("«", "»"), "pt": ("«", "»")}


def esc(value: object) -> str:
    return html.escape(_t(str(value)), quote=True)


_PETITS = (r"le|la|les|un|une|des|de|du|à|au|aux|en|et|ou|par|pour|sans|son|sa|ses|votre|vos|notre|nos|chaque|dès|"
           r"avec|sur|dans|deux|trois|quatre|cinq|six|qui|que")
# Un petit mot se lie au mot qui le suit (« pour votre enfant » ne se coupe qu'avant « pour »), un nombre a son unite,
# et le nom de l'academie ne se coupe pas. Les titres longs sont dimensionnes pour que ces blocs tiennent.
PETITS_MOTS = re.compile(rf"(?<![\w’'])((?i:{_PETITS})|\d+) (?=\S)")


# En arabe, une particule reste avec le mot qu'elle commande (« عن بُعد », « في فصل »).
PETITS_MOTS_AR = re.compile(r"(?<!\S)(و?(?:في|عن|من|على|إلى|لا|لم|لن|إن|أن|أو|ما|كل|كلّ|بين|مع|بعد|قبل|هل|يا)) (?=\S)")


def titre_html(value: str) -> str:
    """Un titre ne finit pas une ligne sur un article, une preposition ou un nombre : espaces insecables."""
    value = _t(value)
    if _LANGUE["code"] == "ar":
        return esc(PETITS_MOTS_AR.sub(lambda m: m.group(1) + "\u00a0", value))
    lie = PETITS_MOTS.sub(lambda m: m.group(1) + "\u00a0", re.sub(r" ([:;?!])", "\u00a0\\1", value))
    lie = PETITS_MOTS.sub(lambda m: m.group(1) + "\u00a0", lie)
    lie = lie.replace("Rewayah Academy", "Rewayah\u00a0Academy")
    # Un bloc insecable plus long que 18 signes ne tiendrait pas sur un telephone de 320 px : on rend ses premieres
    # espaces, en gardant les liens de la fin (« avec Rewayah Academy » se coupe apres « avec »).
    blocs = []
    for bloc in lie.split(" "):
        while len(bloc) > 18 and "\u00a0" in bloc:
            tete, bloc = bloc.split("\u00a0", 1)
            blocs.append(tete)
        blocs.append(bloc)
    return esc(" ".join(blocs))


def _unique_object(pairs: list[tuple[str, object]]) -> dict[str, object]:
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"Duplicate JSON key: {key}")
        result[key] = value
    return result


def poser_valeurs(tarifs: dict) -> None:
    """Les nombres que la direction regle (une classe, les visites d'un parent), lus une fois dans les tarifs, pour les phrases
    de toutes les langues (langues.VALEURS et VALEURS_LANGUES)."""
    c = tarifs_mod.politique_affichee(tarifs)["classes"]
    regle = tarifs_mod.regle_visites(tarifs)
    langues_mod.poser_valeurs(c["ouvertureMinimum"], c["tailleEnfant"], c["tailleAdulte"], tarifs_mod.offre_individuelle(tarifs),
                              {l: {"visites": visites_mod.clause(regle, l), "visites_article": visites_mod.clause(regle, l, article=True)}
                               for l in langues_mod.NOMS}, programme_mod.valeurs())
    tarifs_mod.CLAUSES_VISITES = tuple(visites_mod.clause(r, "fr") for r in (tarifs_mod.VISITES_DECISION, regle))


poser_valeurs(tarifs_mod.tarifs_depuis_fichier())   # avant toute construction (tests, apercu d'une page) : ceux du depot


def load_content() -> tuple[dict[str, dict], dict]:
    data = langues_mod.remplir(json.loads(CONTENT.read_text(encoding="utf-8"), object_pairs_hook=_unique_object))
    pages = data.get("pages")
    site = data.get("site")
    if not isinstance(pages, dict):
        raise ValueError("pages.json needs a pages object")
    if not isinstance(site, dict) or not isinstance(site.get("contacts"), dict):
        raise ValueError("pages.json needs a site.contacts object")
    expected_contacts = {
        "contact@rewayahacademy.com", "support@rewayahacademy.com",
        "recrutement@rewayahacademy.com", "invoices@rewayahacademy.com",
    }
    if set(site["contacts"].values()) != expected_contacts:
        raise ValueError("Public contacts differ from the four approved aliases")
    social = site.get("social_links")
    if not isinstance(social, list) or {item.get("href") for item in social} != {
        "https://www.facebook.com/share/1CVee2teiN/",
        "https://www.facebook.com/share/1D6H2EYhci/",
        "https://www.instagram.com/rewayahacademy/",
    }:
        raise ValueError("Social destinations differ from the three approved URLs")
    # Directeur, 24/10/2026 : son nom quitte le pied de page (il reste sur sa biographie de fondateur) ; le
    # createur du site signe du nom exact de sa page Facebook.
    if site.get("author_credit") != "Site conçu par Dynamahinyessow.":
        raise ValueError("Site creator credit differs from the approved text")
    missing = REQUIRED - pages.keys()
    if missing:
        raise ValueError(f"Missing required routes: {', '.join(sorted(missing))}")
    titles: set[str] = set()
    for route, page in pages.items():
        if not re.fullmatch(r"/fr(?:/[a-z0-9-]+)*/?", route):
            raise ValueError(f"Invalid route: {route}")
        if not isinstance(page, dict):
            raise ValueError(f"Invalid page: {route}")
        for field in ("title", "description", "h1", "sections", "cta"):
            if not page.get(field):
                raise ValueError(f"Missing {field}: {route}")
        if page["title"] in titles:
            raise ValueError(f"Duplicate SEO title: {page['title']}")
        titles.add(page["title"])
        if not isinstance(page["sections"], list):
            raise ValueError(f"sections must be a list: {route}")
        for section in page["sections"]:
            if not isinstance(section, dict) or not section.get("title"):
                raise ValueError(f"Section without title: {route}")
        if route.startswith("/fr/articles/"):
            # Un article est date : le balisage et le plan du site disent quand il a ete publie (jamais une date inventee).
            if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", str(page.get("date", ""))):
                raise ValueError(f"Article without a publication date (AAAA-MM-JJ): {route}")
            date.fromisoformat(page["date"])
            auteur = page.get("auteur") or {}
            # Une personne signe avec son role ; un article de l'academie est signe de son nom, sans role (pilote, 25/12/2026).
            attendus = ("nom", "href") if auteur.get("nom") == ACADEMIE else ("nom", "role", "href")
            if set(auteur) != set(attendus) or not all(isinstance(auteur[c], str) and auteur[c] for c in attendus):
                raise ValueError(f"Article without its author (nom, role, href): {route}")
            validate_link(auteur["href"], pages)
        validate_link(page["cta"]["href"], pages)
        for section in page["sections"]:
            for link in section.get("links", []):
                validate_link(link["href"], pages)
            valider_citations_arabes(route, section)
    return pages, site


ARABE = re.compile(r"[\u0600-\u06FF\u0750-\u077F\u0870-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]")
LATIN = re.compile(r"[A-Za-z\u00C0-\u024F]")


def valider_citations_arabes(route: str, section: dict) -> None:
    """Un bloc arabe n'existe que dans un article, apres un paragraphe qui existe, avec sa legende en francais ; son texte
    est de l'arabe et rien d'autre (une lettre latine y signalerait un collage rate)."""
    blocs = section.get("citations_arabes", [])
    if blocs and not route.startswith("/fr/articles/"):
        raise ValueError(f"Arabic citation outside an article: {route}")
    for bloc in blocs:
        if bloc.get("genre") not in GENRES_CITATION or not isinstance(bloc.get("apres"), int):
            raise ValueError(f"Arabic citation without genre or position: {route}#{section.get('id')}")
        if not 0 <= bloc["apres"] < len(section.get("paragraphs", [])):
            raise ValueError(f"Arabic citation after a missing paragraph: {route}#{section.get('id')}")
        textes = [v["texte"] for v in bloc.get("versets", [])] if bloc["genre"] == "coran" else [bloc.get("texte", "")]
        if bloc["genre"] == "coran" and not all(re.fullmatch(r"\d{1,3}:\d{1,3}", v.get("cle", "")) for v in bloc.get("versets", [])):
            raise ValueError(f"Quran citation without verse keys: {route}#{section.get('id')}")
        if not textes or any(not ARABE.search(t) or LATIN.search(t) for t in textes):
            raise ValueError(f"Arabic citation that is not Arabic text: {route}#{section.get('id')}")
        if not bloc.get("legende") or ARABE.search(bloc["legende"]):
            raise ValueError(f"Arabic citation without a French caption: {route}#{section.get('id')}")


def load_direction(pages: dict[str, dict]) -> tuple[dict, dict]:
    """Direction artistique et images : chaque image citee existe, chaque route est connue."""
    direction = langues_mod.remplir(json.loads(DIRECTION.read_text(encoding="utf-8"), object_pairs_hook=_unique_object))
    images = json.loads(IMAGES.read_text(encoding="utf-8"), object_pairs_hook=_unique_object)
    connues = images["images"]
    for ident, image in connues.items():
        if not re.fullmatch(r"[a-z][a-z0-9-]*", ident):
            raise ValueError(f"Invalid image id: {ident}")
        for champ in ("largeur", "hauteur", "alt", "photo"):
            if not image.get(champ):
                raise ValueError(f"Image {ident} needs {champ}")
    fichiers = [f for ident in connues for f in fichiers_photo(images, ident)] + [
        f for nom in images["captures"] for langue in LANGUES_APPLICATION for f in fichiers_capture(images, nom, langue)]
    for fichier in fichiers:
        if not (ROOT / "assets" / fichier).is_file():
            raise ValueError(f"Missing picture file: {fichier}")
    for nom, app in images["captures"].items():
        if not app.get("alt") or set(app.get("tailles", {})) != set(LANGUES_APPLICATION):
            raise ValueError(f"Capture {nom} needs its alt and its size in {LANGUES_APPLICATION}")
    # Une image du site montre toujours un vrai ecran de l'application, et rien d'autre (cadres.py) : c'est l'ecran qui se decrit.
    for ident, compositions in cadres_mod.SCENES.items():
        connues[ident] = {"cadre": True, "largeur": compositions["large"]["largeur"], "hauteur": compositions["large"]["hauteur"]}
        fautes = cadres_mod.controler(ident)
        if fautes:
            raise ValueError(f"Picture {ident}: {' ; '.join(fautes)}")
    if direction.get("ambiance", "clair") not in ("clair", "violet"):
        raise ValueError("direction.json: ambiance must be clair or violet")
    if direction.get("teinte", "violet") not in ("violet", "jour"):
        raise ValueError("direction.json: teinte must be violet or jour")
    if direction.get("teinte", "violet") == "jour" and direction.get("ambiance", "clair") != "violet":
        raise ValueError("direction.json: teinte jour only applies to the violet ambiance")
    if not isinstance(direction.get("dessins", False), bool):
        raise ValueError("direction.json: dessins must be true or false")
    if direction.get("demande_individuel") not in DEMANDES_INDIVIDUEL:
        raise ValueError(f"direction.json: demande_individuel must be one of {sorted(DEMANDES_INDIVIDUEL)}")
    _DEMANDE_INDIVIDUEL["v"] = direction["demande_individuel"]
    for route, reglage in direction["pages"].items():
        if route not in pages:
            raise ValueError(f"direction.json names an unknown route: {route}")
        for ident in (reglage.get("figures") or {}).values():
            if ident not in connues:
                raise ValueError(f"direction.json names an unknown picture: {ident}")
        for valeur in (reglage.get("portraits") or {}).values():
            # une section a un portrait (le mot) ou un portrait par personne, par son nom (les fondateurs)
            for ident in (valeur.values() if isinstance(valeur, dict) else [valeur]):
                if ident not in connues or not (connues[ident].get("photo") or {}).get("legende"):
                    raise ValueError(f"direction.json: portrait {ident} must be a photo with its legende in images.json")
        for cle in ("image", "bande"):
            valeur = (reglage.get(cle) or {}).get("image") if isinstance(reglage.get(cle), dict) else reglage.get(cle)
            if valeur and valeur not in connues:
                raise ValueError(f"direction.json names an unknown picture: {valeur}")
        image_fin = (reglage.get("fin") or {}).get("image")
        if image_fin and image_fin not in connues:
            raise ValueError(f"direction.json names an unknown picture: {image_fin}")
        if (reglage.get("fin") or {}).get("forme", "") not in ("", "centre", "sombre", "prix", "image", "note"):
            raise ValueError(f"direction.json: {route} fin.forme must be centre, sombre, prix, image or note")
        note = (reglage.get("fin") or {}).get("note")
        if ((reglage.get("fin") or {}).get("forme") == "note") != bool(note) or (
                note and note not in {s["id"] for s in pages[route]["sections"]}):
            raise ValueError(f"direction.json: {route} fin.note names one section of the page, with fin.forme note")
        if (reglage.get("fin") or {}).get("forme") == "image" and not image_fin:
            raise ValueError(f"direction.json: {route} fin.forme image needs fin.image")
        schema = (reglage.get("bande") or {}).get("schema")
        if schema is not None:
            if set(schema) != {"description", "centre", "choix", "etapes"} or len(schema["etapes"]) != 4 or any(
                    set(e) != {"titre", "texte"} for e in schema["etapes"]):
                raise ValueError(f"direction.json: {route} band schema needs description, centre, choix and four etapes")
    return direction, images


# L'application existe en francais, en arabe et en anglais : une page espagnole ou portugaise montre l'ecran anglais, et le dit.
LANGUES_APPLICATION = ("fr", "ar", "en")


def fichiers_photo(images: dict, ident: str) -> list[str]:
    """Les fichiers publies d'une photo de personne, a chaque largeur."""
    return [f"scene-{ident}-{largeur}.webp" for largeur in image_largeurs(images, ident)]


def fichiers_capture(images: dict, nom: str, langue: str) -> list[str]:
    """Les fichiers publies d'une capture de l'application, a chaque largeur."""
    return [f"app-{nom}-{langue}-{largeur}.webp" for largeur in images["captures"][nom]["largeurs"]]


def image_largeurs(images: dict, ident: str) -> list[int]:
    """Les largeurs exportees : celles de la liste sous la largeur native, puis la plus grande possible."""
    largeur = images["images"][ident]["largeur"]
    largeurs = [w for w in images["largeurs"] if w < largeur]
    plus_grande = min(largeur, images["largeurs"][-1])
    return largeurs if plus_grande in largeurs else largeurs + [plus_grande]


def validate_link(href: str, pages: dict) -> None:
    if href.startswith("/fr/") and href != verifier_mod.ROUTE and href.split("#", 1)[0] not in pages:
        raise ValueError(f"Unknown internal route: {href}")
    if href.startswith("/") and not href.startswith("/fr/") and href not in APP_LINKS:
        raise ValueError(f"Unknown application route: {href}")
    if not href.startswith(("/", "https://", "mailto:", "#")):
        raise ValueError(f"Unsafe link: {href}")


def anchor(label: str, href: str, css: str = "", current: bool = False) -> str:
    class_attr = f' class="{esc(css)}"' if css else ""
    current_attr = ' aria-current="page"' if current else ""
    return f'<a{class_attr} href="{esc(href)}"{current_attr}>{esc(label)}</a>'


def bouton(label: str, href: str, niveau: str = "plein") -> str:
    """Un seul dessin de bouton sur tout le site : la pilule. Plein, ou contour."""
    css = "cta" if niveau == "plein" else "cta cta--secondary"
    return anchor(label, href, css)


def lien_fleche(label: str, href: str) -> str:
    # La fleche reste collee au dernier mot : un libelle coupe sur deux lignes ne la renvoie pas au bord droit.
    # Une adresse e-mail garde le droit de se couper : sa fleche reste a cote du libelle.
    label = _t(label)   # le libelle entier est traduit avant d'etre coupe en « debut + dernier mot »
    fleche = ('<svg aria-hidden="true" viewBox="0 0 24 24" width="20" height="20"><path d="M5 12h13m-5-6 6 6-6 6" '
              'fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>')
    tete, espace, dernier = label.rpartition(" ")
    if "@" in dernier or len(dernier) > 18:
        # Sur un petit telephone, une adresse longue se coupe apres son arobase, jamais au milieu de « .com ».
        return f'<a class="lien-fleche" href="{esc(href)}"><span>{esc(label).replace("@", "@<wbr>")}</span>{fleche}</a>'
    # Un petit mot avant la fin reste avec elle (« des cours », « des enfants »).
    if espace and re.fullmatch(rf"(?i:{_PETITS_TEXTE})", tete.rsplit(" ", 1)[-1]):
        espace = "\u00a0"
    return (f'<a class="lien-fleche" href="{esc(href)}"><span>{esc(tete)}{espace}'
            f'<span class="lien-fleche__fin">{esc(dernier)}{fleche}</span></span></a>')


# --- Images ------------------------------------------------------------------

# La premiere image de la page porte la mention, et elle seule ; remis a zero par render_page.
_PAGE = {"mention": ""}
MENTION_CAPTURES = "L’application, avec des données de démonstration."


@functools.lru_cache(maxsize=None)
def empreinte(*noms: str) -> str:
    """Dix signes tires du contenu de ces fichiers de site-public/assets."""
    return hashlib.sha256(b"".join((ROOT / "assets" / nom).read_bytes() for nom in noms)).hexdigest()[:10]


def adresse_image(nom: str) -> str:
    """L'adresse d'un ecran ou d'une photo : elle change avec le contenu, et seulement avec lui. Un navigateur garde une image un jour
    et peut la montrer encore une semaine : sous la meme adresse, un ecran refait restait l'ancien chez qui etait deja venu."""
    return f"{ASSETS}/{nom}?v={empreinte(nom)}"


def film(nom: str, langue: str, tour: int = 0) -> str:
    """Le film d'un ecran, tourne dans la vraie application (directeur, 24/12/2026 : « ces ecrans pourraient etre animes »), s'il existe :
    son adresse sans extension, les mots de son bouton, et son tour quand l'image a plusieurs ecrans (motion.js, « Les films »)."""
    fichiers = [f"film-{nom}-{langue}.{ext}" for ext in ("webm", "mp4")]
    if not all((ROOT / "assets" / f).is_file() for f in fichiers):
        return ""
    return (f' data-film="{ASSETS}/film-{nom}-{langue}" data-arreter="{esc(_t("Arrêter l’animation"))}" '
            f'data-relancer="{esc(_t("Relancer l’animation"))}" data-version="{empreinte(*fichiers)}"' + (f' data-tour="{tour}"' if tour else ""))


VIDE = "data:image/gif;base64,R0lGODlhAQABAAAAACH5BAEKAAEALAAAAAABAAEAAAICTAEAOw=="   # une image d'un point : rien a telecharger


def capture(images: dict, c: dict, cadre, prioritaire: bool, telephone: bool, double: bool = False) -> str:
    """Un vrai ecran de l'application, dans le cadre trace pour lui : jamais un ecran invente."""
    # Premier ecran : charge sans attendre, mais jamais avant les polices (au telephone, c'est le texte qui se lit d'abord).
    app = images["captures"][c["nom"]]
    fichiers = fichiers_capture(images, c["nom"], cadre.langue)
    largeur, hauteur = app["tailles"][cadre.langue]
    srcset = ", ".join(f"{adresse_image(f)} {w}w" for f, w in zip(fichiers, app["largeurs"]))
    part = c["l"] / cadre.largeur
    # La largeur affichee : une arche de 560 px au plus, une image large jusqu'a la page entiere.
    tailles = f"{round(part * 92)}vw" if telephone else f"(max-width: 839px) {round(part * 92)}vw, {round(part * (1200 if cadre.largeur >= 1200 else 640))}px"
    place = ";".join(f"{cle}:{round(100 * v, 3):g}%" for cle, v in (
        ("left", c["x"] / cadre.largeur), ("top", c["y"] / cadre.hauteur), ("width", part), ("height", c["h"] / cadre.hauteur)))
    if c["rayon"]:
        x, y = f"{100 * c['rayon'] / c['l']:.2f}%", f"{100 * c['rayon'] / c['h']:.2f}%"
        place += f";border-radius:{x} {x} 0 0 / {y} {y} 0 0" if c["coupe"] else f";border-radius:{x} / {y}"
    image = (f'<img src="{adresse_image(fichiers[-1])}" srcset="{srcset}" sizes="{tailles}" width="{largeur}" height="{hauteur}" '
             f'alt="{esc(app["alt"])}" decoding="async" {'fetchpriority="auto"' if prioritaire else 'loading="lazy"'}>')
    if prioritaire and double:
        # Deux compositions en haut de page : chacune ne demande son image que la ou elle se voit, et tout de suite. Avant le 25/12/2026, un
        # telephone telechargeait aussi celles de l'ordinateur (46 Ko pour rien sur Familles), et la sienne en dernier.
        image = f'<picture><source media="{"(min-width: 600px)" if telephone else "(max-width: 599px)"}" srcset="{VIDE}">{image}</picture>'
    return (f'<span class="ecran__capture{" ecran__capture--ile" if c["ile"] else ""}" style="{place}"{film(c["nom"], cadre.langue, c["tour"])}>'
            f'{image}</span>')


def scene(images: dict, ident: str, css: str = "", prioritaire: bool = False, attributs: str = "") -> str:
    """Un ou deux ecrans de l'application sur leur arche (cadres.py), dans la langue de la page. Quand la composition d'un
    ordinateur serait illisible au telephone, l'image en a une seconde : la feuille de style n'en montre qu'une."""
    langue = _LANGUE["code"] if _LANGUE["code"] in LANGUES_APPLICATION else "en"
    miroir = langues_mod.DIRECTION[_LANGUE["code"]] == "rtl"
    compositions = cadres_mod.SCENES[ident]
    cadres = ""
    for ecran in compositions:
        cadre = cadres_mod.dessiner(ident, langue, miroir, ecran)
        telephone = ecran == "tel"
        captures = "".join(capture(images, c, cadre, prioritaire, telephone, "tel" in compositions) for c in cadre.captures)
        classe = " scene__cadre--tel" if telephone else " scene__cadre--large" if "tel" in compositions else ""
        cadres += f'<span class="scene__cadre{classe}">{cadre.svg()}{captures}</span>'
    mention = ""
    if _PAGE["mention"] in ("", ident):
        _PAGE["mention"] = ident
        mention = f'<figcaption class="ecran__mention">{esc(MENTION_CAPTURES)}</figcaption>'
    return f'<figure class="scene ecran ecran--{ident}{" " + esc(css) if css else ""}"{attributs}>{cadres}{mention}</figure>'


def teinte_jour(direction: dict) -> bool:
    """Teinte « jour » (directeur, 04/11/2026) : la mise en page de l'ambiance violette sur le fond clair de l'application ;
    le violet ne reste que sur les actions principales et ce qui compte le plus."""
    return direction.get("ambiance", "clair") == "violet" and direction.get("teinte", "violet") == "jour"


def logo_entete(ambiance: str = "clair", jour: bool = False) -> str:
    """En-tete : logo horizontal (violet sur clair, blanc sur sombre ou sur le violet), symbole seul sur telephone."""
    h, hw, hh = LOGO["horizontal"]
    hb = LOGO["horizontal-blanc"][0]
    s, sw, sh = LOGO["symbole"]
    sb = LOGO["symbole-blanc"][0]
    if jour:
        # Teinte jour : toujours clair (color-scheme light), donc toujours le logo violet officiel.
        return ('<picture>'
                f'<source media="(max-width: 599px)" srcset="{ASSETS}/{s}" width="{sw}" height="{sh}">'
                f'<img src="{ASSETS}/{h}" width="{hw}" height="{hh}" alt=""></picture>')
    if ambiance == "violet":
        return ('<picture>'
                f'<source media="(max-width: 599px)" srcset="{ASSETS}/{sb}" width="{sw}" height="{sh}">'
                f'<img src="{ASSETS}/{hb}" width="{hw}" height="{hh}" alt=""></picture>')
    return ('<picture>'
            f'<source media="(max-width: 599px) and (prefers-color-scheme: dark)" srcset="{ASSETS}/{sb}" width="{sw}" height="{sh}">'
            f'<source media="(max-width: 599px)" srcset="{ASSETS}/{s}" width="{sw}" height="{sh}">'
            f'<source media="(prefers-color-scheme: dark)" srcset="{ASSETS}/{hb}">'
            f'<img src="{ASSETS}/{h}" width="{hw}" height="{hh}" alt=""></picture>')


# --- Sections generiques --------------------------------------------------------

NOMS_A_TRAIT = re.compile(r"(?<![\w’'])((?:[dl][’'])?A[lnrsz]-[A-ZÀ-Ý][\wÀ-ÿ’']*)")


# Texte courant : seuls les mots d'une ou deux lettres se lient au mot suivant (avec les nombres a leur unite).
# Lier davantage laisse des blocs trop longs et un bord droit tres irregulier dans les colonnes etroites.
_PETITS_TEXTE = r"le|la|de|du|à|au|en|et|ou|un|ne|ce|se|sa|il|on|y|a"
PETITS_MOTS_TEXTE = re.compile(rf"(?<![\w’'])((?i:{_PETITS_TEXTE})|\d+(?:,\d+)?) (?=\S)")


# Derniere passe typographique, sur la page entiere (05/11/2026, avant la mise en production) : certains textes ne passent
# ni par titre_html ni par texte_html (blocs generes, legendes, lignes de tarifs, citations). Dans le texte visible
# seulement (ni balise, ni attribut, ni script, ni style, ni texte arabe), une espace ordinaire avant : ; ? ! » ou apres «
# devient insecable : le signe ne commence jamais une ligne, et le guillemet ne se separe pas de son mot.
# Une duree reste entiere : « 1 h 30 » ne finit pas une ligne sur « 1 h ».
_DUREE = re.compile(r"(?<!\d)(\d{1,2})[ \u00a0]h[ \u00a0](\d{2})(?!\d)")
# « de 4 à 5 élèves » ne se coupe entre les deux nombres dans aucune langue (« class of 4 to 5 », « من 4 إلى 5 »).
_FOURCHETTE = re.compile(r"(?<=\d) (à|to|a|aos|إلى) (?=\d)")
# Dans une phrase arabe, une version (« 2026-12-v1 ») ou une adresse (« 71-75 Shelton Street ») s'affichait a l'envers : le
# nombre passait apres les lettres latines. Deux signes invisibles (U+2066, U+2069) gardent le groupe de gauche a droite.
_GROUPE_LATIN = re.compile(r"\d{4}-\d{2}-v\d+|(?<![\w-])\d+(?:[-–]\d+)?[ \u00a0][A-Z][A-Za-z]+(?:,?[ \u00a0][A-Za-z0-9]+)*")
# Un mot court ne se coupe pas a son trait d'union (« peut-il », « rendez-vous », « vous-même », « e-mail », « é-lhe ») : un
# caractere invisible (U+2060, « word joiner ») suit le trait. Pas une balise : dans un bouton ou une ligne en flex, elle
# separait le mot du reste (« Inscreva-sejá »). Pose apres la traduction : le dictionnaire cherche encore la phrase telle quelle.
_MOT_A_TRAIT = re.compile(r"(?<![\w’'@./&;-])((?:\w{1,2}[’'])?[^\W\d_]+(?:-[^\W\d_]+)+(?:[’'‘][^\W\d_]+)?)(?![\w@/’'‘-]|\.\w)")
# Une balise fermante se lit comme dans un navigateur, « </SCRIPT > » compris.
_JETONS_HTML = re.compile(r"(<script\b.*?</script\b[^>]*>|<style\b.*?</style\b[^>]*>|<pre\b.*?</pre\b[^>]*>"
                          r"|<textarea\b.*?</textarea\b[^>]*>|<!--.*?--!?>|<[^>]+>)", re.S | re.I)
_VIDES = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr"}


def typographie_finale(page_html: str) -> str:
    morceaux = _JETONS_HTML.split(page_html)
    pile: list[tuple[str, bool]] = []
    for i, morceau in enumerate(morceaux):
        if i % 2:  # une balise, ou un bloc protege
            m = re.match(r"<(/?)([a-zA-Z][\w:-]*)", morceau)
            if not m or morceau.endswith("/>"):
                continue
            nom = m.group(2).lower()
            if m.group(1):
                for k in range(len(pile) - 1, -1, -1):
                    if pile[k][0] == nom:
                        del pile[k:]
                        break
            elif nom not in _VIDES and not re.match(r"<(script|style|pre|textarea)\b", morceau, re.I):
                pile.append((nom, bool(re.search(r'\blang="ar', morceau))))
            continue
        if not morceau.strip():
            continue
        morceau = morceaux[i] = _FOURCHETTE.sub("\u00a0\\1\u00a0", morceau)
        if any(arabe for _, arabe in pile):
            if pile[-1][0] not in ("title", "option"):
                morceaux[i] = _GROUPE_LATIN.sub("\u2066\\g<0>\u2069", morceau)
            continue
        morceau = re.sub(r"(\d) %", "\\1\u00a0%", _DUREE.sub("\\1\u00a0h\u00a0\\2", morceau))
        morceaux[i] = re.sub(r"« ", "« ", re.sub(r" ([:;?!»])", " \\1", morceau))
        if not pile or pile[-1][0] not in ("title", "option"):
            morceaux[i] = _MOT_A_TRAIT.sub(lambda m: m.group(1).replace("-", "-\u2060") if len(m.group(1)) <= 14 else m.group(1), morceaux[i])
    return "".join(morceaux)


def texte_html(value: str) -> str:
    """Texte courant : espace insecable avant les deux-points, le point-virgule et les points d'interrogation et
    d'exclamation ; un petit mot se lie au mot qui le suit et un nombre a son unite (« de 3 à 5 élèves ») ; le
    dernier mot ne reste pas seul sur sa ligne ; un nom comme Az-Zalzalah ne se coupe pas a son trait d'union."""
    value = _t(value)
    fin = re.sub(r" ([:;?!])", "\u00a0\\1", value)
    # « n° 1829 a » (numero d'un hadith) ne se coupe ni apres « n° », ni avant la lettre qui suit le numero.
    fin = re.sub(r"(?<!\w)n° (\d+)(?: ([a-z])(?!\w))?",
                 lambda m: "n°\u00a0" + m.group(1) + (f"\u00a0{m.group(2)}" if m.group(2) else ""), fin)
    fin = PETITS_MOTS_TEXTE.sub(lambda m: m.group(1) + "\u00a0", fin)
    # Une adresse e-mail garde sa place a la ligne : elle ne se colle pas au mot qui la precede.
    fin = re.sub(r"\u00a0(?=\S*@)", " ", fin)
    tete, espace, dernier = fin.rpartition(" ")
    precedent = tete.rsplit(" ", 1)[-1]
    # Le dernier mot rejoint le mot qui le precede si l'ensemble reste tres court (« ne convient pas. ») : au-dela,
    # le bloc laisse une ligne courte au-dessus (mesure du 21/10 : 14 signes au plus, lignes courtes 6 a 15 %).
    if (espace and len(dernier) <= 12 and "@" not in dernier and "@" not in precedent and len(tete.split()) >= 3
            and len(precedent) + 1 + len(dernier) <= 14):
        fin = f"{tete}\u00a0{dernier}"
    # Un bloc insecable de plus de 24 signes laisse une ligne courte avant lui : on rend ses premieres espaces.
    blocs = []
    for bloc in fin.split(" "):
        while len(bloc) > 24 and "\u00a0" in bloc:
            debut, bloc = bloc.split("\u00a0", 1)
            blocs.append(debut)
        blocs.append(bloc)
    fin = " ".join(blocs)
    return NOMS_A_TRAIT.sub(r'<span class="insecable">\1</span>', esc(fin))


# Anti-spam (directeur, 23/10/2026) : aucune adresse n'est ecrite telle quelle dans une page, ou un robot
# collecteur la lirait. site.js recompose le lien et l'arobase ; sans script, la feuille dessine l'arobase et
# l'adresse reste lisible a l'ecran. L'adresse va a la ligne d'un bloc ; trop longue pour un telephone, elle se coupe apres
# son arobase, jamais au milieu de « .com ».
COURRIEL = re.compile(r"([A-Za-z0-9._%+-]+)@((?:<wbr>)?)([A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)([.,;:](?=[\s<]))?")
MAILTO = re.compile(r' href="mailto:([^"@]+)@([^"?]+)((?:\?[^"]*)?)"')


def masquer_courriels(page: str) -> str:
    def lien(m: re.Match) -> str:
        return f' data-u="{m.group(1)}" data-d="{m.group(2)}"' + (f' data-q="{m.group(3)}"' if m.group(3) else "")

    def adresse(m: re.Match) -> str:
        # Le point qui la suit reste avec elle : il ne passe pas seul a la ligne. En arabe, il se pose a sa gauche.
        texte = f'{m.group(1)}<span class="arobase"></span>{m.group(2)}{m.group(3)}'
        texte = f'<bdi dir="ltr">{texte}</bdi>' if _LANGUE["code"] == "ar" else texte
        return f'<span class="adresse">{texte}{m.group(4) or ""}</span>'
    return COURRIEL.sub(adresse, MAILTO.sub(lien, page))


def texte_riche(value: str) -> str:
    """texte_html, plus la mise en valeur « **debut de point.** » (balise strong), pour les listes que l'on parcourt vite
    (les articles). Une paire non fermee est une erreur de contenu : le build s'arrete plutot que d'afficher des asterisques."""
    if value.count("**") % 2:
        raise ValueError(f"Mise en valeur ** non fermee : {value[:60]}")
    return re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", texte_html(value), flags=re.S)


# Les articles publies, du plus recent au plus ancien : remplie par build() avant le rendu, lue par la section
# generee « articles » du hub (/fr/articles). Un nouvel article y entre seul, sans retouche du hub.
_ARTICLES: list[tuple[str, dict]] = []
# Parution programmee (directeur, 03/11/2026 : « une publication automatique separee par 2 jours minimum ») : la date d'un
# article est celui de sa parution. La construction de production ne publie pas un article date apres le jour de la
# construction (ni sa page, ni sa carte, ni sa place dans le plan du site, ni les liens qui y menent) ; un apercu le montre,
# marque « à paraître », pour la relecture. Remplie par build().
_A_PARAITRE: set[str] = set()
# Pour la liste du hub : l'illustration de chaque article (direction.json) et le catalogue des images. Remplis par build().


def article_a_paraitre(route: str, page: dict, jour: date) -> bool:
    return route.startswith("/fr/articles/") and date.fromisoformat(page["date"]) > jour


def sans_articles_a_paraitre(pages: dict[str, dict], retires: set[str]) -> dict[str, dict]:
    """Les pages publiees ce jour-la : les articles a paraitre retires, et chaque lien qui y menait avec eux."""
    publiees = {}
    for route, page in pages.items():
        if route in retires:
            continue
        if any(l["href"] in retires for s in page["sections"] for l in s.get("links", [])):
            page = {**page, "sections": [{**s, "links": [l for l in s["links"] if l["href"] not in retires]}
                                         if s.get("links") else s for s in page["sections"]]}
        publiees[route] = page
    return publiees


def date_de_parution(route: str, page: dict) -> str:
    quand = esc(avis_mod.fmt_date(page["date"]))
    # Aucune note de publication sur le site, aperçu compris (directeur, 05/11) : un article pas encore paru ne porte que sa date.
    return quand if route in _A_PARAITRE else f"{_t('Publié le')} {quand}"


def duree_de_lecture(page: dict) -> str:
    """« 5 min » ; en arabe, le nom suit le nombre (3 a 10 : pluriel, sinon singulier)."""
    n = temps_de_lecture(page)
    if _LANGUE["code"] == "ar":
        return f"{n}\u00a0" + ("دقائق" if 3 <= n <= 10 else "دقيقة")
    return f"{n}\u00a0{_t('min')}"


def temps_de_lecture(page: dict) -> int:
    """Minutes de lecture, a 200 mots par minute (lecture attentive d'un texte qui cite des sources)."""
    morceaux = [page.get("intro", "")] + [t for s in page["sections"]
                                          for t in [s["title"], *s.get("paragraphs", []), *s.get("points", [])]]
    mots = len(re.findall(r"\w+", " ".join(morceaux)))
    return max(1, -(-mots // 200))


ACADEMIE = "Rewayah Academy"


def signature_article(page: dict, route: str = "") -> str:
    """Sous le titre d'un article : qui l'a ecrit (lien vers sa presentation), quand, et combien de temps il demande."""
    auteur = page.get("auteur")
    if not auteur:
        return ""
    qui, role = ("Par", f', {esc(auteur["role"])}') if auteur.get("role") else ("Un article de", "")
    return (f'<p class="article-signature"><span>{qui} <a href="{esc(auteur["href"])}">{esc(auteur["nom"])}</a>{role}</span>'
            f'<span class="article-signature__meta"><time datetime="{esc(page["date"])}">{date_de_parution(route, page)}</time>'
            f' · {_t("Lecture :")} {duree_de_lecture(page)}</span></p>')


FLECHE_CARTE = ('<svg viewBox="0 0 24 24" width="20" height="20"><path d="M5 12h13m-5-6 6 6-6 6" fill="none" '
                'stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>')


def liste_articles() -> str:
    """Directeur, 03/11/2026 : « trop moches, couleurs et formes uniformes ». Le plus recent a la une, en grand, sur un fond clair ;
    les suivants en cartes dont la surface et la forme changent d'une carte a l'autre (verre, violet profond, arche). Toute la carte est le lien (le titre s'etire sur elle) ; le bouton « Lire l'article » dit ou aller."""
    if not _ARTICLES:
        return "<p>Aucun article n’est encore publié.</p>"
    cartes = []
    for rang, (route, page) in enumerate(_ARTICLES):
        une = rang == 0
        quand = date_de_parution(route, page) if route in _A_PARAITRE else esc(avis_mod.fmt_date(page["date"]))
        surtitre = '<p class="article-carte__surtitre">Le plus récent</p>' if une else ""
        cartes.append(
            f'<li class="article-carte{" article-carte--une" if une else ""}"><div class="article-carte__texte">{surtitre}'
            f'<h3><a href="{esc(route)}">{titre_html(page["h1"])}</a></h3>'
            f'<p>{texte_html(page["description"])}</p>'
            f'<p class="article-carte__meta">{esc(page["auteur"]["nom"])} · {quand} · {duree_de_lecture(page)}</p>'
            f'<span class="article-carte__lire" aria-hidden="true">Lire l’article{FLECHE_CARTE}</span></div></li>')
    return f'<ul class="articles-liste" data-revele-enfants>{"".join(cartes)}</ul>'


# Citations en arabe des articles (directeur, 03/11/2026 : « là on a besoin de l'arabe, donc il le faut », exception datee
# au registre M-29, qui garde l'arabe hors des pages francaises partout ailleurs). Le Coran s'ecrit dans le texte du Complexe
# du Roi Fahd (KFGQPC UthmanicHafs v3.0, celui du Mushaf de l'application), un hadith dans Uthman Taha Naskh du meme
# editeur ; chacun suit, en bloc, le paragraphe qui le cite en francais.
CHIFFRES_ARABES = "٠١٢٣٤٥٦٧٨٩"
GENRES_CITATION = ("coran", "hadith", "texte")  # texte : un ouvrage savant cite en arabe (al-Ghazali, Ihya)


def chiffres_arabes(nombre: int) -> str:
    return "".join(CHIFFRES_ARABES[int(c)] for c in str(nombre))


def citation_arabe(bloc: dict) -> str:
    if bloc["genre"] == "coran":
        # La rosace du numero, comme dans le Mushaf de l'application (RosaceVerset) : un repere, muet pour un lecteur d'ecran.
        texte = " ".join(f'{esc(v["texte"])} <span class="rosace" aria-hidden="true">'
                         f'{chiffres_arabes(int(v["cle"].split(":")[1]))}</span>' for v in bloc["versets"])
    else:
        texte = esc(bloc["texte"])
    return (f'<figure class="citation-arabe citation-arabe--{bloc["genre"]}"><blockquote lang="ar" dir="rtl"><p>{texte}</p>'
            f'</blockquote><figcaption>{texte_html(bloc["legende"])}</figcaption></figure>')


def paragraphes(section: dict) -> str:
    blocs: dict[int, list[dict]] = {}
    for bloc in section.get("citations_arabes", []):
        blocs.setdefault(bloc["apres"], []).append(bloc)
    return "".join(f"<p>{texte_riche(p)}</p>" + "".join(citation_arabe(b) for b in blocs.get(i, []))
                   for i, p in enumerate(section.get("paragraphs", [])))


def points_liste(section: dict) -> str:
    points = section.get("points", [])
    if not points:
        return ""
    return ('<ul class="points">' + "".join(
        f'<li><span class="puce" aria-hidden="true"></span><span>{texte_riche(p)}</span></li>' for p in points) + "</ul>")


def liens_section(section: dict) -> str:
    liens = section.get("links", [])
    if not liens:
        return ""
    return '<div class="section-links">' + "".join(lien_fleche(l["label"], l["href"]) for l in liens) + "</div>"


def sans_numero(titre: str) -> str:
    """L'ordre se dit par la mise en page (liste ordonnee), pas par un « 1. » dans le titre."""
    return re.sub(r"^\d+\.\s*", "", titre)


def corps_genere(section: dict, sid: str, tarifs: dict | None, today: date | None, avis: dict | None) -> str:
    if section.get("generated", "").startswith("avis-"):
        if avis is None:
            raise ValueError(f"Section generated without avis: {sid}")
        return avis_mod.rendre_avis_section(section["generated"][len("avis-"):], avis)
    if section.get("generated") == "articles":
        return liste_articles()
    if section.get("generated") == "durees":
        return programme_mod.rendre_durees(esc, tarifs_mod.lie)
    if section.get("generated") == "etapes":
        formules = tarifs_mod.formules_editoriales()
        return programme_mod.rendre_etapes(esc, tarifs_mod.lie, (formules["enfant"]["duree_minutes"], formules["adulte"]["duree_minutes"]),
                                           _LANGUE["code"])
    if section.get("generated") == "phrase-durees":
        return f"<p>{texte_html(programme_mod.phrase_durees())}</p><p>{texte_html(programme_mod.PRUDENCE)}</p>"
    if section.get("generated"):
        if tarifs is None:
            raise ValueError(f"Section generated without tarifs: {sid}")
        rendu = tarifs_mod.rendre_tarifs_section(section["generated"], tarifs, today or date.today())
        if section["generated"] == "fiche-adulte":
            return rendu + carte_individuel(tarifs, publics=("Adulte",))
        return rendu + (carte_individuel(tarifs) if section["generated"] == "fiches-eleves" else "")
    return ""


def render_section(section: dict, number: int, tarifs: dict | None = None, today: date | None = None,
                   avis: dict | None = None, gabarit: str = "editorial", figure: str = "",
                   cote_figure: str = "droite") -> str:
    sid = section.get("id") or f"section-{number}"
    if not re.fullmatch(r"[a-z][a-z0-9-]*", sid):
        raise ValueError(f"Invalid section id: {sid}")
    titre = sans_numero(section["title"])
    genere = corps_genere(section, sid, tarifs, today, avis)
    corps = f'{paragraphes(section)}{genere}{points_liste(section)}{liens_section(section)}'
    if section.get("generated") == "articles":
        return (f'<section class="section section--articles" id="{esc(sid)}" aria-labelledby="heading-{number}">'
                f'<div class="articles__tete" data-revele-enfants><h2 id="heading-{number}">{titre_html(titre)}</h2>{paragraphes(section)}</div>'
                f'{genere}{liens_section(section)}</section>')
    if gabarit == "question":
        ouvert = " open" if number == 1 else ""
        return (f'<details class="tuile" name="aide" id="{esc(sid)}"{ouvert}><summary><h2 id="heading-{number}">'
                f'{titre_html(titre)}</h2><span class="tuile__signe" aria-hidden="true"></span></summary>'
                f'<div class="tuile__corps">{corps}</div></details>')
    if gabarit == "lecture":
        return (f'<section class="lecture__section" id="{esc(sid)}" aria-labelledby="heading-{number}" data-revele-enfants>'
                f'<h2 id="heading-{number}">{titre_html(titre)}</h2>{corps}</section>')
    if gabarit == "contact":
        return (f'<section class="contact-ligne" id="{esc(sid)}" aria-labelledby="heading-{number}" data-revele-enfants>'
                f'<h2 id="heading-{number}">{titre_html(titre)}</h2><div class="contact-ligne__corps">{corps}</div></section>')
    if gabarit == "parcours":
        # « semaines » : l'age ou commence une tranche ; chaque arche porte alors la duree prevue de son etape (content/programme.json).
        points = section.get("points", [])
        semaines = programme_mod.semaines_par_etape(section["semaines"]) if "semaines" in section else []
        if semaines and len(semaines) != len(points):
            raise ValueError(f"Section {sid}: one duration per stage, in the order of content/programme.json")
        # « 3 semaines » se traduit d'un bloc (en arabe, le mot suit le nombre) ; seul le nombre est grand.
        durees = [f'<span class="parcours__semaines">{re.sub(r"[0-9]+", r"<span>\g<0></span>", esc(_t(f"{n} semaines")))}</span>' for n in semaines]
        etapes = "".join(f'<li class="parcours__etape">{duree}<span>{texte_html(p)}</span></li>'
                         for p, duree in zip(points, durees or [""] * len(points)))
        return (f'<section class="section section--parcours" id="{esc(sid)}" aria-labelledby="heading-{number}">'
                f'<div class="parcours__tete" data-revele-enfants><h2 id="heading-{number}">{titre_html(titre)}</h2>'
                f'{paragraphes(section)}{liens_section(section)}</div><ol class="parcours" data-revele-enfants>{etapes}</ol></section>')
    if gabarit == "pleine":
        # Bande pleine : le titre, la grande illustration au centre, puis le texte et ce qui l'accompagne cote a cote.
        plus = f'{genere}{points_liste(section)}'
        ecrit = f'{paragraphes(section)}{liens_section(section)}'
        texte = f'<div class="pleine__texte">{ecrit}</div>' if ecrit else ""
        cote = f'<div class="pleine__plus">{plus}</div>' if plus else ""
        return (f'<section class="section section--pleine" id="{esc(sid)}" aria-labelledby="heading-{number}">'
                f'<div class="pleine__tete" data-revele><h2 id="heading-{number}">{titre_html(titre)}</h2></div>'
                f'{figure}<div class="pleine__corps{" pleine__corps--deux" if plus and ecrit else ""}" data-revele-enfants>{texte}{cote}</div></section>')
    if gabarit == "duo":
        return (f'<section class="duo__carte" id="{esc(sid)}" aria-labelledby="heading-{number}">{figure}'
                f'<div class="duo__texte" data-revele-enfants><h2 id="heading-{number}">{titre_html(titre)}</h2>{corps}</div></section>')
    if gabarit == "carte":
        return (f'<section class="carte" id="{esc(sid)}" aria-labelledby="heading-{number}" data-revele-enfants>'
                f'<h2 id="heading-{number}">{titre_html(titre)}</h2>{corps}</section>')
    if gabarit == "etape":
        return (f'<li class="etape" id="{esc(sid)}" data-revele>{figure}<h2 id="heading-{number}">{titre_html(titre)}</h2>'
                f'<div class="etape__corps" data-revele-enfants>{corps}</div></li>')
    large = " section--large" if genere else ""
    if figure:
        return (f'<section class="section section--figure section--figure-{esc(cote_figure)}{large}" id="{esc(sid)}" '
                f'aria-labelledby="heading-{number}"><div class="section__grille">'
                f'<div class="section__texte" data-revele-enfants><h2 id="heading-{number}">{titre_html(titre)}</h2>{corps}</div>'
                f'{figure}</div></section>')
    return (f'<section class="section{large}" id="{esc(sid)}" aria-labelledby="heading-{number}">'
            f'<div class="section__grille"><div class="section__titre" data-revele><h2 id="heading-{number}">{titre_html(titre)}</h2></div>'
            f'<div class="section__corps" data-revele-enfants>{corps}</div></div></section>')


# --- Accueil ------------------------------------------------------------------

def _sections_par_id(page: dict) -> dict[str, dict]:
    return {s["id"]: s for s in page["sections"]}


def phrase_premier_mois() -> str:
    """Quand la famille paie (VT-PAIEMENT, 11/12/2026) : avec la demande ; gardé, puis rendu si la classe ne commence pas.
    Directeur, 22/12/2026 : « tu peux changer pour être plus claire »."""
    return "Le premier mois se paie avec la demande ; il vous est rendu en entier si la classe n’ouvre pas."


def phrase_remboursement() -> str:
    """La phrase unique du remboursement (directeur, 02/11 et 06/11/2026), le délai lu dans la décision des tarifs
    (`remboursement_delai_jours`) : ni l’ancienne formule de la semaine, ni « intégral ». Le délai part du premier paiement
    (décision du 23/11/2026 ; contrat des familles, article 7), pas de chacun."""
    jours = tarifs_mod.calendrier_paiement()["remboursement_jours"]
    return (f"Vous payez au début. Si le cours ne vous convient pas, vous pouvez arrêter dans les {jours} jours qui suivent"
            " votre premier paiement : nous vous remboursons ce que vous avez payé, moins les séances déjà suivies.")


# Ce que la famille demande en s'inscrivant (directeur, 23/12/2026 : « par défaut […] c'est les cours en groupe »). Une mere
# inscrite croyait avoir demande des cours pour son enfant seul : la phrase est a cote de chaque bouton qui ouvre
# l'inscription, dans la meme section que lui.
INSCRIPTION = "/connexion"
RECRUTEMENT = "/fr/recrutement"
PHRASE_PLACE = "Vous demandez une place dans une petite classe, avec d’autres élèves."
# Quand l'inscription propose aussi le cours individuel, la classe y est deja choisie. La phrase finit sur la classe : celle du premier
# mois, paye avec la demande, la suit presque partout, et ne vaut que pour la classe.
PHRASE_PLACE_CHOIX = "Sauf si vous demandez un cours individuel, l’élève entre dans une petite classe, avec d’autres élèves."


def individuel_a_l_inscription() -> bool:
    """Une famille choisit le cours individuel en s'inscrivant : direction.json le dit, et la base en donne l'offre."""
    return _DEMANDE_INDIVIDUEL["v"] == "inscription" and "seances_ind" in langues_mod.VALEURS


def phrase_place() -> str:
    return PHRASE_PLACE_CHOIX if individuel_a_l_inscription() else PHRASE_PLACE


def demande_une_place(href: str, route: str = "") -> bool:
    """Ce bouton demande une place d'eleve. « Deposer ma candidature » mene a la meme porte, mais pour enseigner."""
    return href == INSCRIPTION and route != RECRUTEMENT


def note_place(href: str, route: str = "") -> str:
    """La phrase sous un bouton d'inscription ; rien sous un bouton qui mene ailleurs (l'aide, un courriel, une candidature)."""
    return f'<p class="note-place">{texte_html(phrase_place())}</p>' if demande_une_place(href, route) else ""


# Le cours individuel (directeur, 23/12/2026 : « sur le site public, tu dois aussi ajouter le cours individuel. Mais par
# défaut […] c'est les cours en groupe. Sur le site, tu dépeins le cours individuel comme du premium »). La classe garde les
# grands prix ; cette carte vient apres elle, la meme partout, avec son prix et sa duree cote a cote. Tout se lit dans la
# base (tarifs_publics, cle « individuel ») : sans cette offre, le site n'en dit pas un mot.
# Comment il se demande (direction.json, demande_individuel) : « contact » tant que l'application ne permet pas de le
# choisir, « inscription » quand elle le permet (le cas depuis le 24/12/2026). Le site ne promet jamais un geste que l'application n'a pas.
DEMANDES_INDIVIDUEL = {
    "contact": "Pour le demander, écrivez-nous. Sans demande, l’élève entre dans une petite classe.",
    "inscription": "Il se demande à l’inscription. Sans demande, l’élève entre dans une petite classe.",
}
_DEMANDE_INDIVIDUEL = {"v": "contact"}
# En classe, le premier mois se paie avec la demande ; en cours individuel, jamais avant qu'un enseignant soit trouvé et que les
# jours, l'heure et le prix soient écrits (contrat des familles, article 2 ; pilote, 24/12/2026). La carte et l'Aide le disent :
# sans cela, on lui appliquerait la phrase de la classe. A l'inscription, la famille lit le prix avant de demander ; une fois acceptee, elle
# propose elle-meme ses jours et son heure (application, « Demander un cours individuel »).
PAYER_INDIVIDUEL = {
    "contact": ("Vous ne payez rien avec la demande. Quand un enseignant est trouvé, nous vous écrivons les jours, l’heure et le prix ;"
                " vous payez ensuite."),
    "inscription": ("Une fois votre compte ouvert, vous proposez vos jours et votre heure, et nous cherchons un enseignant libre."
                    " Vous ne payez rien avec la demande, seulement quand l’enseignant est trouvé."),
}
PAYER_INDIVIDUEL_COURT = "Pour un cours individuel, vous payez seulement quand un enseignant est trouvé."
# L'application le dit avant la demande (« Aucun délai n'est promis ») : l'Aide aussi.
DELAI_INDIVIDUEL = "Nous ne promettons pas de délai : il dépend des enseignants libres à cette heure."
# « Comment ca marche », etape de l'horaire : en classe on choisit une place et on paie ; en individuel, ni l'un ni l'autre.
HORAIRE_INDIVIDUEL = ("Pour un cours individuel, vous proposez vos jours et votre heure, et vous payez seulement quand un enseignant"
                      " est trouvé.")
# Le nombre de seances en toutes lettres pour une et deux : l'arabe a un mot pour chacune.
_SEANCES_INDIVIDUEL = {1: "Une séance par semaine, de {minutes_ind} minutes au plus",
                       2: "Deux séances par semaine, de {minutes_ind} minutes au plus chacune"}
_SEANCES_INDIVIDUEL_N = "{seances_ind} séances par semaine, de {minutes_ind} minutes au plus chacune"


def liens_individuel() -> str:
    """Le lien mene la ou la demande se fait."""
    return lien_fleche(*(("Nous contacter", "/fr/contact") if _DEMANDE_INDIVIDUEL["v"] == "contact" else ("Commencer mon inscription", INSCRIPTION)))


def carte_individuel(tarifs: dict, niveau: int = 3, publics: tuple[str, ...] = ("Enfant", "Adulte")) -> str:
    """publics : la page des adultes ne montre que leur prix."""
    offre = tarifs_mod.offre_individuelle(tarifs)
    if not offre:
        return ""
    p = tarifs_mod.politique_affichee(tarifs)
    prix = "".join(
        f'<p class="individuel__prix"><span class="individuel__montant">{esc(tarifs_mod.fmt_montant(offre[cle], p["devise"]))}</span>'
        f'<span class="individuel__periode">par mois</span><span>{texte_html(public)}</span></p>'
        for cle, public in (("prixEnfantMineur", f"Enfants et adolescents, de {tarifs_mod.AGE_ENFANT_MIN} à {p['ageAdulte'] - 1} ans"),
                            ("prixAdulteMineur", f"Adultes, {p['ageAdulte']} ans et plus"))
        if any(cle.startswith("prix" + q) for q in publics))
    rythme = langues_mod.remplir(_SEANCES_INDIVIDUEL.get(offre["seancesParSemaine"], _SEANCES_INDIVIDUEL_N))
    return f'''<article class="individuel" id="cours-individuel" aria-labelledby="individuel-titre" data-revele>
  <div class="individuel__texte">
    <p class="individuel__pastille">{esc("Sur demande")}</p>
    <h{niveau} id="individuel-titre">{titre_html("Le cours individuel, sur mesure")}</h{niveau}>
    <p>{texte_html("L’élève est seul avec son enseignant. Toute la séance est pour lui, et il avance à son rythme.")}</p>
  </div>
  <div class="individuel__offre">
    <div class="individuel__deux">{prix}</div>
    <p class="individuel__rythme">{texte_html(rythme)}</p>
  </div>
  <div class="individuel__demande"><p>{texte_html(DEMANDES_INDIVIDUEL[_DEMANDE_INDIVIDUEL["v"]])}</p>
    <p>{texte_html(PAYER_INDIVIDUEL[_DEMANDE_INDIVIDUEL["v"]])}</p>{liens_individuel()}</div>
</article>'''


# Ajoutee a la reponse « L'élève est-il seul avec l'enseignant ? », quand l'offre existe.
PHRASE_SAUF_INDIVIDUEL = "Pour être seul avec son enseignant, il y a le cours individuel, sur demande."


def question_individuel() -> dict:
    """La question de l'Aide : elle renvoie a Tarifs pour le prix et la duree, dits a un seul endroit."""
    etat = _DEMANDE_INDIVIDUEL["v"]
    liens = [{"label": "Voir le prix du cours individuel", "href": "/fr/tarifs#cours-individuel"}]
    liens.append({"label": "Nous contacter", "href": "/fr/contact"} if etat == "contact" else {"label": "Commencer mon inscription", "href": INSCRIPTION})
    return {"id": "cours-individuel", "title": "Peut-on demander un cours individuel ?", "links": liens,
            "paragraphs": ["Oui. L’élève est alors seul avec son enseignant et avance à son rythme.",
                           DEMANDES_INDIVIDUEL[etat], PAYER_INDIVIDUEL[etat], *([DELAI_INDIVIDUEL] if etat == "inscription" else [])]}


def aide_avec_individuel(sections: list[dict]) -> list[dict]:
    """Dans l'Aide, juste apres la question sur la classe : sa reponse dit l'exception, et la question suivante l'explique.
    La reponse sur le premier mois dit la sienne aussi : elle ne vaut que pour la classe."""
    rendues = []
    for s in sections:
        if s["id"] == "en-classe":
            rendues += [dict(s, paragraphs=[*s["paragraphs"], PHRASE_SAUF_INDIVIDUEL]), question_individuel()]
        elif s["id"] == "premier-mois":
            rendues.append(dict(s, paragraphs=[*s["paragraphs"], PAYER_INDIVIDUEL_COURT]))
        else:
            rendues.append(s)
    return rendues


# Deux autres pages, quand l'offre existe (23/12/2026). Contact nomme la demande : une famille envoyee par la carte y trouvait
# quatre adresses, et aucune pour elle. « Autres chemins » envoyait vers deux autres sites pour un cours individuel sans dire que
# Rewayah en propose un ; les sites cites restent, et la page ne donne toujours aucun prix (SITE-REFONTE-2026-11-03).
CONTACT_INDIVIDUEL = {
    "title": "Question générale ou demande d’un cours individuel",
    "paragraphs": ["Pour une question générale ou institutionnelle, ou pour demander un cours individuel : contact@rewayahacademy.com."],
}
CHEMINS_INDIVIDUEL = ("Un enseignant pour un élève : le rythme s’adapte à l’élève. Rewayah propose aussi des cours individuels, sur demande."
                      " Les deux sites suivants sont en arabe d’abord, avec des versions dans d’autres langues.")
CHEMINS_MANIERE = ("Cette manière convient à beaucoup de familles, pas à toutes. Un cours individuel, chez nous ou ailleurs, un institut"
                   " ou un outil à utiliser seul peut mieux répondre à votre situation. Posez vos questions avant de choisir.")
CHEMINS_LIEN = {"label": "Le cours individuel de Rewayah", "href": "/fr/tarifs#cours-individuel"}
# Tarifs, « À savoir avant de commander » : le résumé des conditions nomme aussi le cours individuel (pilote, 24/12/2026). Aucun
# chiffre ici : la carte de la même page les donne, lus dans la base. Les Conditions portent leur phrase, celle du contrat, dans
# pages.json : un texte juridique ne change pas quand un réglage change.
SAVOIR_INDIVIDUEL = ("Le cours individuel se donne à un seul élève, sur demande. Son prix, le nombre de séances et leur durée sont écrits"
                     " plus haut sur cette page.")


def avec_individuel(route: str, sections: list[dict]) -> list[dict]:
    """Ce que cinq pages disent en plus quand la base donne l'offre du cours individuel."""
    if route == "/fr/aide":
        return aide_avec_individuel(sections)
    if route == "/fr/tarifs":
        return [dict(s, points=[*s["points"], SAVOIR_INDIVIDUEL]) if s["id"] == "conditions" else s for s in sections]
    if route == "/fr/comment-ca-marche" and _DEMANDE_INDIVIDUEL["v"] == "inscription":
        return [dict(s, paragraphs=[*s["paragraphs"], HORAIRE_INDIVIDUEL]) if s["id"] == "horaire" else s for s in sections]
    if route == "/fr/contact" and _DEMANDE_INDIVIDUEL["v"] == "contact":
        return [dict(s, **CONTACT_INDIVIDUEL) if s["id"] == "general" else s for s in sections]
    if route == "/fr/autres-chemins":
        dits = {"individuel": lambda s: dict(s, paragraphs=[CHEMINS_INDIVIDUEL], links=[CHEMINS_LIEN, *s["links"]]),
                "notre-maniere": lambda s: dict(s, paragraphs=[s["paragraphs"][0], CHEMINS_MANIERE])}
        return [dits.get(s["id"], dict)(s) for s in sections]
    return sections


def accueil_porte(page: dict, images: dict, cta: str, avis: dict | None = None) -> str:
    """Le premier ecran, et la scene signature : on passe la porte, on entre dans le cercle. Sous les boutons, la note que
    les familles ont donnee (a partir de bloc_avis.AVIS_MOYENNE_MIN avis, remise a jour en direct par avis.js)."""
    return f'''<section class="porte" id="haut" data-porte>
  <div class="porte__collant">
    <div class="porte__vue">
      <div class="porte__arche" aria-hidden="true"></div>
      {scene(images, "accueil-telephone", "porte__scene", prioritaire=True)}
      <div class="porte__rayons" aria-hidden="true"></div>
    </div>
    <div class="porte__texte" data-lignes>
      <h1>{titre_html(page['h1'])}</h1>
      <p class="hero-intro">{texte_html(page.get('intro', ''))}</p>
      <div class="action-row">{cta}{bouton("Voir les tarifs", "/fr/tarifs", "contour")}</div>
      {note_place(page["cta"]["href"])}
      {avis_mod.rendre_note(avis, "/fr/avis") if avis else ""}
      <p class="rassurance">{texte_html(phrase_premier_mois())}</p>
    </div>
    <div class="porte__cercle">
      <div class="porte__disque" aria-hidden="true"></div>
      <p class="porte__phrase" aria-hidden="true"><span>Une petite classe.</span><br><span>Un enseignant attitré.</span></p>
      {scene(images, "accueil-classe", "porte__halqa")}
    </div>
  </div>
</section>'''


def accueil_enonce(images: dict, tarifs: dict) -> str:
    return f'''<section class="enonce" aria-labelledby="enonce-titre">
  <h2 id="enonce-titre" class="sr-only">En bref</h2>
  <p class="enonce__texte" data-revele><span>Votre\u00a0classe commence à\u00a0l’heure.</span> <span>Le\u00a0rythme ne\u00a0repose plus sur\u00a0vous.</span></p>
</section>'''


def accueil_chapitres(page: dict, images: dict) -> str:
    """Le fondu lent : la porte reste, ceux qui viennent apprendre changent, au rythme du defilement."""
    s = _sections_par_id(page)
    chapitres = (("foyer", "accueil-famille"), ("cours", "accueil-recitation"), ("suivi", "accueil-suivi"))
    figures = "".join(scene(images, img, "chapitres__image", attributs=f' data-chapitre-image="{i}"') for i, (_, img) in enumerate(chapitres))
    textes = []
    for i, (sid, _) in enumerate(chapitres):
        sec = s[sid]
        textes.append(
            f'<article class="chapitre" id="{esc(sid)}" aria-labelledby="chapitre-{sid}" data-chapitre="{i}">'
            f'<div class="chapitre__texte"><h2 id="chapitre-{sid}">{titre_html(sec["title"])}</h2>{paragraphes(sec)}{liens_section(sec)}</div>'
            f'<div class="chapitre__image-mobile">{scene(images, chapitres[i][1], "chapitres__image-mobile")}</div>'
            '</article>')
    return f'''<section class="chapitres" aria-label="Pour vos enfants et pour vous">
  <div class="chapitres__fenetre" aria-hidden="true"><div class="chapitres__pile">{figures}</div></div>
  <div class="chapitres__textes">{"".join(textes)}</div>
</section>'''


def accueil_etapes(page: dict, images: dict) -> str:
    """Les tuiles qui grandissent : l'ordre se lit a la taille, sans numeros."""
    sec = _sections_par_id(page)["fonctionnement"]
    etapes = (
        ("accueil-horaire", "Vous choisissez un horaire", "Trois jours et une heure, pour votre enfant ou pour vous."),
        ("accueil-demande", "Nous formons la classe", "Nous nommons l’enseignant et nous vous écrivons à chaque étape."),
        ("accueil-rejoindre", "La classe commence", "Vous la rejoignez depuis l’application, à son horaire."),
    )
    tuiles = "".join(
        f'<li class="pousse__etape pousse__etape--{i}" data-revele>'
        f'<div class="pousse__tuile">{scene(images, img, "pousse__image")}</div>'
        f'<h3>{titre_html(titre)}</h3><p>{texte_html(texte)}</p></li>'
        for i, (img, titre, texte) in enumerate(etapes))
    return f'''<section class="pousse" id="fonctionnement" aria-labelledby="pousse-titre">
  <div class="pousse__entete" data-revele><h2 id="pousse-titre">{titre_html(sec["title"])}</h2><div class="pousse__corps">{paragraphes(sec)}{liens_section(sec)}</div></div>
  <ol class="pousse__liste">{tuiles}</ol>
</section>'''


def prix_seance(politique: dict, cle: str) -> str:
    """« soit 4,23 $ la séance », a cote du prix du mois : une famille compare des cours a la seance, pas au mois."""
    montant = tarifs_mod.fmt_montant(tarifs_mod.prix_par_seance(politique[cle]), politique["devise"])
    return f'<span class="prix-seance">{_t("soit")} {esc(montant)} {_t("la séance")}</span>'


def accueil_tarifs(page: dict, tarifs: dict) -> str:
    sec = _sections_par_id(page)["tarifs"]
    p = tarifs_mod.politique_affichee(tarifs)
    devise = p["devise"]
    formules = tarifs_mod.formules_editoriales()
    c = p["classes"]
    rangs = p["remisesFoyer"]
    intro_remise = _t(f"Dès le {tarifs_mod.fmt_rang(rangs[0]['aPartirDuRang'])} inscrit de la famille, une remise s’applique."
                       if rangs else "Le tarif est le même pour chaque membre du foyer.")

    def duree(cle: str) -> str:
        f = formules[cle]
        d = f["duree_minutes"]
        texte = f"{d // 60}\u00a0h" + (f"\u00a0{d % 60}" if d % 60 else "") if d >= 60 else f"{d}\u00a0min"
        pause = f", dont {f['pause_minutes']} min de pause" if f["pause_minutes"] else ""
        return f"Trois séances de {texte} par semaine{pause}"

    enfant = tarifs_mod.fmt_montant(p["tarifEnfantMineur"], devise)
    adulte = tarifs_mod.fmt_montant(p["tarifAdulteMineur"], devise)
    age = p["ageAdulte"]
    # Ce qui vaut pour les enfants comme pour les adultes (les deux encarts du 18/10 le disent) n'est dit qu'une fois,
    # sous les deux prix ; seule l'observation d'une seance reste propre aux enfants.
    communs = ("Le compte rendu de l’enseignant après chaque séance", "Une séance annulée par l’académie est reportée à une autre date",
               "Vous payez mois par mois, sans prélèvement automatique, et vous arrêtez quand vous voulez",
               phrase_remboursement())
    return f'''<section class="deux-champs" id="tarifs" aria-labelledby="tarifs-titre">
  <div class="deux-champs__titre" data-revele><h2 id="tarifs-titre">{titre_html(sec["title"])}</h2>
    <p>{texte_html(tarifs_mod.phrase_monnaie(p))} {texte_html(tarifs_mod.phrase_seance())}</p></div>
  <div class="deux-champs__grille">
    <article class="champ champ--enfant" data-revele>
      <h3>{titre_html("Enfants et adolescents")}</h3>
      <p class="champ__prix"><span class="champ__montant">{esc(enfant)}</span><span class="champ__periode">par mois{prix_seance(p, "tarifEnfantMineur")}</span></p>
      <p class="champ__public">{texte_html(f"De {tarifs_mod.AGE_ENFANT_MIN} à {age - 1} ans. {duree('enfant')}, dans une classe de {c['ouvertureMinimum']} à {c['tailleEnfant']} élèves.")}</p>
      <p class="champ__plus">{texte_html("Et vous pouvez écouter une séance en silence, quand la classe est ouverte à l’observation.")}</p>
    </article>
    <article class="champ champ--adulte" data-revele>
      <h3>Adultes</h3>
      <p class="champ__prix"><span class="champ__montant">{esc(adulte)}</span><span class="champ__periode">par mois{prix_seance(p, "tarifAdulteMineur")}</span></p>
      <p class="champ__public">{texte_html(f"{age} ans et plus. {duree('adulte')}, dans une classe de {c['ouvertureMinimum']} à {c['tailleAdulte']} élèves.")}</p>
    </article>
  </div>{carte_individuel(tarifs)}
  <ul class="deux-champs__communs" data-revele-enfants>{"".join(f"<li>{texte_html(l)}</li>" for l in communs)}</ul>
  <div class="deux-champs__pied" data-revele>
    <p>{texte_html(intro_remise + (" " + sec["paragraphs"][0] if sec.get("paragraphs") else ""))}</p>
    <div class="action-row"><button class="cta cta--secondary" type="button" data-open-simulator>Simuler mon tarif</button>{lien_fleche("Voir les tarifs et les remises", "/fr/tarifs")}</div>
  </div>
</section>'''


def accueil_confiance(page: dict, images: dict, mot: dict | None = None, fondateurs: list | None = None) -> str:
    """Une bande sombre sur toute la largeur. En haut, le visage du directeur, cadre en largeur et cale au bord gauche
    de l'ecran (la photo y est coupee), a la hauteur du titre ; a cote, la date, une phrase de son mot signee et le lien
    vers ce mot. Dessous, les trois engagements cote a cote. La page Academie montre la meme photo en buste. Le titre
    vient avant la photo dans le document : un lecteur d'ecran l'entend d'abord ; la grille place la photo a gauche."""
    sec = _sections_par_id(page)["confiance"]
    # Les deux autres fondateurs sous le lien vers le mot du directeur : la phrase dit trois, la bande en montre trois.
    rangee = "".join(
        f'<li>{portrait(images, ident, "(max-width: 839px) 40vw, 300px", "portrait--vignette")}<p><span class="mot__nom">{esc(nom)}</span>'
        f'<span class="mot__role">{esc(role)}</span></p></li>' for nom, role, ident in (fondateurs or []))
    rangee = f'\n  <ul class="panneau__fondateurs" data-revele-enfants>{rangee}</ul>' if rangee else ""
    courte, longue = programme_mod.bornes()
    return f'''<section class="panneau" id="confiance" aria-labelledby="confiance-titre">
  <div class="panneau__in">
    <div class="panneau__tete" data-revele>
      <h2 id="confiance-titre">{titre_html(sec["title"])}</h2>
      <p class="panneau__depuis">{titre_html("Fondée le 1er mai 2024 par trois spécialistes du Coran.")}</p>
    </div>{citation_accueil(mot)}
    <div class="action-row" data-revele>{bouton("Lire le mot du directeur", "/fr/academie#mot", "contour")}</div>
  </div>
  <div class="panneau__photo" data-revele>{portrait(images, "portrait-directeur-visage", TAILLES_PORTRAIT, "portrait--visage")}</div>{rangee}
  <ul class="panneau__promesses" data-revele-enfants>
    <li><h3>{titre_html("Un programme qui avance")}</h3><p>{texte_html(f"Les bases tiennent en quatre étapes, de {courte} à {longue} semaines selon l’âge. Chacune a son objectif et sa date limite.")}</p><p class="panneau__lien">{lien_fleche("Voir le programme", "/fr/cours")}</p></li>
    <li><h3>{titre_html("Des enseignants et des enseignantes")}</h3><p>{texte_html("Nous les choisissons parmi des centaines de candidatures, et nous faisons appel à eux selon les élèves inscrits et la langue de la classe. Chaque classe garde ensuite le même enseignant.")}</p><p class="panneau__lien">{lien_fleche("Découvrir l’académie", "/fr/academie")}</p></li>
    <li><h3>{titre_html("Un adulte responsable pour chaque enfant")}</h3>{paragraphes(sec)}<p class="panneau__lien">{lien_fleche("Protection des enfants", "/fr/protection-des-enfants")}</p></li>
  </ul>
</section>'''


def citation_accueil(mot: dict | None) -> str:
    """Une phrase du mot du directeur (page Academie), signee hors de la citation : sur l'accueil, la photo n'est pas
    anonyme."""
    if not mot or not mot.get("extrait"):
        return ""
    sig = mot["signature"]
    return (f'\n    <figure class="panneau__citation" data-revele><blockquote><p>{GUILLEMETS.get(_LANGUE["code"], GUILLEMETS["fr"])[0]}{texte_html(mot["extrait"])}{GUILLEMETS.get(_LANGUE["code"], GUILLEMETS["fr"])[1]}</p></blockquote>'
            f'<figcaption class="panneau__signature"><span class="mot__nom">{esc(sig["nom"])}</span>'
            f'<span class="mot__role">{esc(sig["role"])}</span></figcaption></figure>')


QUESTIONS_ACCUEIL = (
    ("Mon enfant peut-il commencer sans savoir lire ?",
     "Oui. Il commence par les lettres, puis il lit avec les voyelles, puis dans le Coran. S’il lit déjà, il ne repart pas"
     " de zéro : l’enseignant vérifie son niveau à la première séance."),
    ("L’élève est-il seul avec l’enseignant ?",
     "Non. Il apprend en classe : {enfants} élèves au plus pour les enfants, {adultes} au plus pour les adultes."
     " Chacun lit ou récite à son tour, et l’enseignant le corrige."),
    ("Combien de temps durent les bases ?",
     "{durees}"),
    ("Faut-il un ordinateur ?",
     "Une tablette ou un ordinateur, de préférence : la page du Coran s’y lit mieux. Un téléphone convient aussi."),
    ("Puis-je écouter une séance de mon enfant ?",
     "Oui, {visites}, lorsque la classe est ouverte à l’observation. Une visite quittée avant la fin compte. Votre micro et"
     " votre caméra restent coupés. Votre enfant et l’enseignant sont prévenus ; les autres élèves ne voient rien."),
    ("Puis-je m’inscrire pour moi-même ?",
     "Oui, dès {age_adulte} ans, dans une classe d’adultes. Vous vous inscrivez dans l’application, comme pour un enfant."),
    ("Payons-nous avant l’ouverture de la classe ?",
     "Oui, le premier mois seulement, avec votre demande. Il est gardé pour l’élève et ne commence qu’au premier cours. Si la classe n’ouvre pas, ou si vous retirez votre demande avant, il vous est rendu en entier."),
    ("Que se passe-t-il si le cours ne convient pas ?",
     "{remboursement} Ensuite, vous arrêtez quand vous voulez : les cours continuent jusqu’à la fin du mois déjà payé."),
)


def accueil_faq(page: dict, tarifs: dict) -> str:
    """Les questions des familles en accordeon, sur une colonne : la premiere ouverte, les autres se deplient
    (details et summary : sans JavaScript, au clavier et au lecteur d'ecran)."""
    sec = _sections_par_id(page)["faq-articles"]
    age_adulte = str(tarifs_mod.politique_affichee(tarifs)["ageAdulte"])

    sauf = " " + texte_html(PHRASE_SAUF_INDIVIDUEL) if tarifs_mod.offre_individuelle(tarifs) else ""
    phrases = {"{remboursement}": phrase_remboursement(), "{age_adulte}": age_adulte}

    def reponse(texte) -> str:
        # Une reponse tiree d'une source (les durees des bases) se compose de plusieurs phrases, traduites une a une.
        if texte == "{durees}":
            return " ".join(texte_html(x) for x in (programme_mod.phrase_durees(), programme_mod.PRUDENCE))
        for cle, valeur in phrases.items():
            texte = texte.replace(cle, valeur)
        # Les nombres d'une classe se lisent dans les tarifs ; la reponse qui les dit nomme aussi l'exception, le cours individuel.
        return texte_html(langues_mod.remplir(texte)) + (sauf if "{enfants}" in texte else "")

    questions = "".join(
        f'<li class="faq-ouverte__question"><details{" open" if i == 0 else ""}><summary><h3>{titre_html(q)}</h3></summary>'
        f'<p>{reponse(r)}</p></details></li>'
        for i, (q, r) in enumerate(QUESTIONS_ACCUEIL))
    return f'''<section class="faq-ouverte" id="faq-articles" aria-labelledby="faq-titre">
  <div class="faq-ouverte__tete" data-revele><h2 id="faq-titre">{titre_html(sec["title"])}</h2><div class="faq-ouverte__intro">{paragraphes(sec)}
    <ul class="liste-liens"><li>{lien_fleche("Toutes les questions", "/fr/aide")}</li><li>{lien_fleche("Nous contacter", "/fr/contact")}</li></ul></div></div>
  <ul class="faq-ouverte__liste" data-revele-enfants>{questions}</ul>
</section>'''


FLECHE = ('<svg aria-hidden="true" viewBox="0 0 24 24" width="20" height="20"><path d="M5 12h13m-5-6 6 6-6 6" '
          'fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>')


def note_de_fin(section: dict) -> str:
    """Une section reprise dans la fin de page, a cote du titre et de son bouton (Comment ca marche : l'inscription
    d'un enfant)."""
    return (f'<div class="appel__note"><h3>{titre_html(section["title"])}</h3>{paragraphes(section)}'
            f'{liens_section(section)}</div>')


def bande_finale(titre: str, phrase: str, label: str, href: str, identifiant: str = "inscription",
                 seuil: bool = False, forme: str = "", extra: str = "", route: str = "") -> str:
    """La fin de page, sous deux formes.
    - Accueil et pages principales (seuil, direction.json fin.seuil) : la page se referme sur un titre de la taille de
      son titre d'ouverture, pose sur le fond, et ce titre est le lien ; chaque page finit sur sa propre phrase. Quand le
      libelle de l'action differe du titre, les lecteurs d'ecran l'entendent a la suite. Pour que les pages ne finissent
      pas toutes pareil (direction.json fin.forme) : « centre » (l'accueil aussi), un bandeau lavande, le titre et sa phrase
      au centre, un bouton ;
      « sombre », le titre lien sur une bande sombre ; « prix », le titre et son bouton a cote des deux prix (la page
      des tarifs finit sur ce qu'elle annonce) ; « image », le titre et son bouton a cote d'une arche entiere (extra),
      « image-gauche » l'arche a gauche ; « note », le titre et son bouton a cote d'une section de la page (fin.note),
      qui n'est plus posee plus haut : une seule fin, et non deux bandes a la suite.
    - Autres pages : une bande sobre et son bouton."""
    externe = href.startswith("mailto:")
    phrase = (texte_html(phrase_place()) + " " if demande_une_place(href, route) else "") + texte_html(phrase)
    messagerie = '<span class="sr-only"> (ouvre votre messagerie)</span>' if externe else ""
    if forme == "centre":
        return f'''<section class="appel appel--centre" id="{esc(identifiant)}" aria-labelledby="appel-titre">
  <h2 id="appel-titre" class="appel__titre" data-revele>{titre_html(titre)}</h2>
  <p class="appel__phrase" data-revele>{phrase}</p>
  <div class="action-row" data-revele>{bouton(label, href)}</div>
</section>'''
    if forme in ("prix", "image", "note", "image-gauche"):
        classes = f"appel--{forme}" + (" appel--image" if forme == "image-gauche" else "")
        return f'''<section class="appel {classes}" id="{esc(identifiant)}" aria-labelledby="appel-titre">
  <div class="appel__texte">
    <h2 id="appel-titre" class="appel__titre" data-revele>{titre_html(titre)}</h2>
    <p class="appel__phrase" data-revele>{phrase}</p>
    <div class="action-row" data-revele>{bouton(label, href)}</div>
  </div>
  <div class="appel__extra" data-revele-enfants>{extra}</div>
</section>'''
    if seuil:
        titre = _t(titre)
        debut, _, dernier = titre.rpartition(" ")
        texte = (titre_html(debut) + " " if debut else "") + f'<span class="insecable">{titre_html(dernier)}{FLECHE}</span>'
        action = "" if label.rstrip(".").casefold() == titre.rstrip(".").casefold() else f'<span class="sr-only"> ({esc(label)})</span>'
        return f'''<section class="appel appel--seuil{" appel--sombre" if forme == "sombre" else ""}" id="{esc(identifiant)}" aria-labelledby="appel-titre">
  <h2 id="appel-titre" class="appel__titre" data-revele><a class="appel__titre-lien" href="{esc(href)}">{texte}{action}{messagerie}</a></h2>
  <p class="appel__phrase" data-revele>{phrase}</p>
</section>'''
    return f'''<section class="appel appel--sobre" id="{esc(identifiant)}" aria-labelledby="appel-titre">
  <a class="appel__lien" href="{esc(href)}">
    <div class="appel__haut"><h2 id="appel-titre">{titre_html(titre)}</h2><p class="appel__phrase">{phrase}</p><span class="appel__bouton">{esc(label)}{messagerie}{FLECHE}</span></div>
  </a>
</section>'''


# Les extraits d'avis vivent sur les pages ou une famille hesite (directeur, 03/11/2026) ; la page /fr/avis reste le depot
# central. Rien ne s'affiche tant que bloc_avis.AVIS_APERCU_MIN avis ne sont pas publies.
PAGES_APERCU_AVIS = ("/fr/cours", "/fr/familles", "/fr/tarifs")


# Pages dont les avis se remettent a jour dans le navigateur (styles/avis.js, directeur 06/11/2026), et la source lue.
PAGES_AVIS_DIRECT = ("/fr/", "/fr/avis", *PAGES_APERCU_AVIS)
_AVIS_SOURCE: dict = {"v": None}


def apercu_avis(avis: dict | None) -> str:
    if not avis:
        return ""
    return avis_mod.rendre_avis_apercu(avis, lien_fleche("Lire tous les avis", "/fr/avis"))


def render_home(page: dict, images: dict, tarifs: dict, cta: str, mot: dict | None = None,
                fondateurs: list | None = None, avis: dict | None = None) -> str:
    fin = _sections_par_id(page)["footer"]
    return "".join((
        accueil_porte(page, images, cta, avis),
        accueil_enonce(images, tarifs),
        accueil_chapitres(page, images),
        accueil_etapes(page, images),
        # Ce que disent les familles vient avant le prix : on compare un prix mieux quand on sait ce qu'il achete.
        apercu_avis(avis),
        accueil_tarifs(page, tarifs),
        accueil_confiance(page, images, mot, fondateurs),
        accueil_faq(page, tarifs),
        # Comme les pages principales, l'accueil se referme sur une phrase qui est le lien : elle dit pour qui.
        bande_finale((fin.get("paragraphs") or [fin["title"]])[0],
                     "L’inscription se fait dans l’application Rewayah : quelques questions, puis votre horaire.",
                     page["cta"]["label"], page["cta"]["href"], forme="centre"),
    ))


# --- Pages interieures -------------------------------------------------------------

def lettres_arabes(texte: str) -> str:
    """Ce qu'une arche de Cours fait lire, pose pour s'ecrire lettre apres lettre (styles/site.css) : des lettres
    separees (« ا ب ت ث ») chacune dans sa balise, dans l'ordre de l'ecriture ; un mot lie (« القُرْآن ») entier, pour ne
    jamais casser la liaison de ses lettres (il s'ecrit d'un trait, de droite a gauche)."""
    morceaux = texte.split(" ")
    if len(morceaux) == 1:
        return f'<span class="parcours__mot">{esc(texte)}</span>'
    return " ".join(f'<span class="parcours__lettre" style="--l:{i}">{esc(m)}</span>' for i, m in enumerate(morceaux))


def libelle_arche(point: str) -> str:
    """Libelle d'une arche du parcours : la precision apres la virgule passe dessous, plus petite et d'un seul tenant
    (« Les sourates courtes, » puis « d'Al-Fatiha à Az-Zalzalah », chaque nom d'un seul tenant)."""
    tete, virgule, precision = point.partition(", ")
    if not virgule:
        return f'<span>{texte_html(point)}</span>'
    return f'<span>{texte_html(tete)},<span class="parcours__precision"> {texte_html(precision)}</span></span>'


def blocs_prix(tarifs: dict) -> str:
    """Les deux prix, enfant et adulte, tels que la grille tarifaire les donne (haut et fin de la page des tarifs), et ce
    qu'ils paient : une place en classe, avec le nombre d'eleves que la direction a regle."""
    p = tarifs_mod.politique_affichee(tarifs)
    return "".join(
        f'<p class="entete-prix__bloc"><span class="entete-prix__montant">{esc(tarifs_mod.fmt_montant(montant, p["devise"]))}</span>'
        f'<span class="entete-prix__periode">par mois{prix_seance(p, cle)}</span><span class="entete-prix__public">{texte_html(public)}'
        f'<span class="entete-prix__classe">{texte_html(f"En classe, {taille} élèves au plus")}</span></span></p>'
        for cle, montant, public, taille in (
            ("tarifEnfantMineur", p["tarifEnfantMineur"], f"Enfants et adolescents, de {tarifs_mod.AGE_ENFANT_MIN} à {p['ageAdulte'] - 1} ans", p["classes"]["tailleEnfant"]),
            ("tarifAdulteMineur", p["tarifAdulteMineur"], f"Adultes, {p['ageAdulte']} ans et plus", p["classes"]["tailleAdulte"])))


def largeur_du_titre(h1: str) -> float:
    """La largeur, en em, du plus long morceau d'un titre qui ne se coupe pas (« et remboursement », « Rewayah Academy ») : 0,88 pour m
    et w, 0,34 pour les lettres étroites, 0,57 pour les autres, 0,25 pour une espace (DM Sans, mesuré à deux pour cent près)."""
    def signe(c: str) -> float:
        return 0.88 if c in "mwMW" else 0.34 if c in "ijltfrI’'.,:;!" else 0.25 if c == "\u00a0" else 0.57
    return max(sum(map(signe, bloc)) for bloc in html.unescape(titre_html(h1)).split(" "))


# Au telephone, le titre d'une page sans image fait 11,6 % de la largeur de l'ecran : un morceau de plus de 7,6 em en sortait, coupe
# (« Annulation et remboursement », vu le 24/12/2026). Il prend alors la taille des titres tres longs, ou 10,2 em tiennent des 320 px.
TITRE_LARGEUR_MAX = 7.6


def hero_interieur(route: str, page: dict, reglage: dict, images: dict, cta: str, status: str,
                   tarifs: dict | None = None, today: date | None = None) -> str:
    intro = signature_article(page, route) + (f'<p class="hero-intro">{texte_html(page["intro"])}</p>' if page.get("intro") else "")
    haut = reglage.get("haut")
    titre_long = (" entete-page__texte--long" if len(page["h1"]) > 22 else "") + (" entete-page__texte--tres-long" if len(page["h1"]) > 33 else "")
    place = note_place(page["cta"]["href"], route)
    texte = (f'<div class="entete-page__texte{titre_long}" data-lignes><h1>{titre_html(page["h1"])}</h1>'
             f'{intro}{status}<div class="action-row">{cta}</div>{place}</div>')
    # Chaque page interieure s'ouvre sur son propre sujet : les etapes, le parcours, ou le prix.
    if haut == "texte":
        return f'<section class="entete-page entete-page--haut-texte">{texte}</section>'
    if haut == "parcours":
        sec = _sections_par_id(page)[reglage["parcours"][0]]
        # Dans chaque arche, ce que l'eleve lit a cette etape, en arabe (decoratif : le libelle francais le dit).
        arabe = reglage.get("parcours_arabe") or [""] * len(sec.get("points", []))
        if len(arabe) != len(sec.get("points", [])):
            raise ValueError(f"direction.json {route}: parcours_arabe needs one entry per step")
        arches = "".join(
            '<li class="parcours__etape">'
            + (f'<span class="parcours__arabe" lang="ar" dir="rtl" aria-hidden="true">{lettres_arabes(a)}</span>' if a else "")
            + libelle_arche(p) + '</li>'
            for p, a in zip(sec.get("points", []), arabe))
        return (f'<section class="entete-page entete-page--haut-parcours">{texte}'
                f'<ol class="parcours parcours--haut" aria-label="{esc(sec["title"])}" data-revele-enfants>{arches}</ol></section>')
    if haut == "chiffres":
        # Comment ca marche s'ouvre aussi sur la taille des classes, en grands chiffres tires de la grille tarifaire :
        # la phrase de sa bande (direction.json) est dite ici, et la bande n'est plus posee plus bas.
        classes = tarifs_mod.politique_affichee(tarifs)["classes"]
        ouverture = classes["ouvertureMinimum"]
        lignes = "".join(f'<p class="entete-chiffres__bloc"><span class="entete-chiffres__nombre">{ouverture}\u00a0{_t("à")}\u00a0{taille}</span>'
                         f'<span class="entete-chiffres__libelle">{esc(libelle)}</span></p>'
                         for taille, libelle in ((classes["tailleEnfant"], "enfants par classe"),
                                                 (classes["tailleAdulte"], "adultes par classe")))
        bande = reglage.get("bande") or {}
        sous = f'<p class="entete-chiffres__sous">{texte_html(bande["sous"])}</p>' if bande.get("sous") else ""
        return (f'<section class="entete-page entete-page--haut-chiffres">{texte}'
                f'<div class="entete-chiffres" data-revele-enfants>{lignes}{sous}</div></section>')
    if haut == "prix":
        blocs = blocs_prix(tarifs)
        # Sous les deux prix, une fois : de quels dollars il s'agit et les taxes (« 55 $ » se lit en dollars canadiens au
        # Canada), et la date d'effet s'il y en a une.
        mentions = [tarifs_mod.phrase_monnaie(tarifs_mod.politique_affichee(tarifs)), tarifs_mod.phrase_seance(),
                    tarifs_mod.note_date_effet(tarifs, today or date.today())]
        notes = "".join(f'<p class="entete-prix__note">{esc(m)}</p>' for m in mentions if m)
        # Jamais un prix dans une image : ils changent, et se lisent ici en grand.
        return (f'<section class="entete-page entete-page--haut-prix">{texte}'
                f'<div class="entete-prix" data-revele-enfants>{blocs}{notes}</div></section>')
    if haut == "gros-plan":
        # Une grande arche qui deborde du bord de l'ecran : ce qu'un parent lit sur son telephone.
        return (f'<section class="entete-page entete-page--haut-gros-plan">{texte}'
                f'<div class="entete-page__panneau">{scene(images, reglage["image"], "entete-page__image", prioritaire=True)}</div></section>')
    image = reglage.get("image")
    cote = reglage.get("cote", "droite")
    champ = reglage.get("champ", "lavande")
    cadre = " entete-page--libre" if reglage.get("cadre") == "libre" else ""
    if not image:
        serre = " entete-page__texte--tres-long" if largeur_du_titre(page["h1"]) > TITRE_LARGEUR_MAX else ""
        return (f'<section class="entete-page entete-page--sobre"><div class="entete-page__texte{serre}" data-lignes>'
                f'<h1>{titre_html(page["h1"])}</h1>{intro}{status}'
                f'<div class="action-row">{cta}</div>{place}</div>'
                f'<img class="entete-page__ornement" src="{ASSETS}/ornement-contour.svg" width="494" height="777" alt=""></section>')
    if reglage.get("gabarit") == "lecture":
        return (f'<section class="entete-page entete-page--document entete-page--{esc(champ)}">'
                f'<div class="entete-page__texte" data-lignes><h1>{titre_html(page["h1"])}</h1></div>'
                f'<div class="entete-page__suite">{intro}{status}<div class="action-row">{cta}</div>{place}</div>'
                f'<div class="entete-page__arche" data-parallaxe>{scene(images, image, "entete-page__image", prioritaire=True)}</div></section>')
    return (f'<section class="entete-page entete-page--{esc(cote)} entete-page--{esc(champ)}{cadre}">'
            f'<div class="entete-page__texte{titre_long}" data-lignes><h1>{titre_html(page["h1"])}</h1>'
            f'{intro}{status}<div class="action-row">{cta}</div>{place}</div>'
            f'<div class="entete-page__arche" data-parallaxe>{scene(images, image, "entete-page__image", prioritaire=True)}</div></section>')


# Schema « la classe se forme » (planche de style du 21/10) : des points, jamais des personnes dessinees. Les chiffres
# viennent de la politique tarifaire (ouverture, tailles de classe) ; sans JavaScript, la classe complete reste affichee.
SCHEMA_CENTRE, SCHEMA_RAYON = (300, 220), 150


def _places_classe(n: int) -> list[tuple[float, float]]:
    import math
    return [(round(SCHEMA_CENTRE[0] + SCHEMA_RAYON * math.cos(-math.pi / 2 + i * 2 * math.pi / n), 1),
             round(SCHEMA_CENTRE[1] + SCHEMA_RAYON * math.sin(-math.pi / 2 + i * 2 * math.pi / n), 1)) for i in range(n)]


def sans_dessins(reglage: dict, direction: dict) -> dict:
    """Les dessins en code ne passent sur le site qu'apres l'accord du directeur (direction.json, « dessins »)."""
    bande = reglage.get("bande") or {}
    if direction.get("dessins") or "schema" not in bande:
        return reglage
    return {**reglage, "bande": {k: v for k, v in bande.items() if k != "schema"}}


def schema_classe(schema: dict, tarifs: dict) -> str:
    classes = tarifs_mod.politique_affichee(tarifs)["classes"]
    ouverture, enfants, adultes = classes["ouvertureMinimum"], classes["tailleEnfant"], classes["tailleAdulte"]
    places = "".join(f'<circle cx="{x}" cy="{y}" r="22" fill="none" stroke="#BA98FB" stroke-width="2" stroke-dasharray="4 6"/>'
                     for x, y in _places_classe(enfants))
    eleves = "".join(f'<circle r="16" fill="#FFFFFF" style="transform:translate({x}px,{y}px)"/>' for x, y in _places_classe(enfants))
    etapes = "".join(f'<li data-etape="{i}"><strong>{titre_html(e["titre"])}</strong> '
                     f'<span>{texte_html(e["texte"])}</span></li>'
                     for i, e in enumerate(schema["etapes"]))
    return (f'<div class="schema-classe" data-schema="classe" data-ouverture="{ouverture}" data-enfants="{enfants}" '
            f'data-adultes="{adultes}">'
            f'<figure class="schema-classe__figure"><svg viewBox="0 0 600 440" role="img" aria-labelledby="schema-classe-titre">'
            f'<title id="schema-classe-titre">{esc(schema["description"])}</title>'
            f'<circle class="schema-classe__anneau" cx="300" cy="220" r="150" fill="none" stroke="#BA98FB" stroke-width="6" '
            f'stroke-linecap="round"/>'
            f'<g class="schema-classe__places">{places}</g>'
            f'<path d="M262 268V214a38 38 0 0 1 76 0v54z" fill="#EEE6FA"/><circle cx="300" cy="212" r="15" fill="#8652E6"/>'
            f'<text x="300" y="304" text-anchor="middle" fill="#FFFFFF" font-size="20">{esc(schema["centre"])}</text>'
            f'<g class="schema-classe__eleves">{eleves}</g></svg><figcaption>Schéma</figcaption></figure>'
            f'<div class="schema-classe__texte"><ol class="schema-classe__etapes">{etapes}</ol>'
            f'<p class="schema-classe__etat" aria-live="polite">Classe complète : {enfants} enfants</p>'
            f'<div class="schema-classe__choix" role="group" aria-label="{esc(schema["choix"])}">'
            f'<button type="button" data-public="enfants" aria-pressed="true">Enfants</button>'
            f'<button type="button" data-public="adultes" aria-pressed="false">Adultes</button>'
            f'<button type="button" data-rejouer>Rejouer</button></div></div></div>')


def bande_image(reglage: dict, images: dict, tarifs: dict | None = None) -> str:
    bande = reglage.get("bande")
    if not bande:
        return ""
    sous = f'<p class="bande-image__sous">{texte_html(bande["sous"])}</p>' if bande.get("sous") else ""
    if bande.get("schema") and tarifs is not None:
        # La phrase en grand, puis le schema qui la montre : la classe se forme sous les yeux.
        return (f'<div class="fond fond--{esc(bande.get("fond", "lavande"))}"><div class="bande-phrase bande-phrase--schema" data-revele>'
                f'<p class="bande-phrase__phrase">{titre_html(bande["phrase"])}</p>{sous}'
                f'{schema_classe(bande["schema"], tarifs)}</div></div>')
    if not bande.get("image"):
        # Une phrase seule, en grand, sur un champ de couleur : un changement de fond dans la page.
        return (f'<div class="fond fond--{esc(bande.get("fond", "lavande"))}"><div class="bande-phrase" data-revele>'
                f'<p class="bande-phrase__phrase">{titre_html(bande["phrase"])}</p>{sous}</div></div>')
    if bande.get("fond"):
        # Une phrase en grand et un detail cadre, sur un champ de couleur : la phrase a gauche, l'image a droite.
        return (f'<div class="fond fond--{esc(bande["fond"])}"><div class="bande-image bande-image--detail" data-revele>'
                f'{scene(images, bande["image"], "bande-image__scene")}'
                f'<div class="bande-image__texte"><p class="bande-phrase__phrase">{titre_html(bande["phrase"])}</p>{sous}</div></div></div>')
    return (f'<div class="bande-image bande-image--{esc(bande.get("forme", "large"))}" data-revele>'
            f'{scene(images, bande["image"], "bande-image__scene")}'
            + (f'<div class="bande-image__texte"><p class="bande-image__phrase">{titre_html(bande["phrase"])}</p>{sous}</div>'
               if bande.get("phrase") else "") + '</div>')


def figure_section(reglage: dict, images: dict, sid: str) -> str:
    noms = (reglage.get("noms") or {}).get(sid)
    if noms:
        # Des noms en grand a la place d'une image : ils redisent le texte de la section, sans rien ajouter.
        lignes = "".join(f'<li><span class="noms__nom">{esc(n["nom"])}</span>'
                         + (f'<span class="noms__role">{esc(n["role"])}</span>' if n.get("role") else "") + "</li>" for n in noms)
        return f'<div class="section__figure section__figure--noms" data-revele><ul class="noms" aria-hidden="true">{lignes}</ul></div>'
    tuile = (reglage.get("tuiles") or {}).get(sid)
    if tuile:
        # Un chiffre en grand dans une arche, a la place d'une image : il redit le texte de la section (les trois
        # séances de la semaine), sans rien ajouter ; la vue du dessus de la classe reste ainsi a l'accueil seulement.
        return (f'<div class="section__figure section__figure--tuile" data-revele><p class="tuile-chiffre" aria-hidden="true">'
                f'<span class="tuile-chiffre__grand">{esc(tuile["grand"])}</span>'
                f'<span class="tuile-chiffre__petit">{esc(tuile["petit"])}</span></p></div>')
    ident = (reglage.get("figures") or {}).get(sid)
    if not ident:
        return ""
    image = images["images"][ident]
    panorama = " section__figure--panorama" if image["largeur"] / image["hauteur"] > 1.2 else ""
    return (f'<div class="section__figure{panorama}" data-revele>'
            f'{scene(images, ident, "section__scene")}</div>')


def figure_pleine(reglage: dict, images: dict, sid: str) -> str:
    """La grande illustration d'une bande pleine, bornee en hauteur pour que tout l'ecran reste lisible."""
    ident = (reglage.get("figures") or {}).get(sid)
    image = images["images"][ident]
    ratio = round(image["largeur"] / image["hauteur"], 4)
    return (f'<div class="pleine__image" style="--ratio:{ratio}" data-revele>'
            f'{scene(images, ident, "section__scene")}</div>')


def portrait(images: dict, ident: str, tailles: str, variante: str = "") -> str:
    """Une vraie photo d'une personne, et non une illustration : jamais legendee « Illustration » ; son texte
    alternatif la nomme, et le texte qui l'entoure le redit (signature, citation)."""
    image = images["images"][ident]
    largeurs = image_largeurs(images, ident)
    grande = largeurs[-1]
    hauteur = round(image["hauteur"] * grande / image["largeur"])
    srcset = ", ".join(f"{adresse_image(f'scene-{ident}-{w}.webp')} {w}w" for w in largeurs)
    return (f'<figure class="portrait{" " + variante if variante else ""}"><span class="portrait__cadre"><img src="{adresse_image(f'scene-{ident}-{grande}.webp')}" '
            f'srcset="{srcset}" sizes="{esc(tailles)}" width="{grande}" height="{hauteur}" alt="{esc(image["alt"])}" '
            f'decoding="async" loading="lazy"></span></figure>')


# La photo calee au bord gauche occupe la colonne de gauche : 50vw + 12px - 120px au bureau, 88vw (520 px au plus) dessous.
TAILLES_PORTRAIT = "(max-width: 839px) min(88vw, 520px), calc(50vw - 108px)"


def section_mot(section: dict, number: int, images: dict, ident: str | None, profil: dict | None = None) -> str:
    """Le mot du directeur : sa photo calee au bord gauche de l'ecran (elle est coupee a gauche), sa parole a cote, et
    sous sa signature son parcours (son profil de fondateur : sa photo n'est montree qu'ici, une seule fois)."""
    if not ident:
        raise ValueError(f"Section {section['id']}: a citation needs its portrait in direction.json")
    if section.get("extrait") and section["extrait"] not in section["citation"]:
        raise ValueError(f"Section {section['id']}: extrait must be one of its citation paragraphs")
    sig = section["signature"]
    citation = "".join(f"<p>{texte_html(p)}</p>" for p in section["citation"])
    parcours = ('<ul class="mot__parcours profil__parcours">' + "".join(f"<li>{texte_html(l)}</li>" for l in profil["parcours"])
                + "</ul>") if profil else ""
    return (f'<section class="mot" id="{esc(section["id"])}" aria-labelledby="heading-{number}">'
            f'<div class="mot__photo" data-revele>{portrait(images, ident, TAILLES_PORTRAIT)}</div>'
            f'<div class="mot__texte" data-revele-enfants><h2 id="heading-{number}">{titre_html(section["title"])}</h2>'
            f'<blockquote class="mot__citation">{citation}</blockquote>'
            f'<p class="mot__signature"><span class="mot__nom">{esc(sig["nom"])}</span>'
            f'<span class="mot__role">{esc(sig["role"])}</span></p>{parcours}</div></section>')


# Un portrait de fondateur : une colonne de profil, 300 px au plus.
TAILLES_PROFIL = "(max-width: 431px) calc(100vw - 32px), 400px"


def section_fondateurs(section: dict, number: int, images: dict | None = None, portraits: dict | None = None,
                       deja: str | None = None) -> str:
    """Les fondateurs : le texte de la section, puis un profil par personne (portrait, role et diplomes). Les portraits
    sont traites avec la photo du directeur (meme fond, meme cadrage, meme etalonnage). L'arabe des noms et des
    diplomes attend le site en arabe (registre de marque, M-29) : on ne melange pas les deux langues sur une page."""
    # Le directeur (deja) est presente par son mot, avec sa photo et son parcours : ici, les deux autres fondateurs.
    profils_ici = [p for p in section["profils"] if p["nom"] != deja]
    noms = [_NOMS_FR.get(p["nom"], p["nom"]) for p in profils_ici]
    if portraits and set(portraits) != set(noms):
        raise ValueError(f"direction.json: les portraits des fondateurs doivent nommer {noms}, pas {sorted(portraits)}")
    profils = []
    for p in profils_ici:
        parcours = "".join(f"<li>{texte_html(l)}</li>" for l in p["parcours"])
        photo = portrait(images, portraits[_NOMS_FR.get(p["nom"], p["nom"])], TAILLES_PROFIL, "portrait--profil") if portraits else ""
        profils.append(f'<li class="profil">{photo}<h3>{titre_html(p["nom"])}</h3><p class="profil__role">{esc(p["role"])}</p>'
                       f'<ul class="profil__parcours">{parcours}</ul></li>')
    return (f'<section class="fondateurs" id="{esc(section["id"])}" aria-labelledby="heading-{number}">'
            f'<div class="fondateurs__tete" data-revele><h2 id="heading-{number}">{titre_html(section["title"])}</h2>'
            f'<div class="fondateurs__texte">{paragraphes(section)}{liens_section(section)}</div></div>'
            + (f'<p class="profils__intro">{texte_html(f"Aux côtés du directeur, {deja} :" if _LANGUE["code"] == "fr" else f"{_t('Aux côtés du directeur,')} {deja}:")}</p>' if deja else "")
            + f'<ul class="profils" data-revele-enfants>{"".join(profils)}</ul></section>')


def alternance(reglage: dict):
    """Cote des images de section : la premiere repond au haut de page, les suivantes alternent."""
    cote = "gauche" if reglage.get("cote", "droite") == "droite" else "droite"
    while True:
        yield cote
        cote = "gauche" if cote == "droite" else "droite"


def render_inner(route: str, page: dict, reglage: dict, images: dict, tarifs: dict, today: date | None,
                 avis: dict) -> str:
    gabarit = reglage.get("gabarit", "editorial")
    # Une section que la fin de page reprend (fin.note) n'est dite qu'une fois : dans la fin.
    note = (reglage.get("fin") or {}).get("note")
    sections = [s for s in page["sections"] if s["id"] != note]
    if tarifs_mod.offre_individuelle(tarifs):
        sections = avec_individuel(route, sections)
    apres = reglage.get("bande", {}).get("apres") if reglage.get("bande") else None
    morceaux = []
    if gabarit == "question":
        tuiles = "".join(render_section(s, i, tarifs, today, avis, "question") for i, s in enumerate(sections, 1))
        return f'<div class="questions" data-revele-enfants>{tuiles}</div>'
    if gabarit == "lecture":
        sommaire = "".join(f'<li><a href="#{esc(s["id"])}">{esc(sans_numero(s["title"]))}</a></li>' for s in sections)
        corps = "".join(render_section(s, i, tarifs, today, avis, "lecture") for i, s in enumerate(sections, 1))
        return (f'<div class="lecture"><nav class="lecture__sommaire" aria-label="Sommaire de la page"><p>Sur cette page</p>'
                f'<ol>{sommaire}</ol></nav><div class="lecture__texte">{corps}</div></div>')
    if gabarit == "contact":
        lignes = "".join(render_section(s, i, tarifs, today, avis, "contact") for i, s in enumerate(sections, 1))
        return f'<div class="contacts">{lignes}</div>'
    if gabarit == "etapes":
        etapes = [s for s in sections if re.match(r"^\d+\.", s["title"])]
        autres = [s for s in sections if s not in etapes]
        liste = "".join(render_section(s, i, tarifs, today, avis, "etape", figure_section(reglage, images, s["id"]))
                        for i, s in enumerate(etapes, 1))
        morceaux.append(f'<ol class="etapes">{liste}</ol>')
        if reglage.get("haut") != "chiffres":
            morceaux.append(bande_image(reglage, images, tarifs))
        cotes = alternance(reglage)
        for i, s in enumerate(autres, 1):
            figure = figure_section(reglage, images, s["id"])
            rendu = render_section(s, len(etapes) + i, tarifs, today, avis, figure=figure,
                                   cote_figure=next(cotes) if figure else "droite")
            fond = reglage.get("fonds", {}).get(s["id"])
            morceaux.append(f'<div class="fond fond--{esc(fond)}">{rendu}</div>' if fond else rendu)
        return "".join(morceaux)
    cotes = alternance(reglage)
    # Deux sections de texte qui se suivent, sans image : on les pose cote a cote plutot que d'en faire deux
    # ecrans presque vides.
    groupe: list[tuple[int, dict]] = []

    def vider() -> None:
        if len(groupe) > 1:
            cartes = "".join(render_section(s, i, tarifs, today, avis, "carte") for i, s in groupe)
            # Deux longueurs tres differentes laisseraient un trou a cote de la carte courte : on les empile.
            longueurs = [len(" ".join(s.get("paragraphs", []) + s.get("points", []))) for _, s in groupe]
            pile = " groupe--pile" if max(longueurs) > 2.5 * max(min(longueurs), 1) else ""
            morceaux.append(f'<div class="groupe groupe--{len(groupe)}{pile}">{cartes}</div>')
        elif groupe:
            morceaux.append(render_section(groupe[0][1], groupe[0][0], tarifs, today, avis))
        groupe.clear()

    fonds = reglage.get("fonds", {})
    ids = [s["id"] for s in sections]
    # Un duo : deux sections voisines de la page, dans l'ordre. Une cle mal saisie ferait disparaitre du texte publie.
    for duo in reglage.get("duos", []):
        if len(duo) != 2 or any(d not in ids for d in duo) or ids.index(duo[1]) != ids.index(duo[0]) + 1:
            raise ValueError(f"direction.json {route}: a duo names two neighbouring sections, in page order: {duo}")
        if any(d in fonds or d == apres for d in duo):
            raise ValueError(f"direction.json {route}: a duo section cannot carry a fond or a bande: {duo}")
    for sid, noms in (reglage.get("noms") or {}).items():
        texte = " ".join(_sections_par_id(page)[sid].get("paragraphs", []))
        for n in noms:
            if n["nom"] not in texte or (n.get("role") and n["role"] not in texte):
                raise ValueError(f"direction.json {route}: noms.{sid} must repeat the section text ({n['nom']})")
    if reglage.get("haut") not in (None, "texte", "parcours", "prix", "gros-plan"):
        raise ValueError(f"direction.json {route}: unknown haut {reglage.get('haut')!r}")
    if (reglage.get("haut") == "gros-plan") != bool(reglage.get("image")) and reglage.get("haut") in ("prix", "gros-plan"):
        raise ValueError(f"direction.json {route}: haut = gros-plan needs an image, haut = prix has none")
    if reglage.get("haut") == "parcours" and len(reglage.get("parcours", [])) != 1:
        raise ValueError(f"direction.json {route}: haut = parcours shows exactly one parcours")
    premiers_duos = {d[0]: d for d in reglage.get("duos", [])}
    seconds_duos = {d[1] for d in reglage.get("duos", [])}
    for i, s in enumerate(sections, 1):
        figure = figure_section(reglage, images, s["id"])
        fond = fonds.get(s["id"])
        if fond not in (None, "lavande", "prune"):
            raise ValueError(f"direction.json: unknown fond {fond}")
        avant = len(morceaux)
        if reglage.get("haut") == "parcours" and s["id"] in reglage.get("parcours", []):
            # Les arches du parcours sont en haut de page : la section garde son titre et son texte.
            s = {k: v for k, v in s.items() if k != "points"}
        if s["id"] in seconds_duos:
            continue
        if s["id"] in premiers_duos:
            vider()
            voisine = sections[i]
            cartes = (render_section(s, i, tarifs, today, avis, "duo", figure)
                      + render_section(voisine, i + 1, tarifs, today, avis, "duo", figure_section(reglage, images, voisine["id"])))
            morceaux.append(f'<div class="duo">{cartes}</div>')
            continue
        if s.get("citation"):
            vider()
            nom = s["signature"]["nom"]
            profil = next((p for x in page["sections"] for p in x.get("profils", []) if p["nom"] == nom), None)
            morceaux.append(section_mot(s, i, images, (reglage.get("portraits") or {}).get(s["id"]), profil))
        elif s.get("profils"):
            vider()
            mot = next((x for x in page["sections"] if x.get("citation")), None)
            morceaux.append(section_fondateurs(s, i, images, (reglage.get("portraits") or {}).get(s["id"]),
                                               mot["signature"]["nom"] if mot else None))
        elif s["id"] in reglage.get("parcours", []) and reglage.get("haut") != "parcours":
            vider()
            morceaux.append(render_section(s, i, tarifs, today, avis, "parcours"))
        elif not figure and not s.get("generated") and not fond:
            groupe.append((i, s))
        elif figure and s["id"] in reglage.get("pleine", []):
            vider()
            morceaux.append(render_section(s, i, tarifs, today, avis, "pleine", figure_pleine(reglage, images, s["id"])))
        else:
            vider()
            rendu = render_section(s, i, tarifs, today, avis, figure=figure, cote_figure=next(cotes) if figure else "droite")
            if "section__figure--noms" in figure:
                # Avec des noms en grand, le titre de la section passe au-dessus des deux colonnes : il mene.
                rendu = re.sub(r'(<div class="section__texte"[^>]*>)(<h2[^>]*>.*?</h2>)',
                               r'<div class="section__titre-plein" data-revele>\2</div>\1', rendu, count=1, flags=re.S)
            morceaux.append(rendu)
        if fond:
            morceaux[-1] = f'<div class="fond fond--{fond}">{morceaux[-1]}</div>'
            assert len(morceaux) > avant
        if apres and s.get("id") == apres:
            vider()
            morceaux.append(bande_image(reglage, images, tarifs))
    vider()
    return "".join(morceaux)


# --- Page complete ---------------------------------------------------------------

@functools.lru_cache(maxsize=None)
def _style(nom: str) -> str:
    """Un fichier de styles/, ou rien : un script exterieur au site n'a pas de classe a poser."""
    fichier = ROOT / "styles" / nom
    return fichier.read_text(encoding="utf-8") if fichier.is_file() else ""


def avec_sa_feuille(page_html: str) -> str:
    return feuille_mod.poser(page_html, _style("site.css"), lambda src: _style(src.split("?")[0].rsplit("/", 1)[-1]))


# Un script d'un autre auteur part avec sa notice.
SCRIPTS_SOUS_LICENCE = {"lecteur-qr.js"}


def alleger_script(texte: str) -> str:
    """Le script sans ses commentaires : ils expliquent, dans le depot, et pesaient le quart de ce que la famille telecharge.
    Seules partent les lignes qui ne sont que du commentaire ; aucune ligne de code n'est touchee."""
    lignes, dedans = [], False
    for ligne in texte.splitlines():
        nue = ligne.strip()
        if not dedans and nue.startswith("/*"):
            dedans = True
            nue = nue[2:]
        if dedans:
            if "*/" in nue:
                dedans = False
                if nue.split("*/", 1)[1].strip():
                    raise ValueError(f"Du code suit un commentaire : {ligne.strip()[:80]}")
            continue
        if nue and not nue.startswith("//"):
            lignes.append(ligne)
    if dedans:
        raise ValueError("Un commentaire n'est pas ferme")
    return "\n".join(lignes) + "\n"


def output_file(output: Path, route: str) -> Path:
    if route in ("/fr/", "/ar/", "/en/", "/es/", "/pt/"):
        return output / route.strip("/") / "index.html"
    return output / f"{route.lstrip('/')}.html"


# Les noms sous lesquels on cherche l'academie : arabe et francais (SITE-CORRECTIFS 3, directeur, 22/11/2026).
NOMS_ALTERNATIFS = ["أكاديمية الرواية", "Académie Rewayah"]


def donnees_structurees(origin: str, racine: list[str] | None = None) -> str:
    """Organisation educative et site : seulement des faits publies (M-19, M-27). Aucun avis, aucune note, aucune
    adresse e-mail (anti-spam : un robot lit ces donnees comme la page). `racine` : les langues du site, pour la page de choix
    de langue, ou Google lit le nom du site entier."""
    base = origin.rstrip("/")
    accueil = base + ("/" if racine else "/fr/")
    donnees = {
        "@context": "https://schema.org",
        "@graph": [
            {
                "@type": "EducationalOrganization",
                "@id": base + "/#organisation",
                "name": "Rewayah Academy",
                "alternateName": NOMS_ALTERNATIFS,
                "legalName": "REWAYAH ACADEMY LTD",
                "url": accueil,
                "logo": base + f"{ASSETS}/logo-horizontal.svg",
                "foundingDate": "2024-05-01",
                # Les comptes officiels de l'academie (directeur, 24/10/2026), pour la fiche de Google.
                "sameAs": [
                    "https://www.facebook.com/share/1CVee2teiN/",
                    "https://www.instagram.com/rewayahacademy/",
                    "https://www.tiktok.com/@rewayah.academy",
                    "https://x.com/rewayahA48452",
                ],
            },
            {
                "@type": "WebSite",
                "@id": base + "/#site",
                "name": "Rewayah Academy",
                "alternateName": NOMS_ALTERNATIFS,
                "url": accueil,
                "inLanguage": racine or _LANGUE["code"],
                "publisher": {"@id": base + "/#organisation"},
            },
        ],
    }
    return ('<script type="application/ld+json">'
            + json.dumps(donnees, ensure_ascii=False).replace("</", "<\\/") + "</script>")


# Les deux cours, tels que la page les montre, pour les moteurs et les assistants qui lisent ces donnees. Google n'affiche plus de
# fiche « cours » depuis juin 2025 : on n'en attend qu'une chose, un prix, un age et un rythme justes. Jamais d'avis ni de note.
NOMS_COURS = {"enfant": "Cours de Coran en ligne pour enfants et adolescents", "adulte": "Cours de Coran en ligne pour adultes"}


def donnees_cours(tarifs: dict, page: dict, origin: str) -> list[dict]:
    base, p, formules = origin.rstrip("/"), tarifs_mod.politique_affichee(tarifs), tarifs_mod.formules_editoriales()
    cours = []
    for public, prix, ages in (("enfant", p["tarifEnfantMineur"], f'{formules["enfant"]["age_min"]}-{p["ageAdulte"] - 1}'),
                               ("adulte", p["tarifAdulteMineur"], f'{p["ageAdulte"]}-')):
        minutes = formules[public]["seances_par_semaine"] * formules[public]["duree_minutes"]
        montant = {"price": f"{prix // 100}.{prix % 100:02d}", "priceCurrency": p["devise"]}
        cours.append({
            "@type": "Course", "@id": f"{base}/fr/cours#{public}", "name": _t(NOMS_COURS[public]), "description": page["description"],
            "url": base + "/fr/cours", "typicalAgeRange": ages,
            "provider": {"@type": "EducationalOrganization", "@id": base + "/#organisation", "name": "Rewayah Academy", "url": base + "/fr/"},
            "hasCourseInstance": {"@type": "CourseInstance", "courseMode": "Online", "courseSchedule": {
                "@type": "Schedule", "repeatFrequency": "Weekly", "duration": f"PT{minutes // 60}H" + (f"{minutes % 60}M" if minutes % 60 else "")}},
            "offers": {"@type": "Offer", "category": "Subscription", "url": base + "/fr/tarifs", **montant, "priceSpecification": {
                "@type": "UnitPriceSpecification", **montant, "valueAddedTaxIncluded": not p["horsTaxes"],
                "referenceQuantity": {"@type": "QuantitativeValue", "value": 1, "unitCode": "MON"}}},
        })
    return cours


def fil_ariane(route: str, page: dict, origin: str, image: str = "", tarifs: dict | None = None) -> str:
    """Fil d'Ariane (accueil, puis la page) pour les pages interieures : Google l'affiche sous le titre, surtout sur
    telephone. Jamais sur /fr/avis : aucun balisage schema.org n'accompagne les avis (decision du 19/10/2026).
    Un article porte en plus son balisage Article : l'auteur est la personne qui le signe (le directeur, 03/11/2026),
    la date est celle du fichier de contenu."""
    if route in ("/fr/", "/fr/avis"):
        return ""
    base = origin.rstrip("/")
    noms = {href: label for label, href in (*NAV, *FOOTER)}
    noms.update({"/fr/comment-ca-marche": "Comment ça marche", "/fr/academie": "L’académie", "/fr/aide": "Aide",
                 "/fr/recrutement": "Recrutement", "/fr/contact": "Contact"})
    article = route.startswith("/fr/articles/")
    chemin = [("Accueil", base + "/fr/")] + ([("Articles", base + "/fr/articles")] if article else []) + [
        (page["h1"] if article else noms.get(route) or page["h1"], base + route)]
    fil = {"@type": "BreadcrumbList", "itemListElement": [
        {"@type": "ListItem", "position": i, "name": _t(nom), "item": url} for i, (nom, url) in enumerate(chemin, 1)]}
    if article:
        organisation = {"@type": "Organization", "name": "Rewayah Academy", "url": base + "/fr/"}
        auteur = page.get("auteur")
        personne = ({"@type": "Person", "name": auteur["nom"], "jobTitle": auteur["role"][:1].upper() + auteur["role"][1:],
                     "url": base + auteur["href"], "worksFor": organisation} if auteur and auteur.get("role") else organisation)
        donnees = {"@context": "https://schema.org", "@graph": [fil, {
            "@type": "Article", "headline": page["h1"], "description": page["description"], "inLanguage": _LANGUE["code"],
            "datePublished": page["date"], "dateModified": page["date"], "image": [image],
            "mainEntityOfPage": {"@type": "WebPage", "@id": base + route},
            "author": personne, "publisher": organisation}]}
    elif route == "/fr/cours" and tarifs:
        donnees = {"@context": "https://schema.org", "@graph": [fil, *donnees_cours(tarifs, page, origin)]}
    else:
        donnees = {"@context": "https://schema.org", **fil}
    return ('<script type="application/ld+json">'
            + json.dumps(donnees, ensure_ascii=False).replace("</", "<\\/") + "</script>")


# Une page offerte aux moteurs : Google peut montrer son image en grand (sans cette mention, il choisit une vignette).
ROBOTS_OUVERT = "index,follow,max-image-preview:large"


def page_suivante() -> str:
    """La page suivante se charge des que la personne s'arrete sur son lien, ou le touche : au clic, elle est deja la. Chrome et
    Edge le font, les autres navigateurs ignorent la balise. Jamais l'application, ni un fichier, et aucun script n'y tourne d'avance."""
    ou = {"and": [{"href_matches": f"/{_LANGUE['code']}/*"}, {"not": {"href_matches": f"{ASSETS}/*"}}]}
    return ('<script type="speculationrules">'
            + json.dumps({"prefetch": [{"where": ou, "eagerness": "moderate"}]}, separators=(",", ":")) + "</script>")


# --- Apercu de partage ------------------------------------------------------------

# Ce que l'image montre, pour qui ne la voit pas ; les autres langues sont dans content/ui.<langue>.json.
ALT_PARTAGE = "Rewayah Academy : le Coran en ligne, en petite classe. Sur un ordinateur, la salle de classe : l’enseignant et trois élèves."


def image_partage(origin: str) -> str:
    """L'image de la langue en cours (partage.py la fabrique)."""
    return origin.rstrip("/") + f"{ASSETS}/{partage_mod.nom(_LANGUE['code'])}"


def balises_partage(titre: str, description: str, adresse: str, origin: str) -> str:
    """Ce que WhatsApp, Facebook et les messageries montrent d'un lien : une carte de 1200 x 630 en JPEG (elles lisent mal le
    WebP), de moins de 300 Ko, une par langue, la meme pour toutes ses pages (directeur, 06/11 ; partage.py)."""
    image = esc(image_partage(origin))
    return (
        '<meta property="og:type" content="website"><meta property="og:site_name" content="Rewayah Academy">'
        f'<meta property="og:locale" content="fr_FR"><meta property="og:title" content="{esc(titre)}">'
        f'<meta property="og:description" content="{esc(description)}"><meta property="og:url" content="{esc(adresse)}">'
        f'<meta property="og:image" content="{image}"><meta property="og:image:secure_url" content="{image}">'
        '<meta property="og:image:type" content="image/jpeg">'
        f'<meta property="og:image:width" content="{partage_mod.LARGEUR}"><meta property="og:image:height" content="{partage_mod.HAUTEUR}">'
        f'<meta property="og:image:alt" content="{esc(ALT_PARTAGE)}">'
        '<meta name="twitter:card" content="summary_large_image">'
        f'<meta name="twitter:title" content="{esc(titre)}"><meta name="twitter:description" content="{esc(description)}">'
        f'<meta name="twitter:image" content="{image}"><meta name="twitter:image:alt" content="{esc(ALT_PARTAGE)}">')


def page_indexee(route: str, page: dict, allow_indexing: bool, avis: dict | None) -> bool:
    """Production seulement, page prete et indexable ; une page vide ne s'offre pas aux moteurs (les avis tant
    qu'aucun n'est publie, le hub des articles tant qu'aucun n'est paru)."""
    if not (allow_indexing and page.get("status") == "ready" and page.get("indexable", True)):
        return False
    if route == "/fr/articles":
        return any(r not in _A_PARAITRE for r, _ in _ARTICLES)
    return route != "/fr/avis" or bool(avis and avis.get("nombre"))


def render_page(route: str, page: dict, site: dict, origin: str, allow_indexing: bool,
                tarifs: dict | None = None, today: date | None = None, avis: dict | None = None,
                direction: dict | None = None, images: dict | None = None, mot: dict | None = None,
                fondateurs: list | None = None) -> str:
    if tarifs is None:
        tarifs, _ = tarifs_mod.charger_tarifs(env={}, journal=lambda *_: None)
    if avis is None:
        avis, _ = avis_mod.charger_avis(env={}, journal=lambda *_: None)
    if direction is None or images is None:
        direction, images = load_direction(load_content()[0])
    _PAGE["mention"] = ""
    reglage = sans_dessins(direction["pages"].get(route, {}), direction)
    canonical = origin.rstrip("/") + route
    indexed = page_indexee(route, page, allow_indexing, avis)
    # En production, une page vide se tient hors de l'index mais laisse suivre ses liens vers les autres pages.
    robots = ROBOTS_OUVERT if indexed else "noindex,follow" if allow_indexing else "noindex,nofollow"
    nav_items = "".join(anchor(label, href, current=href == route) for label, href in NAV[:-1])
    connexion = anchor(NAV[-1][0], NAV[-1][1], "site-header__connexion")
    selecteur_entete = langues_mod.selecteur(_LANGUE["code"], route, _LANGUE["disponibles"])
    selecteur_pied = langues_mod.selecteur(_LANGUE["code"], route, _LANGUE["disponibles"], en_pied=True)
    contact = anchor("Nous contacter", "/fr/contact", current=route == "/fr/contact")
    footer_links = f'<li class="pied-contact pied-contact--bureau">{contact}</li>' + "".join(f"<li>{anchor(label, href, current=href == route)}</li>" for label, href in FOOTER if href.startswith('/fr/legal/') or href in ('/fr/protection-des-enfants', '/fr/accessibilite'))
    # Qui tient un papier de l'academie cherche ou le verifier : le menu du telephone et la tete du pied de page le disent.
    verifier = anchor(verifier_mod.LIBELLE, verifier_mod.ROUTE)
    pied_verifier = anchor(verifier_mod.LIBELLE, verifier_mod.ROUTE, "pied-verifier")
    discovery_links = "".join(f"<li>{anchor(label, href, current=href == route)}</li>" for label, href in (*NAV[:4], ('Comment ça marche', '/fr/comment-ca-marche'), ('L’académie', '/fr/academie'), ('Avis', '/fr/avis'), ('Aide', '/fr/aide'), ('Recrutement', '/fr/recrutement')))
    # Directeur, 23/10/2026 : les quatre adresses quittent le pied de page ; elles restent sur la page Contact (et les
    # mentions legales), que ce lien rend accessible depuis chaque page : dans « Decouvrir » sous 1100 px, en tete des
    # liens legaux au-dessus. Un seul des deux est affiche, et donc lu.
    discovery_links += f'<li class="pied-contact pied-contact--telephone">{contact}</li>'
    social_by_href = {item["href"]: item for item in site["social_links"]}
    academy_facebook = social_by_href["https://www.facebook.com/share/1CVee2teiN/"]
    academy_instagram = social_by_href["https://www.instagram.com/rewayahacademy/"]
    author_facebook = social_by_href["https://www.facebook.com/share/1D6H2EYhci/"]
    cta = bouton(page["cta"]["label"], page["cta"]["href"])
    if route == "/fr/tarifs":
        cta += (lien_fleche("Simuler mon tarif", "#tarif-simulator") +
                '<noscript><p class="price-note">Le simulateur demande JavaScript. Sans lui, les prix et les remises '
                'de cette page suffisent pour calculer le tarif de votre foyer.</p></noscript>')
    status = (
        '<p class="preview-note" role="status">Cette page est en préparation. '
        'Les éléments contractuels non vérifiés ne sont pas publiés.</p>'
        if page.get("status") == "blocked" else ""
    )
    if route == "/fr/":
        main = render_home(page, images, tarifs, cta, mot, fondateurs, avis)
        classe_page = "page-accueil"
    else:
        main = hero_interieur(route, page, reglage, images, cta, status, tarifs, today) + render_inner(route, page, reglage, images, tarifs, today, avis)
        if route in PAGES_APERCU_AVIS:
            main += apercu_avis(avis)
        fin = reglage.get("fin")
        if fin:
            # Une page qui a deja une section « inscription » (l'aide) donne un autre identifiant a sa fin.
            forme = fin.get("forme", "")
            if forme == "image" and fin.get("cote") == "gauche":
                forme = "image-gauche"
            extra = (blocs_prix(tarifs) if forme == "prix" else
                     scene(images, fin["image"], "appel__image") if forme.startswith("image") else
                     note_de_fin(_sections_par_id(page)[fin["note"]]) if forme == "note" else "")
            main += bande_finale(fin["titre"], fin["phrase"], fin.get("label", page["cta"]["label"]),
                                 fin.get("href", page["cta"]["href"]), seuil=bool(fin.get("seuil")), forme=forme, extra=extra, route=route,
                                 identifiant="fin-de-page" if 'id="inscription"' in main else "inscription")
        classe_page = "page-" + (route.strip("/").split("/", 1)[1].replace("/", "-") if "/" in route.strip("/") else "accueil")
    # Sur la page des tarifs, le simulateur est dans la page, sous la grille ; sur l'accueil, une feuille qui s'ouvre.
    en_page = route == "/fr/tarifs"
    ouverture = ('<section class="simulator simulator--page" id="tarif-simulator" aria-labelledby="simulator-title">' if en_page else
                 '<dialog class="simulator" id="tarif-simulator" aria-labelledby="simulator-title">\n'
                 '      <form method="dialog"><button class="simulator__close" aria-label="Fermer le simulateur"><svg aria-hidden="true" viewBox="0 0 24 24" width="22" height="22"><path d="M6 6l12 12M18 6 6 18" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg></button></form>')
    simulator = f'''{ouverture}
      <h2 id="simulator-title">Estimez le tarif de votre foyer</h2>
      <p>Indiquez le nombre d’élèves de votre foyer, puis l’âge de chacun, dans l’ordre d’inscription.</p>
      <div class="simulator__fields">
        <div class="simulator__champ"><label for="sim-total">Combien de personnes de votre foyer inscrivez-vous ?</label><span class="pas"><button type="button" data-pas="-1" aria-label="Un élève de moins">−</button><input type="number" inputmode="numeric" min="1" step="1" value="1" id="sim-total"><button type="button" data-pas="1" aria-label="Un élève de plus">+</button></span></div>
        <label{"" if tarifs_mod.choix_de_paiement(tarifs) else " hidden"}>Paiement <select id="sim-paiement"></select></label>
        <label>Parrainage <input type="checkbox" id="sim-parrainage"></label>
      </div>
      <div class="simulator__fields" id="sim-students"></div>
      <div class="simulator__cote">
      <div class="simulator__result" role="status" aria-live="polite" aria-atomic="true" id="sim-result"><p>Le simulateur demande JavaScript.</p></div>
      <script type="application/json" id="tarifs-data">{tarifs_mod.donnees_simulateur(tarifs)}</script>
      <p class="simulator__note">Prix pour un mois complet.</p>
      {note_place(INSCRIPTION)}
      <a class="cta" href="/connexion">Commencer mon inscription</a>
      </div>
    {"</section>" if en_page else "</dialog>"}''' if route in ("/fr/", "/fr/tarifs") else ""
    if en_page:
        # Le simulateur suit les deux prix du haut : on estime son foyer juste apres avoir lu le prix.
        fin_haut = main.index("</section>", main.index("entete-page--haut-prix")) + len("</section>")
        individuel = carte_individuel(tarifs, niveau=2)
        individuel = f'<section class="section-individuel">{individuel}</section>' if individuel else ""
        main = main[:fin_haut] + simulator + individuel + main[fin_haut:]
        simulator = ""
    meta_partage = balises_partage(page["title"], page["description"], canonical, origin)
    jsonld = donnees_structurees(origin) if route == "/fr/" else fil_ariane(route, page, origin, image_partage(origin), tarifs)
    ambiance = direction.get("ambiance", "clair")
    jour = teinte_jour(direction)
    if ambiance == "violet":
        tete_couleurs = ('<meta name="color-scheme" content="light">\n'
                         '  <meta name="theme-color" content="#F7F5FE">') if jour else (
                        '<meta name="color-scheme" content="dark">\n'
                         '  <meta name="theme-color" content="#6538E4">')
        # Le halo qui suit la souris, puis l'arche geante de fond (directeur, 03/11/2026) : deux calques decoratifs.
        halo = ('<div class="halo" aria-hidden="true"></div><div class="fond-arche" aria-hidden="true"></div>'
                '<div class="fond-lumiere" aria-hidden="true"></div>')
    else:
        tete_couleurs = ('<meta name="color-scheme" content="light dark">\n'
                         '  <meta name="theme-color" content="#FFFFFF" media="(prefers-color-scheme: light)">\n'
                         '  <meta name="theme-color" content="#16161E" media="(prefers-color-scheme: dark)">')
        halo = ""
    return masquer_courriels(f'''<!doctype html>
<html lang="fr" data-ambiance="{esc(ambiance)}"{' data-teinte="jour"' if jour else ''}>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  {tete_couleurs}
  <meta name="robots" content="{robots}">
  <meta name="description" content="{esc(page['description'])}">
  <link rel="canonical" href="{esc(canonical)}">
  {meta_partage}
  <script>document.documentElement.classList.add('js');setTimeout(function(){{if(!window.__mv)document.documentElement.classList.remove('js')}},2500)</script>
  <script>{SCRIPT_REF}</script>{script_passage()}
  <link rel="preload" href="{ASSETS}/dm-sans-latin.woff2" as="font" type="font/woff2" crossorigin>
  <link rel="stylesheet" href="{ASSETS}/site.css">
  <script src="{ASSETS}/motion.js" defer></script>
  <script src="{ASSETS}/site.js" defer></script>
  {page_suivante()}
  {avis_mod.script_replier(ASSETS) if avis and route in PAGES_AVIS_DIRECT else ""}
  {avis_mod.bloc_direct(avis, _AVIS_SOURCE["v"], ASSETS) if avis and route in PAGES_AVIS_DIRECT else ""}
  <link rel="icon" type="image/svg+xml" href="{ASSETS}/symbole.svg">
  <link rel="apple-touch-icon" href="{ASSETS}/apple-touch-icon.png">
  <meta name="application-name" content="Rewayah Academy">
  <meta name="apple-mobile-web-app-title" content="Rewayah">
  <title>{esc(page['title'])}</title>
  {jsonld}
</head>
<body class="{esc(classe_page)}">
  {halo}
  <a class="skip-link" href="#contenu">Aller au contenu</a>
  <header class="site-header" data-entete>
    <div class="site-header__inner">
      <a class="brand site-header__brand" href="/fr/" aria-label="Rewayah Academy, accueil">{logo_entete(ambiance, jour)}</a>
      <nav class="site-nav" aria-label="Navigation principale">{nav_items}</nav>
      {connexion}{selecteur_entete}<a class="site-header__inscription" href="/connexion">S’inscrire</a>
      <details class="mobile-menu"><summary><span class="mobile-menu__libelle sr-only">Menu</span><span class="mobile-menu__icone" aria-hidden="true"></span></summary><nav aria-label="Navigation mobile">{nav_items}{verifier}{anchor(NAV[-1][0], NAV[-1][1])}</nav></details>
    </div>
  </header>
  <main class="site-main" id="contenu">
    {main}
  </main>
  {simulator}
  <footer class="site-footer"><div class="pied-calques" aria-hidden="true"><div class="pied-carte"><span class="pied-carte__points"></span></div><span class="pied-symbole"></span></div><div class="site-footer__inner">
     <div class="footer-identity"><a class="brand" href="/fr/" aria-label="Rewayah Academy, accueil"><img src="{ASSETS}/{LOGO["horizontal-encre"][0] if jour else "logo-horizontal-white.svg"}" width="1027" height="287" alt=""></a><p class="pied-accroche">{esc(PIED_ACCROCHE)}</p>{pied_verifier}</div>
    <details class="pied-volet pied-volet--liens" open><summary class="footer-title">Découvrir</summary><nav aria-label="Découvrir Rewayah"><ul>{discovery_links}</ul></nav></details>
    <details class="pied-volet pied-volet--legal" open><summary class="footer-title">Informations légales</summary><div class="pied-legal"><nav class="footer-legal" aria-label="Navigation légale"><ul>{footer_links}</ul></nav>
      <div class="pied-societe"><p><span>REWAYAH ACADEMY LTD</span> <span>Institution immatriculée au Royaume-Uni, n°\u00a016624644</span></p><address><span>71-75 Shelton Street</span> <span>Covent Garden, London</span> <span>WC2H 9JQ, Royaume-Uni</span></address><p>{anchor(academy_facebook['label'], academy_facebook['href'])}</p><p>{anchor(academy_instagram['label'], academy_instagram['href'])}</p><p>{anchor(author_facebook['label'], author_facebook['href'])}</p><p class="pied-credit"><span>{esc(site['author_credit'])}</span></p></div></div></details>
    {selecteur_pied}<p class="footer-bottom"><span>{esc(site['author_credit'])}</span></p>
  </div></footer>
</body>
</html>
''')


COPIED_ASSETS = {".svg", ".png", ".webp", ".jpg", ".woff2", ".txt", ".webm", ".mp4"}
# Les polices des citations arabes des articles : les fichiers du Complexe du Roi Fahd (KFGQPC) que l'application emploie
# deja (assets/fonts du depot), copies octet pour octet avec leur licence. Celle-ci permet d'utiliser, de copier et de
# distribuer, jamais de modifier : ni sous-ensemble, ni conversion en woff2.
POLICES_CITATIONS = ("UthmanicHafs-v-3.0.ttf", "LICENSE-UthmanicHafs.txt",
                     "UthmanTahaNaskh-Regular.otf", "LICENSE-UthmanTahaNaskh.txt")
POLICES_DEPOT = ROOT.parent / "assets" / "fonts"


def charger_pages_langue(langue: str, pages_fr: dict[str, dict]) -> dict[str, dict]:
    """Les pages d'une autre langue : memes routes que le francais (en cles), memes sections (memes identifiants, dans le
    meme ordre) : une langue n'existe que complete, jamais de page a moitie traduite. Un article a paraitre, absent du
    francais de cette construction, l'est aussi ici (sa page et les liens qui y menent)."""
    data = langues_mod.remplir(json.loads(langues_mod.fichier_pages(langue).read_text(encoding="utf-8"), object_pairs_hook=_unique_object), langue)
    toutes = data.get("pages")
    if not isinstance(toutes, dict):
        raise ValueError(f"pages.{langue}.json needs a pages object")
    retires = {r for r in toutes if r not in pages_fr}
    inconnues = {r for r in retires if not r.startswith("/fr/articles/")}
    if inconnues:
        raise ValueError(f"pages.{langue}.json : routes inconnues du francais : {sorted(inconnues)}")
    pages = sans_articles_a_paraitre(toutes, retires)
    manquantes = sorted(set(pages_fr) - set(pages))
    if manquantes:
        raise ValueError(f"pages.{langue}.json : pages non traduites : {manquantes}")
    for route, page_fr in pages_fr.items():
        ids_fr = [sec.get("id") for sec in page_fr["sections"]]
        ids = [sec.get("id") for sec in pages[route]["sections"]]
        if ids != ids_fr:
            raise ValueError(f"pages.{langue}.json {route} : sections {ids} au lieu de {ids_fr}")
    # Les textes arabes originaux des versets et des hadiths (citations_arabes) sont les memes dans toutes les langues, mot pour
    # mot, a la legende pres : on ne retraduit jamais un verset ni un hadith.
    for route, page_fr in pages_fr.items():
        for sec_fr, sec in zip(page_fr["sections"], pages[route]["sections"]):
            blocs_fr = [{k: v for k, v in bloc.items() if k != "legende"} for bloc in sec_fr.get("citations_arabes", [])]
            blocs = [{k: v for k, v in bloc.items() if k != "legende"} for bloc in sec.get("citations_arabes", [])]
            if blocs != blocs_fr:
                raise ValueError(f"pages.{langue}.json {route}#{sec.get('id')} : les citations arabes doivent etre celles du francais, mot pour mot")
            if len(sec.get("paragraphs", [])) != len(sec_fr.get("paragraphs", [])):
                raise ValueError(f"pages.{langue}.json {route}#{sec.get('id')} : meme nombre de paragraphes que le francais")
    return {route: pages[route] for route in pages_fr}


def build(output: Path, origin: str, allow_indexing: bool, tarifs: dict | None = None,
          env: dict[str, str] | None = None, today: date | None = None, avis: dict | None = None,
          parution: date | None = None) -> None:
    """allow_indexing : la construction de production seulement (voir main) ; un apercu reste noindex.
    parution : le jour qui decide quels articles sont parus (par defaut today, sinon le jour de la construction)."""
    if tarifs is None:
        # Lecture a la construction seulement : le HTML produit ne contient ni adresse ni cle.
        tarifs, _origine = tarifs_mod.charger_tarifs(env=env)
    poser_valeurs(tarifs)
    if avis is None:
        avis, _origine_avis = avis_mod.charger_avis(env=env)
    _AVIS_SOURCE["v"] = avis_mod.source_directe(env)
    if _AVIS_SOURCE["v"] is None and (env if env is not None else os.environ).get("SUPABASE_URL"):
        print("Avis en direct : coupés (adresse non https ou clé qui n'est pas la clé publiable) ; la page garde les avis de la construction.")
    if tarifs_mod.politique_affichee(tarifs)["essaiActif"]:
        raise ValueError("Les textes du site disent « pas d'essai » : la politique publiée porte un essai actif")
    parsed = urlparse(origin)
    if parsed.scheme != "https" or not parsed.netloc or parsed.path not in ("", "/"):
        raise ValueError("Canonical origin must be an HTTPS origin")
    pages, site = load_content()
    contenu = pages  # tout le contenu, articles a paraitre compris : la direction artistique les connait deja
    # Parution programmee : en production, un article date apres le jour de la construction n'existe pas encore (sa page,
    # sa carte du hub, sa place dans le plan du site et les liens qui y menent attendent la premiere construction de ce
    # jour-la) ; un apercu le garde, marque « à paraître ». Le jour est celui du serveur de construction (UTC).
    jour = parution or today or date.today()
    a_paraitre = {r for r, p in pages.items() if article_a_paraitre(r, p, jour)}
    if allow_indexing:
        pages = sans_articles_a_paraitre(pages, a_paraitre)
        a_paraitre = set()
    _A_PARAITRE.clear()
    _A_PARAITRE.update(a_paraitre)
    # Le hub liste les articles du plus recent au plus ancien (a date egale : l'ordre du fichier de contenu).
    _ARTICLES[:] = sorted(((r, p) for r, p in pages.items() if r.startswith("/fr/articles/")),
                          key=lambda article: article[1]["date"], reverse=True)
    direction, images = load_direction(contenu)
    # Le mot du directeur (page Academie) : l'accueil en reprend une phrase, signee, a cote de sa photo.
    mot = next((s for p in pages.values() for s in p["sections"] if s.get("citation")), None)
    # Les deux autres fondateurs (page Academie), avec leur portrait : l'accueil les montre a cote du directeur.
    profils = next((s["profils"] for p in pages.values() for s in p["sections"] if s.get("profils")), [])
    portraits_f = (direction["pages"].get("/fr/academie", {}).get("portraits") or {}).get("fondateurs") or {}
    deja = mot["signature"]["nom"] if mot else None
    fondateurs = [(f["nom"], f["role"], portraits_f[f["nom"]]) for f in profils if f["nom"] != deja and f["nom"] in portraits_f]
    disponibles = langues_mod.langues_construites(allow_indexing)
    pages_par_langue: dict[str, dict[str, dict]] = {"fr": pages}
    for langue in disponibles[1:]:
        pages_par_langue[langue] = charger_pages_langue(langue, pages)
    _LANGUE["disponibles"] = disponibles
    for langue in disponibles:
        pages_l = pages_par_langue[langue]
        _LANGUE["code"] = langue
        tarifs_mod.LANGUE = langue
        avis_mod.LANGUE = langue
        _UI.clear()
        _UI.update(langues_mod.textes_code(langue))
        if langue != "fr":
            _ARTICLES[:] = sorted(((r, p) for r, p in pages_l.items() if r.startswith("/fr/articles/")),
                                  key=lambda article: article[1]["date"], reverse=True)
        mot_l = next((s for p in pages_l.values() for s in p["sections"] if s.get("citation")), None) if langue != "fr" else mot
        profils_l = next((s["profils"] for p in pages_l.values() for s in p["sections"] if s.get("profils")), []) if langue != "fr" else profils
        deja_l = mot_l["signature"]["nom"] if mot_l else None
        _NOMS_FR.clear()
        if langue != "fr":
            _alias_noms(pages, pages_l)
        fondateurs_l = [(f["nom"], f["role"], portraits_f[_NOMS_FR.get(f["nom"], f["nom"])]) for f in profils_l
                        if f["nom"] != deja_l and _NOMS_FR.get(f["nom"], f["nom"]) in portraits_f]
        for route, page in pages_l.items():
            destination = output_file(output, langues_mod.route_langue(route, langue))
            destination.parent.mkdir(parents=True, exist_ok=True)
            rendu = render_page(route, page, site, origin, allow_indexing, tarifs, today, avis, direction, images, mot_l, fondateurs_l)
            if langue != "fr":
                rendu = langues_mod.traduire_noeuds(rendu, _UI, _MANQUES.setdefault(langue, set()), langue)
            rendu = langues_mod.localiser(rendu, langue, route, origin, disponibles, allow_indexing)
            if langues_mod.DIRECTION.get(langue) == "rtl":
                # Logo de droite a gauche : symbole a droite, nom a sa gauche (traces officiels deplaces, logo_rtl.py).
                rendu = re.sub(r'(logo-horizontal(?:-ink|-white)?)\.svg"', r'\1-rtl.svg"', rendu)
            destination.write_text(avec_sa_feuille(typographie_finale(rendu)), encoding="utf-8")
    _LANGUE["code"] = "fr"
    tarifs_mod.LANGUE = "fr"
    avis_mod.LANGUE = "fr"
    _UI.clear()
    rapport = os.environ.get("RA_MANQUES")
    if rapport:
        Path(rapport).write_text(json.dumps({l: sorted(v) for l, v in _MANQUES.items()}, ensure_ascii=False, indent=1), encoding="utf-8")
    for l, v in _MANQUES.items():
        print(f"Langue {l} : {len(v)} phrases du code sans traduction (RA_MANQUES=fichier.json pour la liste)")
    assets_out = output / "fr" / "assets"
    assets_out.mkdir(parents=True, exist_ok=True)
    sources = []
    for source_dir in (ROOT / "assets", ROOT / "styles"):
        if source_dir.exists():
            for source in source_dir.iterdir():
                allowed = COPIED_ASSETS if source_dir.name == "assets" else {".css", ".js"}
                if source.is_file() and source.suffix.lower() in allowed:
                    sources.append(source)
    sources += [POLICES_DEPOT / nom for nom in POLICES_CITATIONS]
    # Un dossier de sortie reutilise ne garde pas un fichier retire (illustration re-exportee, police supprimee).
    publies = {source.name for source in sources}
    for ancien in assets_out.iterdir():
        if ancien.is_file() and ancien.name not in publies:
            ancien.unlink()
    for source in sources:
        if source.suffix == ".js" and source.name not in SCRIPTS_SOUS_LICENCE:
            (assets_out / source.name).write_text(alleger_script(source.read_text(encoding="utf-8")), encoding="utf-8")
        else:
            shutil.copy2(source, assets_out / source.name)
    if not (assets_out / "site.css").exists():
        raise ValueError("Missing site-public/styles/site.css")
    for langue in disponibles:
        for route in pages_par_langue[langue]:
            if not output_file(output, langues_mod.route_langue(route, langue)).exists():
                raise AssertionError(f"Route was not built: {langues_mod.route_langue(route, langue)}")
    sitemap_urls = [(route, langue, page.get("date")) for langue in disponibles for route, page in pages_par_langue[langue].items()
                    if page_indexee(route, page, allow_indexing, avis)]
    # Chaque url liste toutes ses versions, elle-meme comprise, avec un x-default (Google, versions localisees).
    multilingue = len(disponibles) > 1
    sitemap = ('<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"'
               + (' xmlns:xhtml="http://www.w3.org/1999/xhtml"' if multilingue else "") + '>') + ''.join(
        f'<url><loc>{esc(origin.rstrip("/") + langues_mod.route_langue(route, langue))}</loc>'
        + (f'<lastmod>{esc(date_mise_a_jour)}</lastmod>' if date_mise_a_jour else '')
        + (langues_mod.alternates_plan(route, disponibles, origin) if multilingue else "") + '</url>'
        for route, langue, date_mise_a_jour in sitemap_urls) + '</urlset>'
    if multilingue and allow_indexing:   # la racine : la page de choix de langue
        sitemap = sitemap.replace("</urlset>", f'<url><loc>{esc(origin.rstrip("/"))}{ROUTE_CHOIX_LANGUE}</loc></url></urlset>')
    (output / "sitemap.xml").write_text(sitemap, encoding="utf-8")
    (output / "robots.txt").write_text(
        f"User-agent: *\n{'Allow: /' if allow_indexing else 'Disallow: /'}\n"
        + (f"Sitemap: {origin.rstrip('/')}/sitemap.xml\n" if allow_indexing else ""),
        encoding="utf-8",
    )
    (output / "404.html").write_text(typographie_finale(page_introuvable(direction, disponibles)), encoding="utf-8")
    (output / "fr" / "courriels").mkdir(parents=True, exist_ok=True)
    (output / "fr" / "courriels" / "desinscription.html").write_text(avec_sa_feuille(page_desinscription(direction)), encoding="utf-8")
    for langue in disponibles:
        (output / langue).mkdir(parents=True, exist_ok=True)
        (output / langue / "verifier.html").write_text(
            verifier_mod.page(langue, disponibles, verifier_mod.source_verification(_AVIS_SOURCE["v"]), ASSETS), encoding="utf-8")
    multi = len(disponibles) > 1
    if multi:
        (output / "langue.html").write_text(avec_sa_feuille(page_choix_langue(disponibles, pages_par_langue, origin, allow_indexing, direction)), encoding="utf-8")
    config_path = output / "vercel.json"
    config = json.loads(config_path.read_text(encoding="utf-8")) if config_path.exists() else {}
    # Vercel's documented negative-lookahead syntax leaves unknown /fr paths
    # unmatched, so its static 404.html handles them instead of Flutter. Same for
    # /.well-known/ (kept on the site host): an absent file is a 404, not the app.
    langues_servies = disponibles[0] if len(disponibles) == 1 else "(?:" + "|".join(disponibles) + ")"
    fallback = {"source": rf"/:path((?!{langues_servies}(?:/|$)|\.well-known/).*)", "destination": "/index.html"}
    config["rewrites"] = [
        {"source": langues_mod.route_langue(route, langue).rstrip("/") or "/",
         "destination": "/" + str(output_file(Path(), langues_mod.route_langue(route, langue))).replace("\\", "/")}
        for langue in disponibles for route in sorted(pages_par_langue[langue])
    ] + [{"source": f"/{langue}/", "destination": f"/{langue}/index.html"} for langue in disponibles] + [
         {"source": ROUTE_DESINSCRIPTION, "destination": "/fr/courriels/desinscription.html"},
         *({"source": f"/{langue}/verifier", "destination": verifier_mod.adresse(langue)} for langue in disponibles),
         *([{"source": ROUTE_CHOIX_LANGUE, "destination": "/langue.html"},
            ] if multi else []), fallback]
    config["redirects"] = aiguillage_domaine(tuple(disponibles))
    config["headers"] = [*config.get("headers", []), *entetes_domaine(tuple(disponibles))]
    config_path.write_text(json.dumps(config, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Built {len(pages)} public routes in {output}")


# Page de desinscription des e-mails : hors pages.json (ni index, ni plan du site, ni navigation). Le lien de l'e-mail
# porte un jeton ; jamais de desinscription sur un simple GET (les scanners de liens l'ouvrent) : la page propose un
# bouton qui envoie le jeton en POST a la fonction, laquelle repond 303 vers cette page (?etat=ok&categorie=... ou ?etat=invalide).
# Le site n'a pas de CSP : aucun form-action a completer.
ROUTE_DESINSCRIPTION = "/fr/courriels/desinscription"
FONCTION_DESINSCRIPTION = "https://gggmtelinlpseweouyav.supabase.co/functions/v1/courriel-desinscription"


# Racine du site quand plusieurs langues existent (SITE-CORRECTIFS 4, directeur, 22/11/2026) : chacun arrive tout de suite dans la
# langue de son navigateur. Le serveur s'en charge (aiguillage_domaine lit la langue demandee) ; /langue ne recoit que les
# autres : une langue que le site ne parle pas (le script prend la suivante qu'il parle, sinon le francais), ou un robot, qui
# n'annonce aucune langue. Le robot de Google affiche les pages en anglais des Etats-Unis : quand le script le redirigeait, Google
# retenait l'accueil anglais, meme pour une famille francaise (constate le 23/12/2026). Le script ne bouge donc plus quand la
# premiere langue est servie : les cinq liens restent, toujours dans le HTML, marques x-default.
ROUTE_CHOIX_LANGUE = "/langue"
CHOISIR = {"fr": "Choisissez votre langue", "ar": "اختاروا لغتكم", "en": "Choose your language",
           "es": "Elija su idioma", "pt": "Escolha o seu idioma"}
# Les langues du navigateur, dans l'ordre de preference de la personne : la premiere qu'on sert l'emporte.
SCRIPT_CHOIX_LANGUE = (
    "(function(){var d=document.documentElement;"
    "try{var L=%s,l=navigator.languages&&navigator.languages.length?navigator.languages:[navigator.language||'fr'],c='fr';"
    "for(var i=0;i<l.length;i++){var k=String(l[i]).toLowerCase().split('-')[0];if(L.indexOf(k)>-1){if(!i)return;c=k;break}}"
    "d.classList.add('auto');location.replace('/'+c+'/'+location.search)}catch(e){}"
    "setTimeout(function(){d.classList.remove('auto')},2500)})();")


def page_choix_langue(disponibles: list[str], pages_par_langue: dict, origin: str, allow_indexing: bool, direction: dict) -> str:
    base = origin.rstrip("/")
    ambiance = direction.get("ambiance", "clair")
    jour = teinte_jour(direction)
    logo = LOGO["horizontal"][0] if jour else "logo-horizontal-white.svg"
    attribut_teinte = ' data-teinte="jour"' if jour else ""
    alternates = "".join(f'<link rel="alternate" hreflang="{l}" href="{base}/{l}/">' for l in disponibles)
    alternates += f'<link rel="alternate" hreflang="x-default" href="{base}{ROUTE_CHOIX_LANGUE}">'
    consignes = "".join(f'<span lang="{l}" dir="{langues_mod.DIRECTION[l]}">{html.escape(CHOISIR[l])}</span>' for l in disponibles)
    cartes = "".join(
        f'<li><a class="choix-langue__lien" href="/{l}/" hreflang="{l}" lang="{l}" dir="{langues_mod.DIRECTION[l]}">'
        f'{langues_mod.NOMS[l]}</a></li>'
        for l in disponibles)
    accueil = pages_par_langue["fr"]["/fr/"]
    description = accueil["description"]
    script = SCRIPT_CHOIX_LANGUE % json.dumps(disponibles)
    return (
        f'<!doctype html><html lang="fr" data-ambiance="{esc(ambiance)}"{attribut_teinte}><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width, initial-scale=1">'
        '<meta name="color-scheme" content="light"><meta name="theme-color" content="#F7F5FE">'
        f'<meta name="robots" content="{ROBOTS_OUVERT if allow_indexing else "noindex,nofollow"}">'
        f'<link rel="canonical" href="{base}{ROUTE_CHOIX_LANGUE}">{alternates}'
        f'<meta name="description" content="{html.escape(description, quote=True)}">'
        # WhatsApp et Facebook n'annoncent aucune langue : c'est cette page qu'ils lisent quand quelqu'un envoie rewayahacademy.com.
        f'{balises_partage(accueil["title"], description, base + ROUTE_CHOIX_LANGUE, origin)}'
        f'<link rel="icon" type="image/svg+xml" href="{ASSETS}/symbole.svg"><link rel="apple-touch-icon" href="{ASSETS}/apple-touch-icon.png">'
        f'<link rel="preload" href="{ASSETS}/noto-sans-arabic-site.woff2" as="font" type="font/woff2" crossorigin>'
        f'<link rel="stylesheet" href="{ASSETS}/site.css">'
        f'<script>{script}</script>'
        # Pour Google, la racine du domaine mene ici : c'est la qu'il lit le nom du site.
        f'{donnees_structurees(origin, disponibles)}'
        f'<title>Rewayah Academy | {NOMS_ALTERNATIFS[0]}</title></head><body class="page-choix-langue">'
        '<main class="choix-langue" id="contenu">'
        f'<img class="choix-langue__logo" src="{ASSETS}/{logo}" width="1027" height="287" alt="Rewayah Academy">'
        f'<h1 class="choix-langue__titre">{consignes}</h1>'
        f'<ul class="choix-langue__liste">{cartes}</ul>'
        '</main></body></html>')


def page_etat(titre: str, classe: str, direction: dict, contenu: str, script: str = "") -> str:
    """Page d'etat autonome (introuvable, desinscription) : fond de l'ambiance, logo, texte, et la porte du logo en contour."""
    ambiance = direction.get("ambiance", "clair")
    jour = teinte_jour(direction)
    couleurs = ('<meta name="color-scheme" content="light"><meta name="theme-color" content="#F7F5FE">' if jour
                else '<meta name="color-scheme" content="dark"><meta name="theme-color" content="#6538E4">' if ambiance == "violet"
                else '<meta name="color-scheme" content="light dark">')
    logo = LOGO["horizontal"][0] if jour else "logo-horizontal-white.svg"
    attribut_teinte = ' data-teinte="jour"' if jour else ""
    return (
        f'<!doctype html><html lang="fr" data-ambiance="{esc(ambiance)}"{attribut_teinte}><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width, initial-scale=1">'
        f'{couleurs}<meta name="robots" content="noindex,nofollow">'
        f'<link rel="stylesheet" href="{ASSETS}/site.css">'
        f'<title>{esc(titre)}</title></head><body class="{classe}">'
        '<main class="etat" id="contenu"><a class="etat__marque" href="/fr/" aria-label="Rewayah Academy, accueil">'
        f'<img src="{ASSETS}/{logo}" width="1027" height="287" alt=""></a>'
        f'{contenu}<img class="etat__ornement" src="{ASSETS}/ornement-contour.svg" width="494" height="777" alt=""></main>{script}</body></html>')


# Titre, grand titre, phrase, et les deux gestes.
INTROUVABLE = {
    "fr": ("Page introuvable | Rewayah Academy", "Cette page est introuvable.",
           "Cette porte reste fermée : l’adresse a changé, ou la page n’existe plus. Revenez à l’accueil, ou consultez l’aide : "
           "nous vous y guidons.", "Retour à l’accueil", "Consulter l’aide"),
    "ar": ("الصفحة غير موجودة | أكاديمية الرواية", "لم نجد هذه الصفحة.",
           "هذا الباب مغلق: ربما تغيّر العنوان، أو لم تعد الصفحة موجودة. عودوا إلى الصفحة الرئيسية، أو افتحوا صفحة المساعدة تجدوا فيها "
           "ما يرشدكم.", "الصفحة الرئيسية", "المساعدة"),
    "en": ("Page not found | Rewayah Academy", "We can’t find this page.",
           "This door stays closed: the address may have changed, or the page is no longer here. Go back to the home page, or open "
           "the help page and we’ll point you the right way.", "Back to home", "Get help"),
    "es": ("Página no encontrada | Rewayah Academy", "No encontramos esta página.",
           "Esta puerta sigue cerrada: la dirección ha cambiado o la página ya no existe. Vuelva al inicio o abra la ayuda; "
           "allí le orientamos.", "Volver al inicio", "Abrir la ayuda"),
    "pt": ("Página não encontrada | Rewayah Academy", "Não encontrámos esta página.",
           "Esta porta continua fechada: o endereço mudou ou a página já não existe. Volte à página inicial ou abra a ajuda; "
           "lá indicamos-lhe o caminho.", "Voltar ao início", "Abrir a ajuda"),
}


def page_introuvable(direction: dict, disponibles: list[str]) -> str:
    """Vercel ne sert qu'un fichier 404.html pour tout le site : la page est en francais, et un petit script la met dans la langue
    du debut de l'adresse (/ar/...). Elle garde la feuille entiere du site, puisque sa langue change une fois ouverte."""
    titre, grand, phrase, accueil, aide = INTROUVABLE["fr"]
    autres = {l: {"s": langues_mod.DIRECTION[l], "t": INTROUVABLE[l]} for l in disponibles if l != "fr"}
    script = ("<script>(function(){var l=location.pathname.split('/')[1],x=" + json.dumps(autres, ensure_ascii=False).replace("</", "<\\/") + "[l];"
              "if(!x)return;var d=document,q=function(s){return d.querySelector(s)};d.documentElement.lang=l;d.documentElement.dir=x.s;"
              "d.title=x.t[0];q('h1').textContent=x.t[1];q('.etat__texte p').textContent=x.t[2];"
              "[['.cta','/',3],['.cta--secondary','/aide',4]].forEach(function(b){var a=q(b[0]);a.textContent=x.t[b[2]];a.href='/'+l+b[1]});"
              "q('.etat__marque').href='/'+l+'/';q('.etat__marque').setAttribute('aria-label',x.t[0].split(' | ')[1]);"
              "if(x.s==='rtl')q('.etat__marque img').src=q('.etat__marque img').src.replace('.svg','-rtl.svg')})()</script>") if autres else ""
    return page_etat(titre, "page-404", direction,
                     f'<div class="etat__texte"><h1>{grand}</h1><p>{phrase}</p>'
                     f'<div class="action-row"><a class="cta" href="/fr/">{accueil}</a>'
                     f'<a class="cta cta--secondary" href="/fr/aide">{aide}</a></div></div>', script)


def page_desinscription(direction: dict) -> str:
    etats = (
        '<div data-etat="confirmer" hidden><h1>Ne plus recevoir ces e-mails&nbsp;?</h1>'
        '<p>Vous ne recevrez plus les e-mails de cette catégorie. Les messages liés à votre compte, vos classes '
        'et vos factures continuent d’arriver.</p>'
        f'<form class="action-row" method="post" action="{esc(FONCTION_DESINSCRIPTION)}">'
        '<input type="hidden" name="jeton" value=""><button class="cta" type="submit">Ne plus recevoir ces e-mails</button>'
        '<a class="cta cta--secondary" href="/fr/">Garder mes e-mails</a></form></div>'
        '<div data-etat="ok" hidden><h1>C’est fait.</h1>'
        '<p>Vous ne recevrez plus les e-mails «&nbsp;<span data-categorie>de cette catégorie</span>&nbsp;». '
        'Les messages liés à votre compte, vos classes et vos factures continuent d’arriver.</p>'
        '<div class="action-row"><a class="cta" href="/fr/">Retour à l’accueil</a></div></div>'
        '<div data-etat="invalide" hidden><h1>Ce lien n’est plus valable.</h1>'
        '<p>Il a expiré, ou nous ne le reconnaissons pas. Écrivez-nous depuis la page Contact : nous ferons le nécessaire.</p>'
        '<div class="action-row"><a class="cta" href="/fr/contact">Nous contacter</a>'
        '<a class="cta cta--secondary" href="/fr/">Retour à l’accueil</a></div></div>'
    )
    neutre = (
        '<div data-etat="neutre"><h1>Désinscription des e-mails</h1>'
        '<p>Cette page enregistre le choix de ne plus recevoir une catégorie d’e-mails ; elle a besoin de '
        'JavaScript pour lire votre lien. Sans lui, écrivez-nous depuis la page Contact. '
        'Les messages liés à votre compte, vos classes et vos factures continuent d’arriver.</p>'
        '<div class="action-row"><a class="cta" href="/fr/contact">Nous contacter</a>'
        '<a class="cta cta--secondary" href="/fr/">Retour à l’accueil</a></div></div>'
    )
    # Etat lu dans l'adresse : ?etat=ok&categorie=… / ?etat=invalide / ?jeton=… (a confirmer) ; sans rien : invalide.
    # La categorie passe par textContent, jamais par du HTML ; le jeton quitte l'adresse affichee des qu'il est recopie.
    script = (
        '<script>(function(){var q=new URLSearchParams(location.search),e=q.get("etat"),j=q.get("jeton"),d=document,'
        'k=e==="ok"?"ok":e==="invalide"?"invalide":j?"confirmer":"invalide",c=d.querySelector("[data-categorie]");'
        'd.querySelectorAll("[data-etat]").forEach(function(n){n.hidden=n.dataset.etat!==k});'
        'd.documentElement.dataset.etat=k;'
        'if(k==="ok"){var t=(q.get("categorie")||"").slice(0,80);if(t&&c)c.textContent=t}'
        'if(k==="confirmer"){d.querySelector("input[name=jeton]").value=j.slice(0,200);'
        'if(history.replaceState)history.replaceState(null,"",location.pathname)}'
        'd.title=(k==="ok"?"E-mails désactivés":"Désinscription des e-mails")+" | Rewayah Academy"})()</script>')
    return page_etat("Désinscription des e-mails | Rewayah Academy", "page-desinscription", direction,
                     f'<div class="etat__texte">{etats}{neutre}</div>', script)


def _hote(nom: str) -> list[dict]:
    return [{"type": "host", "value": nom}]


def aiguillage_domaine(langues: tuple[str, ...] = ("fr",)) -> list[dict]:
    """Qui va ou (directeur, 23/10/2026, usage courant des sites et de leurs applications) :
    - rewayahacademy.com : le site public ; sa racine mene a l'accueil /fr/ (redirection temporaire : une autre
      langue pourra s'y ajouter) ; tout autre chemin (/connexion, un ancien lien de l'application) part sur app. ;
    - app.rewayahacademy.com : l'application et sa PWA ; une page du site demandee la renvoie au site ;
    - www. renvoie au domaine nu.
    Ces regles ne jouent que sur ces trois noms : un apercu et l'alias vercel.app servent tout comme avant, ce qui
    garde les controles du workflow (racine, reecriture SPA, wasm) inchanges."""
    site, app = _hote(DOMAINE_SITE), _hote(DOMAINE_APP)
    # Vercel compile ces sources en mode strict : `:path*` ne prend pas un « / » seul apres son prefixe ; `(.*)` si.
    # Une langue pas encore en ligne mene a la meme page en francais (jamais a l'ecran de connexion de l'application) ;
    # une langue en ligne est servie par le site.
    toutes = [l for l in langues_mod.NOMS if l != "fr"]
    en_attente = [l for l in toutes if l not in langues]
    en_ligne = ["fr", *[l for l in toutes if l in langues]]
    servies = en_ligne[0] if len(en_ligne) == 1 else "(?:" + "|".join(en_ligne) + ")"
    # La langue qu'un navigateur demande (« fr-CA,fr;q=0.9,en;q=0.8 ») : la premiere, si le site l'a ; sinon une autre de sa liste,
    # l'anglais en dernier, parce que beaucoup de navigateurs l'ajoutent d'eux-memes.
    demandes = [(l, rf"{l}(?:[-,;].*)?") for l in en_ligne] + [(l, rf".*,\s*{l}(?:[-,;].*)?") for l in ("ar", "es", "pt", "fr", "en") if l in en_ligne]
    sans_langue = f"/:page({'|'.join(PAGES_SANS_LANGUE)})"
    vers_francais = []
    for l in en_attente:
        vers_francais += [{"source": f"/{l}", "has": site, "destination": "/fr/", "permanent": False},
                          {"source": f"/{l}/:path(.*)", "has": site, "destination": "/fr/:path", "permanent": False}]
    return [
        {"source": "/:path(.*)", "has": _hote(DOMAINE_WWW), "destination": ORIGINE_SITE + "/:path", "permanent": True},
        # LIENS-PROMOTION : l'adresse courte d'un lien (/l/whatsapp-groupes, /l/mosquee-lyon/ar/tarifs) mene a une page du
        # site, jamais ailleurs, avec sa source.
        {"source": "/l/:ref([a-z0-9-]+)", "has": site, "destination": "/fr/?ref=:ref", "permanent": False},
        *({"source": f"/l/:ref([a-z0-9-]+)/{l}", "has": site, "destination": f"/{l}/?ref=:ref", "permanent": False}
          for l in en_ligne),
        *({"source": f"/l/:ref([a-z0-9-]+)/{l}/:page([a-z0-9-]+)", "has": site, "destination": f"/{l}/:page?ref=:ref",
           "permanent": False} for l in en_ligne),
        # La racine du domaine : la page de choix de langue des que deux langues sont en ligne, sinon l'accueil francais.
        # Une redirection et non une reecriture : sur Vercel, le fichier index.html de l'application (a la racine de
        # build/web) passe avant toute reecriture ; seule une redirection est lue avant les fichiers.
        # D'abord la langue que le navigateur demande en premier (« fr-CA,fr;q=0.9,en;q=0.8 » : le francais).
        *({"source": "/", "has": [*site, {"type": "header", "key": "accept-language", "value": rf"{l}(?:[-,;].*)?"}],
           "destination": f"/{l}/", "permanent": False} for l in (en_ligne if len(en_ligne) > 1 else [])),
        {"source": "/", "has": site, "destination": ROUTE_CHOIX_LANGUE if len(en_ligne) > 1 else "/fr/", "permanent": False},
        *vers_francais,
        # Une adresse ecrite avec une barre a la fin (/fr/cours/, courant dans un annuaire ou un message) menait a la page
        # introuvable : elle mene a la page, pour de bon. L'accueil d'une langue (/fr/) garde la sienne.
        {"source": f"/:langue({'|'.join(en_ligne)})/:page(.+)/", "has": site, "destination": "/:langue/:page", "permanent": True},
        # Une page du site demandee sans sa langue partait vers l'application, qui repondait « page introuvable » (25/12/2026) : elle
        # mene a la page, dans la langue du navigateur, sinon en francais. Jamais pour de bon : un appareil peut changer de langue.
        {"source": f"{sans_langue}/", "has": site, "destination": "/:page", "permanent": False},
        *({"source": sans_langue, "has": [*site, {"type": "header", "key": "accept-language", "value": valeur}],
           "destination": f"/{l}/:page", "permanent": False} for l, valeur in (demandes if len(en_ligne) > 1 else [])),
        {"source": sans_langue, "has": site, "destination": "/fr/:page", "permanent": False},
        {"source": rf"/:path((?!{servies}(?:/|$)|langue(?:\.html)?$|robots\.txt$|sitemap\.xml$|\.well-known/).+)", "has": site,
         "destination": ORIGINE_APP + "/:path", "permanent": False},
        {"source": "/fr", "has": app, "destination": ORIGINE_SITE + "/fr/", "permanent": False},
        {"source": "/fr/:path(.*)", "has": app, "destination": ORIGINE_SITE + "/fr/:path", "permanent": False},
    ]


def entetes_domaine(langues: tuple[str, ...] = ("fr",)) -> list[dict]:
    """L'application et l'ancien alias ne s'indexent pas ; les pages du site portent les en-tetes de securite
    courants (rien qui touche la camera ou le micro de l'application : ils ne visent que /fr)."""
    noindex = [{"key": "X-Robots-Tag", "value": "noindex"}]
    securite = [
        {"key": "X-Content-Type-Options", "value": "nosniff"},
        {"key": "Referrer-Policy", "value": "strict-origin-when-cross-origin"},
        {"key": "X-Frame-Options", "value": "DENY"},
        {"key": "Permissions-Policy", "value": "camera=(), microphone=(), geolocation=()"},
    ]
    # Une seule page du site ouvre la camera, a la demande : celle qui lit le code carre d'un document.
    verifier = [{**x, "value": x["value"].replace("camera=()", "camera=(self)")} for x in securite]
    # Une police ou une image ne change presque jamais : le navigateur la garde un jour, puis la montre encore pendant qu'il la
    # verifie, au lieu de la redemander a chaque page. Une feuille ou un script reste verifie a chaque visite : il suit la page.
    garder = [{"key": "Cache-Control", "value": "public, max-age=86400, stale-while-revalidate=604800"}]
    return [
        {"source": "/(.*)", "has": _hote(DOMAINE_APP), "headers": noindex},
        {"source": "/(.*)", "has": _hote(ALIAS_VERCEL), "headers": noindex},
        {"source": rf"{ASSETS}/(.*)\.(woff2|otf|ttf|webp|jpg|png|svg|webm|mp4)", "headers": garder},
        *[x for l in langues for x in ({"source": f"/{l}", "headers": securite}, {"source": f"/{l}/((?!verifier(?:\\.html)?$).*)", "headers": securite},
                                         {"source": f"/{l}/verifier(\\.html)?", "headers": verifier})],
    ]


def production_github(env) -> bool:
    """Meme regle que l'etape « cible » de .github/workflows/flutter-deploy.yml : `main`, hors pull request."""
    return env.get("GITHUB_EVENT_NAME") != "pull_request" and env.get("GITHUB_REF") == "refs/heads/main"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--canonical-origin", default=ORIGINE_SITE)
    # Le workflow appelle ce script sans option : la production s'y reconnait d'elle-meme ; ailleurs, noindex.
    parser.add_argument("--allow-indexing", action="store_true")
    args = parser.parse_args()
    indexer = args.allow_indexing or production_github(os.environ)
    print("Indexation : ouverte (production)" if indexer else "Indexation : fermee (apercu)")
    tarifs, origine = tarifs_mod.charger_tarifs()
    build(args.output, args.canonical_origin, indexer, tarifs=tarifs)
    if origine == "fichier":
        # En derniere ligne du journal : sinon le cours individuel quitterait le site sans que personne ne le voie.
        print("Cours individuel : NON AFFICHÉ. Son prix ne vient que de la base, que cette construction n'a pas pu lire : s'il"
              " était en ligne, il disparaît du site jusqu'à la prochaine construction qui la lira.")


if __name__ == "__main__":
    main()
