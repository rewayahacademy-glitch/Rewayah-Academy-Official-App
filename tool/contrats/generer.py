#!/usr/bin/env python3
"""Les textes des contrats, une seule source : docs/current/CONTRATS-1222/modeles/.

Deux sorties, jamais ecrites a la main :
  - les migrations qui posent les modeles en base (le serveur remplit les jetons au moment de la signature), en
    morceaux courts qui se verifient seuls : un morceau mal recopie n'installe rien ;
  - les versions lisibles, avec les valeurs du jour, dans docs/current/CONTRATS-1222/.

  python3 tool/contrats/generer.py             ecrit les deux
  python3 tool/contrats/generer.py --verifier  dit si une sortie ne suit plus les modeles (code 1)
"""
from __future__ import annotations

import hashlib
import json
import re
import sys
import unicodedata
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
DOSSIER = RACINE / "docs/current/CONTRATS-1222"
MODELES = DOSSIER / "modeles"
MIGRATIONS = RACINE / "supabase/migrations"
MORCEAU = "2026122637{n:02d}00_contrat_famille_c{n}.sql"
TAILLE_MAX = 33_000
# Un caractere invisible se perd quand on recopie un fichier : il s'ecrit par un signe absent des textes, et la
# migration le retablit.
SIGNES = {"\u2068": "<", "\u2069": ">", "\u00a0": "\u00a4", "\u202f": "\u00a6"}
# Chaque contrat a sa version (24/12/2026) : celle de la famille, et celle de l'enseignant, que ses trois annexes portent aussi.
# Les migrations ne posent que les textes de la version la plus recente ; les precedentes ne bougent plus.
VERSION = "2026-12-25"
VERSIONS = {"contrat-famille": VERSION}
VERSION_ENSEIGNANT = "2026-12-25"
# Ce que la direction a signe, par version : le jour ou elle est entree en vigueur.
EN_VIGUEUR = {"2026-12-23": "24/12/2026"}
LANGUES = ("fr", "en", "ar")
# Une correction courte (25/12/2026) : un passage par langue, et rien d'autre. Un texte pose ne se modifie jamais
# (private.contrats_garde) : la version nouvelle se copie de la precedente, que personne n'a signee, et la precedente est dite
# remplacee. Sans retouche ({}), la version nouvelle se pose entiere, en morceaux.
PRECEDENTE = "2026-12-24"
RETOUCHE = "20261226399000_contrat_famille_prenom_et_photo.sql"
RETOUCHES = {
    "fr": ("Les informations d'un enfant ne sont jamais publiques, ni montrées aux autres familles. Dans une classe, les élèves "
           "voient le prénom des autres.",
           "Les informations d'un enfant ne sont jamais publiques. Les autres familles ne les voient pas, sauf dans sa classe : les "
           "élèves y voient le prénom et la photo des autres, et l'image de celui qui récite ou qui a la parole."),
    "en": ("We never make a child's information public or show it to other families. Within a class, students see one another's "
           "first names.",
           "We never make a child's information public. Other families do not see it, except in class, where students see one "
           "another's first names and photos, and the live video of whoever is reciting or has the floor."),
    "ar": ("ولا تُنشر بيانات الطفل ولا تُعرض على أسر أخرى. ولا يرى طلاب الفصل من زملائهم إلا الاسم الأول.",
           "ولا تُنشر بيانات الطفل أبدًا. ولا تطّلع عليها أسر أخرى إلا في حدود فصله، حيث يرى الطلاب الاسم الأول لكل زميل وصورته، "
           "ويرون عبر الكاميرا من يتلو أو من أُعطي الكلمة."),
}
# La meme correction courte pour l'enseignant (25/12/2026, article 20). Sa version precedente est en vigueur, et le reste tant que
# la direction n'a pas signe la nouvelle : elle n'est donc pas dite remplacee. Ses trois annexes se recopient sans changement,
# parce qu'une annexe porte le numero du contrat (private.contrat_rendre).
PRECEDENTE_ENSEIGNANT = "2026-12-23"
RETOUCHE_ENSEIGNANT = "20261226399300_contrat_enseignant_prenom_et_photo.sql"
RETOUCHES_ENSEIGNANT = {
    "fr": ("Les familles de vos classes voient votre nom et votre photo. L'académie ne s'en sert pas pour sa publicité sans votre "
           "accord écrit.",
           "Dans l'application, les familles et les élèves voient votre prénom, l'initiale de votre nom et votre photo, sur la page "
           "« Nos enseignants » et dans vos classes. Votre fiche, sur cette page, montre aussi votre bio, vos langues, le pays de "
           "votre fuseau horaire, votre parcours coranique, les âges auxquels vous enseignez et votre expérience avec les "
           "débutants ; vous pouvez la relire à tout moment. L'académie ne publie rien de cela hors de l'application, et ne s'en "
           "sert pas pour sa publicité, sans votre accord écrit."),
    "en": ("Families in your classes can see your name and photo. We will not use either in our advertising without your written "
           "consent.",
           "In the app, families and students can see your first name, last initial and photo, on the \"Our teachers\" page and in "
           "your classes. Your profile on that page also shows your bio, your languages, the country of your time zone, your "
           "Quranic background, the ages you teach and your experience with beginners; you can read it at any time. We will not "
           "publish any of this outside the app, or use it in our advertising, without your written consent."),
    "ar": ("ويظهر اسم المعلم وصورته لأسر فصوله، ولا تستعملهما الأكاديمية في إعلاناتها إلا بموافقته المكتوبة.",
           "وترى الأسر والطلاب داخل التطبيق الاسم الأول للمعلم والحرف الأول من اسم عائلته وصورته، في صفحة «معلّمونا» وفي فصوله. "
           "وتتضمّن بطاقته في الصفحة نفسها نبذته التعريفية ولغاته وبلد منطقته الزمنية ومساره القرآني والفئات العمرية التي يدرّسها "
           "وخبرته في تعليم المبتدئين، وله أن يطّلع عليها متى شاء. "
           "ولا تنشر الأكاديمية شيئًا من ذلك خارج التطبيق، ولا تستعمله في إعلاناتها، إلا بموافقته المكتوبة."),
}
ANNEXES = ("code-conduite", "remuneration", "information-visites")
JETON = re.compile(r"\{([a-z_0-9]+)\}")

# fichier -> sorte en base
SORTES = {
    "contrat-enseignant": "teacher_service_contract",
    "contrat-famille": "family_service_contract",
    "code-conduite": "teacher_conduct_code",
    "remuneration": "teacher_pay_conditions",
    "information-visites": "recording_and_control_notice",
}
TITRES = {
    "contrat-enseignant": ("Contrat de prestation de services d'enseignement", "Teaching services agreement",
                           "عقد تقديم خدمات تعليمية"),
    "contrat-famille": ("Contrat de la famille", "Family enrolment agreement", "عقد التسجيل"),
    "code-conduite": ("Annexe 1 : code de conduite", "Annex 1: code of conduct", "الملحق 1: مدونة السلوك"),
    "remuneration": ("Annexe 3 : conditions de rémunération", "Annex 3: fees and payment", "الملحق 3: أحكام المكافأة"),
    "information-visites": ("Annexe 4 : visites, mesures et enregistrement", "Annex 4: visits, monitoring and recording",
                            "الملحق 4: الزيارات والقياس والتسجيل"),
}
SORTIES = {
    "contrat-enseignant": "CONTRAT-ENSEIGNANT", "contrat-famille": "CONTRAT-FAMILLE", "code-conduite": "ANNEXE-1-CODE-DE-CONDUITE",
    "remuneration": "ANNEXE-3-REMUNERATION", "information-visites": "ANNEXE-4-VISITES-ET-ENREGISTREMENT",
}

UNITES = {
    "fr": {"jour": ("jour", "jours"), "mois": ("mois", "mois"), "minute": ("minute", "minutes"),
           "seconde": ("seconde", "secondes"), "seance": ("séance", "séances"), "visite": ("visite", "visites"),
           "avertissement": ("avertissement", "avertissements")},
    "en": {"jour": ("day", "days"), "mois": ("month", "months"), "minute": ("minute", "minutes"),
           "seconde": ("second", "seconds"), "seance": ("session", "sessions"), "visite": ("visit", "visits"),
           "avertissement": ("warning", "warnings")},
    # un, deux, de 3 a 10, de 11 a 99, le reste
    "ar": {"jour": ("يوم واحد", "يومين", "أيام", "يومًا", "يوم"), "mois": ("شهر واحد", "شهرين", "أشهر", "شهرًا", "شهر"),
           "minute": ("دقيقة واحدة", "دقيقتين", "دقائق", "دقيقة", "دقيقة"),
           "seconde": ("ثانية واحدة", "ثانيتين", "ثوانٍ", "ثانية", "ثانية"),
           "seance": ("حصة واحدة", "حصتان", "حصص", "حصة", "حصة"), "visite": ("زيارة واحدة", "زيارتان", "زيارات", "زيارة", "زيارة"),
           "avertissement": ("إنذار واحد", "إنذارين", "إنذارات", "إنذارًا", "إنذار")},
}

# Les valeurs lues en base le jour RELEVE, et les quatre delais proposes. Elles ne servent qu'aux versions lisibles.
RELEVE = "24/12/2026"
JOUR = {
    "part_enfant": 450, "part_adulte": 470, "part_absent": 500, "taux_enfant": 190, "taux_adulte": 157,
    "prix_enfant": 5500, "prix_adulte": 6500, "remise_2": 80, "remise_3": 150, "seances_mois": 13, "jour_paie": 5,
    "capacite_enfant": 5, "capacite_adulte": 6, "jour_suspension": 4, "jour_place": 15,
    "individuel_prix_enfant": 7900, "individuel_prix_adulte": 8500,
}
DUREES = {
    "duree_enfant": (60, "minute"), "duree_adulte": (90, "minute"), "due_enfant": (45, "minute"), "due_adulte": (70, "minute"),
    "presence_eleve": (10, "minute"), "classe_vide": (15, "minute"), "ouverture": (20, "minute"),
    "avertissement": (3, "minute"), "perte": (8, "minute"), "sortie": (60, "seconde"), "avertissements": (2, "avertissement"),
    "fenetre": (90, "jour"), "absence_preavis": (1, "jour"), "absence_max": (30, "jour"), "contestation": (30, "jour"),
    "conservation_son": (30, "jour"), "fermeture_ramadan": (20, "jour"), "fermeture_aid": (10, "jour"),
    "visites_parent": (2, "visite"), "visite_parent_duree": (2, "minute"), "seances_semaine": (3, "seance"),
    "premier_paiement": (3, "jour"), "retractation": (14, "jour"), "mois_max": (1, "mois"), "pause_preavis": (7, "jour"),
    "pause_max": (2, "mois"), "pause_fenetre": (12, "mois"),
    # Propositions, « a valider »
    "preavis_fin": (14, "jour"), "preavis_taux": (30, "jour"), "preavis_prix": (30, "jour"), "non_sollicitation": (12, "mois"),
    "reponse": (30, "jour"),
    "individuel_duree": (45, "minute"), "individuel_seances": (3, "seance"),
}
MOTS = {
    "fr": {"devise": "dollars américains (USD)", "signataire": "[nom de la personne qui signe pour l'académie]",
           "signataire_fonction": "[sa fonction]", "nom": "[nom en lettres latines, comme sur le passeport]",
           "matricule": "[matricule]"},
    "en": {"devise": "US dollars (USD)", "signataire": "[name of the person signing for the academy]",
           "signataire_fonction": "[their role]", "nom": "[name in Latin letters, as on the passport]",
           "matricule": "[registration number]"},
    "ar": {"devise": "الدولار الأمريكي (USD)", "signataire": "[اسم من يوقّع عن الأكاديمية]",
           "signataire_fonction": "[صفته]", "nom": "[الاسم بالحروف اللاتينية كما في جواز السفر]",
           "matricule": "[رقم التسجيل]"},
}


def duree(n: int, unite: str, langue: str) -> str:
    formes = UNITES[langue][unite]
    if langue == "ar":
        if n == 1 or n == 2:
            return formes[n - 1]
        reste = n % 100
        return f"{n} {formes[2] if 3 <= reste <= 10 else formes[3] if reste >= 11 else formes[4]}"
    pluriel = n > 1 if langue == "fr" else n != 1
    return f"{n} {formes[1 if pluriel else 0]}"


def argent(centimes: int, langue: str) -> str:
    entier, reste = divmod(centimes, 100)
    if langue == "en":
        return f"${entier}" + (f".{reste:02d}" if reste else "")
    if langue == "fr":
        return f"{entier}" + (f",{reste:02d}" if reste else "") + "\u00a0$"
    return f"{entier}" + (f".{reste:02d}" if reste else "") + " $"


def part(pour_mille: int, langue: str) -> str:
    n, r = divmod(pour_mille, 10)
    texte = str(n) if not r else f"{n}{',' if langue == 'fr' else '.'}{r}"
    return texte + ("%" if langue == "en" else "\u00a0%" if langue == "fr" else " %")


def valeurs(langue: str) -> dict[str, str]:
    j = JOUR
    v = {k: str(j[k]) for k in ("seances_mois", "jour_paie", "capacite_enfant", "capacite_adulte", "jour_suspension", "jour_place")}
    v |= {k: part(j[k], langue) for k in ("part_enfant", "part_adulte", "part_absent", "remise_2", "remise_3")}
    v |= {k: argent(j[k], langue) for k in ("taux_enfant", "taux_adulte", "prix_enfant", "prix_adulte",
                                             "individuel_prix_enfant", "individuel_prix_adulte")}
    v |= {k: duree(n, u, langue) for k, (n, u) in DUREES.items()}
    e, a, dm = j["taux_enfant"], j["taux_adulte"], DUREES
    v["mois_enfant"] = argent(e * dm["duree_enfant"][0] * j["seances_mois"] // 6000 * 100, langue)
    v["mois_adulte"] = argent(a * dm["duree_adulte"][0] * j["seances_mois"] // 6000 * 100, langue)
    v["ex_enfant_plein"] = argent(round(e * j["capacite_enfant"] * dm["duree_enfant"][0] / 60), langue)
    v["ex_enfant_un_absent"] = argent(round(e * ((j["capacite_enfant"] - 1) * 1000 + j["part_absent"]) * dm["duree_enfant"][0] / 60000), langue)
    v["ex_adulte_plein"] = argent(round(a * j["capacite_adulte"] * dm["duree_adulte"][0] / 60), langue)
    v |= {"contact": "support@rewayahacademy.com", "version_conduite": VERSION_ENSEIGNANT, "version_cadre": "2026-11-07",
          "version_remuneration": VERSION_ENSEIGNANT, "version_information": VERSION_ENSEIGNANT}
    return v | MOTS[langue]


def lire(nom: str, langue: str) -> str:
    return (MODELES / f"{nom}.{langue}.txt").read_text(encoding="utf-8").strip("\n")


def points(nom: str, langue: str) -> list[dict[str, str]]:
    chemin = MODELES / f"{nom}.points.{langue}.txt"
    if not chemin.exists():
        return []
    blocs = chemin.read_text(encoding="utf-8").strip("\n").split("\n\n")
    return [dict(zip(("titre", "texte"), b.split("\n", 1))) for b in blocs]


def remplir(texte: str, v: dict[str, str]) -> str:
    return JETON.sub(lambda m: v[m.group(1)], texte)


def controler() -> None:
    for nom in SORTES:
        # Chaque langue s'ecrit pour elle-meme (directeur, 23/12/2026) : l'ordre et le nombre de fois peuvent changer,
        # jamais la liste des valeurs dites.
        jetons = {l: set(JETON.findall(lire(nom, l))) for l in LANGUES}
        assert jetons["fr"] == jetons["en"] == jetons["ar"], f"{nom} : une valeur manque dans une langue"
        nombres = {l: len(lire(nom, l).split("\n\n")) for l in LANGUES}
        assert len(set(nombres.values())) == 1, f"{nom} : pas le meme nombre d'articles {nombres}"
        for l in LANGUES:
            assert "—" not in lire(nom, l) and "–" not in lire(nom, l), f"{nom}.{l} : tiret long"
        assert len({len(points(nom, l)) for l in LANGUES}) == 1, f"{nom} : pas le meme nombre de points"
        for l in LANGUES:
            remplir(lire(nom, l) + "".join(p["titre"] + p["texte"] for p in points(nom, l)), valeurs(l))


def empreinte(texte: str) -> str:
    return hashlib.sha256(texte.encode("utf-8")).hexdigest()


def a_plat(nom: str, langue: str) -> str:
    """Les points en un seul texte : ce que la migration recompose depuis la base pour comparer."""
    return "\n\n".join(p["titre"] + "\n" + p["texte"] for p in points(nom, langue))


def en_clair(texte: str) -> str:
    for invisible, signe in SIGNES.items():
        assert signe not in texte, f"le signe {signe} est dans un texte : en choisir un autre"
        texte = texte.replace(invisible, signe)
    reste = {hex(ord(c)) for c in texte if c != "\n" and unicodedata.category(c) in ("Cc", "Cf", "Zl", "Zp") or c != " " and
             unicodedata.category(c) == "Zs"}
    assert not reste, f"caracteres invisibles sans signe : {sorted(reste)}"
    return texte


def valeur(nom: str, langue: str) -> str:
    pts = json.dumps(points(nom, langue), ensure_ascii=False)
    return f"  ('{SORTES[nom]}', '{langue}', $texte${en_clair(lire(nom, langue))}$texte$,\n   $points${en_clair(pts)}$points$)"


def decoupage() -> list[list[tuple[str, str]]]:
    """Les plus longs d'abord, chacun dans le premier morceau ou il tient."""
    def taille(t: tuple[str, str]) -> int:
        return len(valeur(*t).encode("utf-8")) + 220

    morceaux: list[list[tuple[str, str]]] = []
    for t in sorted(((nom, l) for nom in VERSIONS for l in LANGUES), key=taille, reverse=True):
        for m in morceaux:
            if sum(map(taille, m)) + taille(t) <= TAILLE_MAX - 9_000:
                m.append(t)
                break
        else:
            morceaux.append([t])
    return morceaux


def coupee(e: str) -> str:
    """L'empreinte s'ecrit en deux moities : un nombre de 64 chiffres passerait pour un secret oublie."""
    return f"'{e[:32]}' || '{e[32:]}'"


def phrases(nom: str, retouches: dict[str, tuple[str, str]]) -> str:
    """La phrase d'avant et celle d'apres, par langue. L'empreinte d'avant se calcule en remettant l'ancienne phrase dans le
    modele : elle ne tombe juste que si rien d'autre n'a bouge."""
    lignes = []
    for l in LANGUES:
        avant, apres = retouches[l]
        texte = lire(nom, l)
        ancien = texte.replace(apres, avant)
        assert texte.count(apres) == 1 and ancien.count(avant) == 1, f"{nom}.{l} : la phrase n'y est pas une seule fois"
        assert en_clair(avant + apres) == avant + apres and "$" not in avant + apres, f"{nom}.{l} : signe a proteger"
        lignes.append(f"      ('{l}',\n       $avant${avant}$avant$,\n       $apres${apres}$apres$,\n"
                      f"       {coupee(empreinte(ancien))},\n       {coupee(empreinte(texte))})")
    return ",\n".join(lignes)


def retouche() -> str:
    """La version nouvelle de la famille, copiee de la precedente avec une phrase changee par langue."""
    return (SQL_RETOUCHE.replace("@phrases@", phrases("contrat-famille", RETOUCHES)).replace("@avant@", PRECEDENTE)
            .replace("@apres@", VERSION))


def retouche_enseignant() -> str:
    """Celle de l'enseignant : la meme chose, et ses trois annexes recopiees sans changement."""
    annexes = ",\n".join(f"      ('{SORTES[nom]}', '{l}',\n       {coupee(empreinte(lire(nom, l)))})" for nom in ANNEXES for l in LANGUES)
    sortes = ", ".join(f"'{SORTES[nom]}'" for nom in ("contrat-enseignant", *ANNEXES))
    return (SQL_RETOUCHE_ENSEIGNANT.replace("@phrases@", phrases("contrat-enseignant", RETOUCHES_ENSEIGNANT))
            .replace("@annexes@", annexes).replace("@sortes@", sortes).replace("@avant@", PRECEDENTE_ENSEIGNANT)
            .replace("@apres@", VERSION_ENSEIGNANT))


def migrations() -> dict[Path, str]:
    if RETOUCHES:
        return {MIGRATIONS / RETOUCHE: retouche(), MIGRATIONS / RETOUCHE_ENSEIGNANT: retouche_enseignant()}
    morceaux = decoupage()
    sortie = {}
    for n, m in enumerate(morceaux, 1):
        texte = morceau(n, len(morceaux), m)
        taille = len(texte.encode("utf-8"))
        assert taille <= TAILLE_MAX, f"morceau {n} : {taille} octets"
        assert "\u00a0" not in texte and not re.search("[\u200b-\u200f\u202a-\u202f\u2060-\u2069\ufeff]", texte)
        sortie[MIGRATIONS / MORCEAU.format(n=n)] = texte
    return sortie


def morceau(n: int, total: int, textes: list[tuple[str, str]]) -> str:
    utiles = [(i, c) for i, c in SIGNES.items() if any(c in valeur(*t) for t in textes)]

    def retabli(colonne: str) -> str:
        for invisible, signe in utiles:
            colonne = f"pg_catalog.replace({colonne}, '{signe}', U&'\\{ord(invisible):04X}')"
        return colonne

    cles = ", ".join(f"('{SORTES[nom]}', '{l}')" for nom, l in textes)
    controle = ",\n".join(
        f"      ('{SORTES[nom]}', '{l}',\n       {coupee(empreinte(lire(nom, l)))},\n       {coupee(empreinte(a_plat(nom, l)))})"
        for nom, l in textes)
    signes = "".join(f"\n-- Le signe {c} y tient la place du caractere invisible U+{ord(i):04X}, retabli par la requete."
                     for i, c in utiles)
    return f"""-- Les textes des contrats, version {VERSION}, morceau {n} sur {total}.
--
-- Fichier genere par tool/contrats/generer.py depuis docs/current/CONTRATS-1222/modeles/ : corriger la-bas.{signes}
-- Un nombre n'est jamais ecrit ici : les jetons entre accolades sont remplis par le serveur, depuis les reglages, au
-- moment ou la personne lit. Le dernier bloc compare l'empreinte de chaque texte : mal recopie, rien n'est installe.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.contrats_modeles') IS NULL THEN
    RAISE EXCEPTION 'contrats : 20261225100000 doit etre installee avant, rien n''est installe';
  END IF;
  IF EXISTS (SELECT 1 FROM private.contrats_modeles m WHERE m.version = '{VERSION}'
               AND (m.sorte, m.langue) IN ({cles})) THEN
    RAISE EXCEPTION 'contrats : ces textes sont deja la, rien n''est installe';
  END IF;
END
$preflight$;
{DEBUT if n == 1 else ""}
INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
SELECT v.sorte, '{VERSION}', v.langue,
       {retabli("v.corps")},
       {retabli("v.points")}::jsonb
  FROM (VALUES
""" + ",\n".join(valeur(*t) for t in textes) + f"""
) AS v(sorte, langue, corps, points);

DO $controle$
DECLARE
  v_faux text;
BEGIN
  SELECT pg_catalog.string_agg(a.sorte || ' ' || a.langue, ', ') INTO v_faux
    FROM (VALUES
{controle}
    ) AS a(sorte, langue, corps, points)
    LEFT JOIN private.contrats_modeles m ON m.sorte = a.sorte AND m.langue = a.langue AND m.version = '{VERSION}'
   WHERE pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(m.corps, 'UTF8')), 'hex') IS DISTINCT FROM a.corps
      OR pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(coalesce(
           (SELECT pg_catalog.string_agg((p.v ->> 'titre') || E'\\n' || (p.v ->> 'texte'), E'\\n\\n' ORDER BY p.n)
              FROM pg_catalog.jsonb_array_elements(m.points) WITH ORDINALITY AS p(v, n)), ''), 'UTF8')), 'hex')
         IS DISTINCT FROM a.points;
  IF v_faux IS NOT NULL THEN
    RAISE EXCEPTION 'contrats : texte mal recopie (%), rien n''est installe', v_faux;
  END IF;
END
$controle$;
""" + (FIN if n == total else "")


# Une correction courte : voir RETOUCHES. Les jetons entre arobases sont remplis par retouche().
SQL_RETOUCHE = """\
-- Contrat de la famille, version @apres@ : ce que les eleves d'une classe voient les uns des autres (article 14).
--
-- Le texte ne parlait que du prenom ; en arabe, il disait meme « rien que le prenom ». Or, depuis le 12/11/2026 (directeur),
-- ils voient aussi la photo, et l'image de celui qui recite ou qui a la parole. Il disait aussi que rien n'est montre aux
-- autres familles, juste avant de dire ce que les eleves voient : l'exception est maintenant dans la meme phrase. Ce passage
-- change dans chaque langue, et rien d'autre.
--
-- Un texte pose ne se modifie jamais (private.contrats_garde) : la version @avant@, prete mais que personne n'a signee, se
-- copie en @apres@ avec la phrase juste, puis elle est dite remplacee. Aucune autre version ne bouge. Poser une version ne
-- demande rien a personne : la direction la lit, puis la signe dans l'application.
--
-- Fichier genere par tool/contrats/generer.py : corriger la-bas. Rejouable : une fois posee, un second passage ne change rien.

DO $phrase$
DECLARE
  v_sorte  constant text := 'family_service_contract';
  v_neuve  boolean;
  v_avant  private.contrats_versions;
  v_autres jsonb;
  v_corps  text;
  c        record;
BEGIN
  IF pg_catalog.to_regclass('private.contrats_modeles') IS NULL THEN
    RAISE EXCEPTION 'contrat famille : 20261225100000 doit etre installee avant, rien n''est change';
  END IF;
  -- Une version ne se remplace que si la page de la direction, restee ouverte, ne peut plus la signer.
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.contrat_mettre_en_vigueur(text,text,text,text)'::pg_catalog.regprocedure),
       'version_remplacee') = 0 THEN
    RAISE EXCEPTION 'contrat famille : 20261226398900 doit etre installee avant, rien n''est change';
  END IF;
  v_neuve := NOT EXISTS (SELECT 1 FROM private.contrats_modeles m WHERE m.sorte = v_sorte AND m.version = '@apres@')
         AND NOT EXISTS (SELECT 1 FROM private.contrats_versions v WHERE v.sorte = v_sorte AND v.version = '@apres@');

  IF v_neuve THEN
    -- La ligne reste tenue jusqu'a la fin : la direction ne peut pas signer cette version pendant qu'on la remplace.
    SELECT v.* INTO v_avant FROM private.contrats_versions v WHERE v.sorte = v_sorte AND v.version = '@avant@' FOR UPDATE;
    IF v_avant.version IS NULL OR v_avant.en_vigueur_le IS NOT NULL OR v_avant.signee_par IS NOT NULL
       OR v_avant.remplacee_le IS NOT NULL THEN
      RAISE EXCEPTION 'contrat famille : la version @avant@ n''est plus une version prete, rien n''est change';
    END IF;
    IF EXISTS (SELECT 1 FROM private.contrats_signatures s WHERE s.sorte = v_sorte AND s.version = '@avant@') THEN
      RAISE EXCEPTION 'contrat famille : la version @avant@ porte une signature, rien n''est change';
    END IF;
    v_autres := (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(v) ORDER BY v.sorte, v.version) FROM private.contrats_versions v
                  WHERE (v.sorte, v.version) <> (v_sorte, '@avant@'));
  END IF;

  FOR c IN SELECT * FROM (VALUES
@phrases@
    ) x(langue, avant, apres, empreinte_avant, empreinte_apres) LOOP
    IF v_neuve THEN
      v_corps := (SELECT m.corps FROM private.contrats_modeles m
                   WHERE m.sorte = v_sorte AND m.version = '@avant@' AND m.langue = c.langue);
      IF pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(v_corps, 'UTF8')), 'hex') IS DISTINCT FROM c.empreinte_avant THEN
        RAISE EXCEPTION 'contrat famille : le texte @avant@ (%) n''est pas celui attendu, rien n''est change', c.langue;
      END IF;
      IF pg_catalog.array_length(pg_catalog.string_to_array(v_corps, c.avant), 1) IS DISTINCT FROM 2 THEN
        RAISE EXCEPTION 'contrat famille : la phrase n''est pas une seule fois dans le texte (%), rien n''est change', c.langue;
      END IF;
      INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
      SELECT m.sorte, '@apres@', m.langue, pg_catalog.replace(m.corps, c.avant, c.apres), m.points
        FROM private.contrats_modeles m
       WHERE m.sorte = v_sorte AND m.version = '@avant@' AND m.langue = c.langue;
    END IF;
    -- Au premier passage comme au second : le texte pose est celui qui a ete relu, et les points importants n'ont pas bouge.
    IF NOT EXISTS (SELECT 1 FROM private.contrats_modeles n
                     JOIN private.contrats_modeles a ON a.sorte = n.sorte AND a.langue = n.langue AND a.version = '@avant@'
                    WHERE n.sorte = v_sorte AND n.version = '@apres@' AND n.langue = c.langue AND n.points = a.points
                      AND pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(n.corps, 'UTF8')), 'hex') = c.empreinte_apres) THEN
      RAISE EXCEPTION 'contrat famille : le texte @apres@ (%) n''est pas celui attendu, rien n''est change', c.langue;
    END IF;
  END LOOP;

  IF NOT v_neuve THEN
    RAISE NOTICE 'contrat famille : la version @apres@ est deja posee, rien n''est change';
    RETURN;
  END IF;

  INSERT INTO private.contrats_versions (sorte, version, version_cadre) VALUES (v_sorte, '@apres@', NULL);
  UPDATE private.contrats_versions v SET remplacee_le = pg_catalog.now() WHERE v.sorte = v_sorte AND v.version = '@avant@';

  -- Chaque valeur du texte se remplit avec les reglages du jour, dans les trois langues ; sinon rien n'est change.
  PERFORM private.contrat_rendre(v_sorte, '@apres@', l, private.contrat_chiffres(), NULL, NULL)
     FROM pg_catalog.unnest(ARRAY['fr', 'en', 'ar']) l;
  IF v_autres IS DISTINCT FROM (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(v) ORDER BY v.sorte, v.version)
       FROM private.contrats_versions v
      WHERE (v.sorte, v.version) <> (v_sorte, '@avant@') AND (v.sorte, v.version) <> (v_sorte, '@apres@')) THEN
    RAISE EXCEPTION 'contrat famille : une autre version a bouge, rien n''est change';
  END IF;
END
$phrase$;
"""

# La meme, pour l'enseignant : voir RETOUCHES_ENSEIGNANT.
SQL_RETOUCHE_ENSEIGNANT = """\
-- Contrat de l'enseignant, version @apres@ : ce que les familles et les eleves voient de lui dans l'application (article 20).
--
-- Le texte ne parlait que des familles de ses classes, de son nom et de sa photo. Or la page « Nos enseignants » montre a
-- toutes les familles et a tous les eleves son prenom, l'initiale de son nom, sa photo et sa fiche. Le contrat le dit avant
-- la premiere signature. Ce passage change dans chaque langue, et rien d'autre.
--
-- Un texte pose ne se modifie jamais (private.contrats_garde) : la version @avant@ se copie en @apres@ avec le passage juste,
-- et ses trois annexes se recopient sans changement, parce qu'une annexe porte le numero du contrat. La version @avant@
-- reste celle qui se lit et se signe, jusqu'a ce que la direction signe la nouvelle dans l'application. Aucune version ne
-- bouge. Poser une version ne demande rien a personne.
--
-- A INSTALLER SEULEMENT quand la page « Mes demandes » de la famille ne montre plus que l'initiale du nom de l'enseignant, comme
-- la regle ecrite (docs/current/HARMONISATION-2026-12-17/H21-FICHE-ENSEIGNANT.md) : avant, ce passage ne serait pas exact.
--
-- Fichier genere par tool/contrats/generer.py : corriger la-bas. Rejouable : une fois posee, un second passage ne change rien.

DO $phrase$
DECLARE
  v_sorte  constant text := 'teacher_service_contract';
  v_neuve  boolean;
  v_avant  private.contrats_versions;
  v_autres jsonb;
  v_corps  text;
  c        record;
BEGIN
  IF pg_catalog.to_regclass('private.contrats_modeles') IS NULL THEN
    RAISE EXCEPTION 'contrat enseignant : 20261225100000 doit etre installee avant, rien n''est change';
  END IF;
  -- Quand la direction signera cette version, chacun ne gardera qu'une demande : la nouvelle.
  IF pg_catalog.strpos(pg_catalog.pg_get_functiondef('public.contrat_mettre_en_vigueur(text,text,text,text)'::pg_catalog.regprocedure),
       'remplacee_par') = 0 THEN
    RAISE EXCEPTION 'contrat enseignant : 20261226398900 doit etre installee avant, rien n''est change';
  END IF;
  v_neuve := NOT EXISTS (SELECT 1 FROM private.contrats_modeles m WHERE m.version = '@apres@'
                            AND m.sorte IN (@sortes@))
         AND NOT EXISTS (SELECT 1 FROM private.contrats_versions v WHERE v.sorte = v_sorte AND v.version = '@apres@');

  IF v_neuve THEN
    -- Tenue jusqu'a la fin : la direction ne la remplace pas pendant la copie ; un enseignant peut la signer.
    SELECT v.* INTO v_avant FROM private.contrats_versions v WHERE v.sorte = v_sorte AND v.version = '@avant@' FOR SHARE;
    IF v_avant.version IS NULL OR v_avant.remplacee_le IS NOT NULL
       OR EXISTS (SELECT 1 FROM private.contrats_versions v WHERE v.sorte = v_sorte AND v.version > '@avant@') THEN
      RAISE EXCEPTION 'contrat enseignant : la version @avant@ n''est plus la derniere, rien n''est change';
    END IF;
    v_autres := (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(v) ORDER BY v.sorte, v.version) FROM private.contrats_versions v);
  END IF;

  FOR c IN SELECT * FROM (VALUES
@phrases@
    ) x(langue, avant, apres, empreinte_avant, empreinte_apres) LOOP
    IF v_neuve THEN
      v_corps := (SELECT m.corps FROM private.contrats_modeles m
                   WHERE m.sorte = v_sorte AND m.version = '@avant@' AND m.langue = c.langue);
      IF pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(v_corps, 'UTF8')), 'hex') IS DISTINCT FROM c.empreinte_avant THEN
        RAISE EXCEPTION 'contrat enseignant : le texte @avant@ (%) n''est pas celui attendu, rien n''est change', c.langue;
      END IF;
      IF pg_catalog.array_length(pg_catalog.string_to_array(v_corps, c.avant), 1) IS DISTINCT FROM 2 THEN
        RAISE EXCEPTION 'contrat enseignant : la phrase n''est pas une seule fois dans le texte (%), rien n''est change', c.langue;
      END IF;
      INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
      SELECT m.sorte, '@apres@', m.langue, pg_catalog.replace(m.corps, c.avant, c.apres), m.points
        FROM private.contrats_modeles m
       WHERE m.sorte = v_sorte AND m.version = '@avant@' AND m.langue = c.langue;
    END IF;
    -- Au premier passage comme au second : le texte pose est celui qui a ete relu, et les points importants n'ont pas bouge.
    IF NOT EXISTS (SELECT 1 FROM private.contrats_modeles n
                     JOIN private.contrats_modeles a ON a.sorte = n.sorte AND a.langue = n.langue AND a.version = '@avant@'
                    WHERE n.sorte = v_sorte AND n.version = '@apres@' AND n.langue = c.langue AND n.points = a.points
                      AND pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(n.corps, 'UTF8')), 'hex') = c.empreinte_apres) THEN
      RAISE EXCEPTION 'contrat enseignant : le texte @apres@ (%) n''est pas celui attendu, rien n''est change', c.langue;
    END IF;
  END LOOP;

  FOR c IN SELECT * FROM (VALUES
@annexes@
    ) x(sorte, langue, empreinte) LOOP
    IF v_neuve THEN
      INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points)
      SELECT m.sorte, '@apres@', m.langue, m.corps, m.points FROM private.contrats_modeles m
       WHERE m.sorte = c.sorte AND m.version = '@avant@' AND m.langue = c.langue;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM private.contrats_modeles n
                     JOIN private.contrats_modeles a ON a.sorte = n.sorte AND a.langue = n.langue AND a.version = '@avant@'
                    WHERE n.sorte = c.sorte AND n.version = '@apres@' AND n.langue = c.langue AND n.corps = a.corps AND n.points = a.points
                      AND pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(n.corps, 'UTF8')), 'hex') = c.empreinte) THEN
      RAISE EXCEPTION 'contrat enseignant : une annexe n''est pas recopiee sans changement (% %), rien n''est change', c.sorte, c.langue;
    END IF;
  END LOOP;

  IF v_neuve THEN
    INSERT INTO private.contrats_versions (sorte, version, version_cadre) VALUES (v_sorte, '@apres@', v_avant.version_cadre);
  END IF;
  -- Le cadre religieux est celui que l'enseignant signe aujourd'hui.
  IF NOT EXISTS (SELECT 1 FROM private.contrats_versions n
                   JOIN private.contrats_versions a ON a.sorte = n.sorte AND a.version = '@avant@' AND a.version_cadre = n.version_cadre
                  WHERE n.sorte = v_sorte AND n.version = '@apres@') THEN
    RAISE EXCEPTION 'contrat enseignant : la version @apres@ n''est pas entiere, rien n''est change';
  END IF;
  IF NOT v_neuve THEN
    RAISE NOTICE 'contrat enseignant : la version @apres@ est deja posee, rien n''est change';
    RETURN;
  END IF;

  -- Chaque valeur du texte se remplit avec les reglages du jour, dans les trois langues ; sinon rien n'est change.
  PERFORM private.contrat_rendre(v_sorte, '@apres@', l, private.contrat_chiffres(), NULL, NULL)
     FROM pg_catalog.unnest(ARRAY['fr', 'en', 'ar']) l;
  IF v_autres IS DISTINCT FROM (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(v) ORDER BY v.sorte, v.version)
       FROM private.contrats_versions v WHERE (v.sorte, v.version) <> (v_sorte, '@apres@')) THEN
    RAISE EXCEPTION 'contrat enseignant : une autre version a bouge, rien n''est change';
  END IF;
END
$phrase$;
"""

# Les quatre nombres du cours individuel, lus dans les reglages de la direction.
DEBUT = """
DO $nombres$
DECLARE
  c record;
  v_def text;
BEGIN
  FOR c IN SELECT * FROM (VALUES
      ('private.contrat_chiffres()', '91f51d13581fc10b65982847c3f2882c',
       $a$('reponse', 'contrat.reponse_jours')$a$,
       $a$('reponse', 'contrat.reponse_jours'),
            ('individuel_prix_enfant', 'individuel.prix_mensuel_mineur'),
            ('individuel_prix_adulte', 'individuel.prix_mensuel_adulte_mineur'),
            ('individuel_duree', 'individuel.duree_minutes'), ('individuel_seances', 'individuel.seances_par_semaine')$a$),
      ('private.contrat_valeurs(jsonb,text)', '8b121b0d9787f74245b883a02368eee2',
       $a$ARRAY['taux_enfant', 'taux_adulte', 'prix_enfant', 'prix_adulte']$a$,
       $a$ARRAY['taux_enfant', 'taux_adulte', 'prix_enfant', 'prix_adulte',
                                    'individuel_prix_enfant', 'individuel_prix_adulte']$a$),
      ('private.contrat_valeurs(jsonb,text)', NULL,
       $a$('reponse', 'jour')$a$, $a$('reponse', 'jour'), ('individuel_duree', 'minute'), ('individuel_seances', 'seance')$a$)
    ) x(fonction, empreinte, ancre, texte) LOOP
    v_def := pg_catalog.pg_get_functiondef(c.fonction::pg_catalog.regprocedure);
    IF c.empreinte IS NOT NULL AND pg_catalog.md5(v_def) <> c.empreinte THEN
      RAISE EXCEPTION 'contrats : % a change (md5 %), rien n''est installe', c.fonction, pg_catalog.md5(v_def);
    END IF;
    IF pg_catalog.array_length(pg_catalog.string_to_array(v_def, c.ancre), 1) <> 2 THEN
      RAISE EXCEPTION 'contrats : ancre inattendue dans %, rien n''est installe', c.fonction;
    END IF;
    EXECUTE pg_catalog.replace(v_def, c.ancre, c.texte);
  END LOOP;
END
$nombres$;
"""

FIN = f"""
-- La version se pose avec ses trois langues. La poser ne demande rien a personne : elle remplace celle en vigueur quand la
-- direction la signe dans l'application. Le contrat de l'enseignant ne bouge pas.
DO $version$
DECLARE
  v_avant jsonb := (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(v) ORDER BY v.sorte, v.version) FROM private.contrats_versions v);
  l text;
BEGIN
  IF (SELECT pg_catalog.count(*) FROM private.contrats_modeles m
       WHERE m.sorte = 'family_service_contract' AND m.version = '{VERSION}') <> 3 THEN
    RAISE EXCEPTION 'contrats : il manque une langue, rien n''est installe';
  END IF;
  INSERT INTO private.contrats_versions (sorte, version, version_cadre) VALUES ('family_service_contract', '{VERSION}', NULL);
  -- Chaque valeur du texte se remplit avec les reglages du jour, dans les trois langues ; sinon rien n'est installe.
  FOREACH l IN ARRAY ARRAY['fr', 'en', 'ar'] LOOP
    PERFORM private.contrat_rendre('family_service_contract', '{VERSION}', l, private.contrat_chiffres(), NULL, NULL);
  END LOOP;
  IF v_avant IS DISTINCT FROM (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(v) ORDER BY v.sorte, v.version)
       FROM private.contrats_versions v WHERE (v.sorte, v.version) <> ('family_service_contract', '{VERSION}')) THEN
    RAISE EXCEPTION 'contrats : une autre version a bouge, rien n''est installe';
  END IF;
END
$version$;
"""


def lisible(nom: str, langue: str) -> str:
    v = valeurs(langue)
    version = VERSIONS.get(nom, VERSION_ENSEIGNANT)
    sens = ("<div dir=\"rtl\">\n\n", "\n\n</div>\n") if langue == "ar" else ("", "\n")
    en_vigueur = EN_VIGUEUR.get(version)
    etat = {"fr": f"en vigueur depuis le {en_vigueur}", "en": f"in force since {en_vigueur}",
            "ar": f"ساري المفعول منذ {en_vigueur}"} if en_vigueur else {
            "fr": "prête mais pas encore en vigueur", "en": "ready but not yet in force", "ar": "جاهز ولم يدخل حيّز النفاذ بعد"}
    note = {"fr": f"Version {version}, {etat['fr']}. Les nombres sont ceux des réglages du {RELEVE}.",
            "en": f"Version {version}, {etat['en']}. Figures as set on {RELEVE}.",
            "ar": f"الإصدار {version}، {etat['ar']}. والأرقام مأخوذة من إعدادات يوم {RELEVE}."}[langue]
    sortie = [f"# {TITRES[nom][LANGUES.index(langue)]}", f"*{note}*"]
    pts = points(nom, langue)
    if pts:
        sortie.append({"fr": "## Les points importants", "en": "## Key points", "ar": "## أبرز البنود"}[langue])
        sortie.append("\n".join(f"- **{remplir(p['titre'], v)}** : {remplir(p['texte'], v)}" for p in pts))
        sortie.append({"fr": "## Le texte entier", "en": "## The full text", "ar": "## النص الكامل"}[langue])
    for bloc in remplir(lire(nom, langue), v).split("\n\n"):
        premiere, _, corps = bloc.partition("\n")
        if not corps:
            sortie.append(premiere)
            continue
        paragraphes, liste = [f"### {premiere}"], []
        for ligne in corps.split("\n"):
            if ligne.startswith("- "):
                liste.append(ligne)
                continue
            if liste:
                paragraphes.append("\n".join(liste))
                liste = []
            paragraphes.append(ligne)
        if liste:
            paragraphes.append("\n".join(liste))
        sortie.append("\n\n".join(paragraphes))
    return sens[0] + "\n\n".join(sortie) + sens[1]


def sorties() -> dict[Path, str]:
    s = {DOSSIER / f"{SORTIES[nom]}-{l}.md": lisible(nom, l) for nom in SORTES for l in LANGUES}
    return s | migrations()


def main() -> int:
    controler()
    ecarts = [c for c, t in sorties().items() if not c.exists() or c.read_text(encoding="utf-8") != t]
    if "--verifier" in sys.argv:
        for c in ecarts:
            print(f"a regenerer : {c.relative_to(RACINE)}")
        return 1 if ecarts else 0
    for c, t in sorties().items():
        c.write_text(t, encoding="utf-8")
    print(f"{len(sorties())} fichiers, {len(ecarts)} changes")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
