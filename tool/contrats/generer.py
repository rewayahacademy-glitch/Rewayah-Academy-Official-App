#!/usr/bin/env python3
"""Les textes des contrats, une seule source : docs/current/CONTRATS-1222/modeles/.

Deux sorties, jamais ecrites a la main :
  - la migration qui pose les modeles en base (le serveur remplit les jetons au moment de la signature) ;
  - les versions lisibles, avec les valeurs du jour, dans docs/current/CONTRATS-1222/.

  python3 tool/contrats/generer.py             ecrit les deux
  python3 tool/contrats/generer.py --verifier  dit si une sortie ne suit plus les modeles (code 1)
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

RACINE = Path(__file__).resolve().parents[2]
DOSSIER = RACINE / "docs/current/CONTRATS-1222"
MODELES = DOSSIER / "modeles"
MIGRATION = RACINE / "supabase/migrations/20261225110000_contrats_textes.sql"
VERSION = "2026-12-22"
LANGUES = ("fr", "en", "ar")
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
    "contrat-enseignant": ("Contrat de prestation de services d'enseignement", "Contract for teaching services",
                           "عقد تقديم خدمات التعليم"),
    "contrat-famille": ("Contrat de la famille", "Family contract", "عقد الأسرة"),
    "code-conduite": ("Annexe 1 : code de conduite", "Annex 1: code of conduct", "الملحق 1: مدونة السلوك"),
    "remuneration": ("Annexe 3 : conditions de rémunération", "Annex 3: pay conditions", "الملحق 3: شروط المكافأة"),
    "information-visites": ("Annexe 4 : visites, mesures et enregistrement", "Annex 4: visits, measures and recording",
                            "الملحق 4: الزيارات والقياسات والتسجيل"),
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

# Les valeurs lues en base le 22/12/2026, et les quatre delais proposes. Elles ne servent qu'aux versions lisibles.
JOUR = {
    "part_enfant": 450, "part_adulte": 470, "part_absent": 500, "taux_enfant": 190, "taux_adulte": 157,
    "prix_enfant": 5500, "prix_adulte": 6500, "remise_2": 80, "remise_3": 150, "seances_mois": 13, "jour_paie": 5,
    "capacite_enfant": 5, "capacite_adulte": 6, "jour_suspension": 4, "jour_place": 15,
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
    "preavis_fin": (14, "jour"), "preavis_taux": (30, "jour"), "preavis_prix": (30, "jour"), "non_sollicitation": (6, "mois"),
    "reponse": (30, "jour"),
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
    v |= {k: argent(j[k], langue) for k in ("taux_enfant", "taux_adulte", "prix_enfant", "prix_adulte")}
    v |= {k: duree(n, u, langue) for k, (n, u) in DUREES.items()}
    e, a, dm = j["taux_enfant"], j["taux_adulte"], DUREES
    v["mois_enfant"] = argent(e * dm["duree_enfant"][0] * j["seances_mois"] // 6000 * 100, langue)
    v["mois_adulte"] = argent(a * dm["duree_adulte"][0] * j["seances_mois"] // 6000 * 100, langue)
    v["ex_enfant_plein"] = argent(round(e * j["capacite_enfant"] * dm["duree_enfant"][0] / 60), langue)
    v["ex_enfant_un_absent"] = argent(round(e * ((j["capacite_enfant"] - 1) * 1000 + j["part_absent"]) * dm["duree_enfant"][0] / 60000), langue)
    v["ex_adulte_plein"] = argent(round(a * j["capacite_adulte"] * dm["duree_adulte"][0] / 60), langue)
    v |= {"contact": "support@rewayahacademy.com", "version_conduite": VERSION, "version_cadre": "2026-11-07",
          "version_remuneration": VERSION, "version_information": VERSION}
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
        jetons = {l: sorted(JETON.findall(lire(nom, l))) for l in LANGUES}
        assert jetons["fr"] == jetons["en"] == jetons["ar"], f"{nom} : les jetons different selon la langue"
        nombres = {l: len(lire(nom, l).split("\n\n")) for l in LANGUES}
        assert len(set(nombres.values())) == 1, f"{nom} : pas le meme nombre d'articles {nombres}"
        for l in LANGUES:
            assert "—" not in lire(nom, l) and "–" not in lire(nom, l), f"{nom}.{l} : tiret long"
        assert len({len(points(nom, l)) for l in LANGUES}) == 1, f"{nom} : pas le meme nombre de points"
        for l in LANGUES:
            remplir(lire(nom, l) + "".join(p["titre"] + p["texte"] for p in points(nom, l)), valeurs(l))


def migration() -> str:
    lignes = []
    for nom, sorte in SORTES.items():
        for l in LANGUES:
            pts = json.dumps(points(nom, l), ensure_ascii=False)
            lignes.append(f"  ('{sorte}', '{VERSION}', '{l}', $texte${lire(nom, l)}$texte$,\n   $points${pts}$points$::jsonb)")
    return ENTETE + ",\n".join(lignes) + ";\n" + PIED


ENTETE = f"""-- Les textes des contrats, version {VERSION} : contrat de l'enseignant, contrat de la famille, et les annexes nouvelles.
--
-- Fichier genere par tool/contrats/generer.py depuis docs/current/CONTRATS-1222/modeles/ : corriger la-bas.
-- Un nombre n'est jamais ecrit ici : les jetons entre accolades sont remplis par le serveur, depuis les reglages, au
-- moment ou la personne lit, puis figes dans l'exemplaire qu'elle signe.
-- Poser un texte ne demande rien a personne : il devient demande quand la direction le met en vigueur dans l'application.
-- Les textes deja signes ne sont pas touches. Aucun mot d'effacement.

DO $preflight$
BEGIN
  IF pg_catalog.to_regclass('private.contrats_modeles') IS NULL THEN
    RAISE EXCEPTION 'contrats : 20261225100000 doit etre installee avant, rien n''est installe';
  END IF;
  IF EXISTS (SELECT 1 FROM private.contrats_modeles m WHERE m.version = '{VERSION}') THEN
    RAISE EXCEPTION 'contrats : cette version est deja la, rien n''est installe';
  END IF;
END
$preflight$;

INSERT INTO private.contrats_modeles (sorte, version, langue, corps, points) VALUES
"""
PIED = f"""
INSERT INTO private.contrats_versions (sorte, version, version_cadre) VALUES
  ('teacher_service_contract', '{VERSION}',
   (SELECT r.version FROM public.contract_required_versions r WHERE r.contract_kind = 'teacher_religious_framework')),
  ('family_service_contract', '{VERSION}', NULL);

DO $postflight$
DECLARE
  v_n integer;
BEGIN
  SELECT count(*) INTO v_n FROM private.contrats_modeles m WHERE m.version = '{VERSION}';
  IF v_n <> {len(SORTES) * len(LANGUES)} THEN
    RAISE EXCEPTION 'contrats : % textes poses au lieu de {len(SORTES) * len(LANGUES)}', v_n;
  END IF;
  IF EXISTS (SELECT 1 FROM private.contrats_versions v WHERE v.en_vigueur_le IS NOT NULL) THEN
    RAISE EXCEPTION 'contrats : aucune version ne doit etre en vigueur a l''installation';
  END IF;
END
$postflight$;
"""


def lisible(nom: str, langue: str) -> str:
    v = valeurs(langue)
    sens = ("<div dir=\"rtl\">\n\n", "\n\n</div>\n") if langue == "ar" else ("", "\n")
    note = {"fr": f"Version {VERSION}, prête mais pas encore en vigueur. Les nombres sont ceux des réglages du 22/12/2026.",
            "en": f"Version {VERSION}, ready but not yet in force. The figures are those of the settings on 22/12/2026.",
            "ar": f"الإصدار {VERSION}، جاهز ولم يُعمل به بعد. والأرقام هي أرقام الإعدادات في 22/12/2026."}[langue]
    sortie = [f"# {TITRES[nom][LANGUES.index(langue)]}", f"*{note}*"]
    pts = points(nom, langue)
    if pts:
        sortie.append({"fr": "## L'essentiel", "en": "## The essentials", "ar": "## الخلاصة"}[langue])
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
    s[MIGRATION] = migration()
    return s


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
