"""Les visites d'un parent pendant une séance : combien, de combien de temps, dites dans les cinq langues du site.

La direction règle ces nombres dans l'application. Le site les lit à la construction (bloc_tarifs, clé « observation » de
`tarifs_publics()`) et les pose dans ses phrases par deux jetons, {visites} et {visites_article} (langues.remplir) : un
nombre écrit à la main continuerait de dire l'ancien réglage. La phrase s'écrit ici dans chaque langue, elle ne se traduit
pas : accords du nombre, duel de l'arabe, tournure de chacune."""
from __future__ import annotations

_MOTS = {
    "fr": ("une", "deux", "trois", "quatre", "cinq", "six", "sept", "huit", "neuf", "dix"),
    "en": ("one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"),
    "es": ("un", "dos", "tres", "cuatro", "cinco", "seis", "siete", "ocho", "nueve", "diez"),
    "pt": ("um", "dois", "três", "quatro", "cinco", "seis", "sete", "oito", "nove", "dez"),
    "ar": ("", "", "ثلاث", "أربع", "خمس", "ست", "سبع", "ثماني", "تسع", "عشر"),
}
_NOMS = {   # singulier, pluriel
    "fr": {"visite": ("visite", "visites"), "minute": ("minute", "minutes"), "seconde": ("seconde", "secondes")},
    "en": {"visite": ("visit", "visits"), "minute": ("minute", "minutes"), "seconde": ("second", "seconds")},
    "es": {"visite": ("visita", "visitas"), "minute": ("minuto", "minutos"), "seconde": ("segundo", "segundos")},
    "pt": {"visite": ("visita", "visitas"), "minute": ("minuto", "minutos"), "seconde": ("segundo", "segundos")},
}
_FEMININS = {("es", 1): "una", ("pt", 1): "uma", ("pt", 2): "duas"}   # « una visita », « duas visitas »
_ARABE = {   # un, deux (sujet), deux (complément), de trois à dix, au-delà
    "visite": ("زيارة واحدة", "زيارتان", "زيارتين", "زيارات", "زيارة"),
    "minute": ("دقيقة واحدة", "دقيقتان", "دقيقتين", "دقائق", "دقيقة"),
    "seconde": ("ثانية واحدة", "ثانيتان", "ثانيتين", "ثوانٍ", "ثانية"),
}

# {n} les visites, {v} la durée d'une visite, {t} le total. « somme » : le total est ce que donnent les visites ; « moins » :
# le total est plus court ; « total » : aucune limite par visite ; « une » : une seule visite ; « aucune » : pas de nombre à dire.
_PHRASES = {
    "fr": {"somme": "{n} de {v} au plus par séance, soit {t} au plus",
           "moins": "{n} de {v} au plus par séance, et {t} au plus en tout",
           "total": "{n} au plus par séance, et {t} au plus en tout",
           "une": "{n} de {v} au plus par séance",
           "aucune": "quelques minutes par séance"},
    "en": {"somme": "no more than {n} per session, of no more than {v} each, so {t} at most",
           "moins": "no more than {n} per session, of no more than {v} each, and {t} at most in total",
           "total": "no more than {n} per session, and {t} at most in total",
           "une": "{n} per session, of no more than {v}",
           "aucune": "a few minutes per session"},
    "ar": {"somme": "{n} في الحصة الواحدة، لا تزيد كلٌّ {elles} على {v}، أي {t} على الأكثر",
           "moins": "{n} في الحصة الواحدة، لا تزيد كلٌّ {elles} على {v}، ولا يزيد {ensemble} على {t_c}",
           "total": "{n} في الحصة الواحدة على الأكثر، ولا يزيد {ensemble} على {t_c}",
           "une": "{n} في الحصة، لا تزيد على {v}",
           "aucune": "بضع دقائق في الحصة الواحدة"},
    "es": {"somme": "{n} por sesión como máximo, de hasta {v} cada una, es decir, {t} en total como máximo",
           "moins": "{n} por sesión como máximo, de hasta {v} cada una, y {t} en total como máximo",
           "total": "{n} por sesión como máximo, y {t} en total como máximo",
           "une": "{n} por sesión, de hasta {v}",
           "aucune": "unos minutos por sesión"},
    "pt": {"somme": "até {n} por sessão, de {v} no máximo cada uma, ou seja, nunca mais de {t}",
           "moins": "até {n} por sessão, de {v} no máximo cada uma, e nunca mais de {t} no total",
           "total": "até {n} por sessão, e nunca mais de {t} no total",
           "une": "{n} por sessão, de {v} no máximo",
           "aucune": "alguns minutos por sessão"},
}
# L'article du directeur garde, dans les quatre autres langues, la tournure de sa traduction.
_PHRASES_ARTICLE = {
    "en": "{n} of at most {v} per session, so {t} at most",
    "ar": "{n} في الحصة، لا تتجاوز كلٌّ {elles} {v}، أي {t} على الأكثر",
    "es": "{n} de {v} como máximo por sesión, es decir, {t} como máximo",
    "pt": "{n} de {v}, no máximo, por sessão, ou seja, {t} no máximo",
}


def _compte(n: int, quoi: str, langue: str, complement: bool = True) -> str:
    """« deux visites », « four minutes », « دقيقتين » ; en chiffres au-delà de dix."""
    if langue == "ar":
        un, deux_sujet, deux_complement, dizaine, au_dela = _ARABE[quoi]
        if n <= 2:
            return un if n == 1 else deux_complement if complement else deux_sujet
        return f"{_MOTS['ar'][n - 1]} {dizaine}" if n <= 10 else f"{n} {dizaine if 3 <= n % 100 <= 10 else au_dela}"
    mot = str(n) if n > 10 else (_FEMININS.get((langue, n)) if quoi == "visite" else None) or _MOTS[langue][n - 1]
    return f"{mot} {_NOMS[langue][quoi][n > 1]}"


def _duree(secondes: int, langue: str, complement: bool = True) -> str:
    """En minutes quand le compte est rond, en secondes sinon : jamais une durée arrondie."""
    if secondes % 60:
        return _compte(secondes, "seconde", langue, complement)
    return _compte(secondes // 60, "minute", langue, complement)


def clause(regle: dict | None, langue: str, article: bool = False) -> str:
    """La règle dite en une proposition, à poser après deux-points ou au milieu d'une phrase, sans majuscule ni point.
    Sans règle (observation fermée, réponse illisible), aucun nombre."""
    phrases = _PHRASES[langue]
    if not regle:
        return phrases["aucune"]
    n, total = regle["visitesParSeance"], regle["secondesParSeance"]
    visite = min(regle["secondesParVisite"] or total, total)
    somme = min(n * visite, total)
    forme = "une" if n == 1 else "total" if visite == total else "somme" if somme == n * visite else "moins"
    modele = _PHRASES_ARTICLE.get(langue, phrases["somme"]) if article and forme == "somme" else phrases[forme]
    dite = modele.format(n=_compte(n, "visite", langue, complement=False), v=_duree(visite, langue),
                         t=_duree(somme, langue, complement=False), t_c=_duree(somme, langue),
                         elles="منهما" if n == 2 else "منها", ensemble="مجموعهما" if n == 2 else "مجموعها")
    return dite.replace(" de une ", " d’une ") if langue == "fr" else dite
