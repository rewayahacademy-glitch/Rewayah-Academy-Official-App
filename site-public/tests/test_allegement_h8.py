"""H8 (17/12/2026) : revue d'allegement et de verite du site public.

Regles de construction gardees ici :
- aucun script externe ne bloque l'affichage (tous differes) ;
- toute image porte sa largeur et sa hauteur ;
- les polices des citations arabes (466 Ko) ne se demandent qu'apres le chargement quand JavaScript est la ;
- aucune promesse que l'application ne tient pas : prix en dollars sans phrase sur les taxes calculees a l'achat ni sur la
  conversion par la banque, aucun delai chiffre promis aux candidats.
"""
import html
import importlib.util
import json
import os
import re
import sys
import tempfile
import unittest
import unittest.mock
from pathlib import Path

import balises

SITE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SITE))
SPEC = importlib.util.spec_from_file_location("build_site_h8", SITE / "build_site.py")
B = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(B)

_SORTIE: dict[str, Path] = {}


def sortie() -> Path:
    if "dossier" not in _SORTIE:
        dossier = Path(tempfile.mkdtemp(prefix="site-h8-"))
        with unittest.mock.patch.dict(os.environ, {"RA_LANGUES": ""}):
            B.build(dossier, "https://rewayahacademy.com", True)
        _SORTIE["dossier"] = dossier
    return _SORTIE["dossier"]


def pages() -> list[Path]:
    return [p for p in sorted(sortie().rglob("*.html")) if p.relative_to(sortie()).parts[0] in ("fr", "en", "es", "pt", "ar")]


class Allegement(unittest.TestCase):
    def test_aucun_script_externe_ne_bloque_l_affichage(self) -> None:
        for page in pages():
            for balise, _ in balises.elements(page.read_text(encoding="utf-8"), "script"):
                if "src" in balise:
                    self.assertTrue("defer" in balise or "async" in balise or balise.get("type") == "module", f"{page.name} : {balise}")

    def test_toute_image_est_dimensionnee(self) -> None:
        for page in pages():
            for balise in re.findall(r"<img\b[^>]*>", page.read_text(encoding="utf-8")):
                self.assertRegex(balise, r"\bwidth=\"\d+\"", f"{page.name} : {balise[:80]}")
                self.assertRegex(balise, r"\bheight=\"\d+\"", f"{page.name} : {balise[:80]}")

    def test_les_polices_des_citations_attendent_le_chargement_avec_javascript(self) -> None:
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        js = (SITE / "styles" / "motion.js").read_text(encoding="utf-8")
        self.assertRegex(css, r'html\.js:not\(\[lang="ar"\]\):not\(\.polices-citations\)\s*\{[^}]*--police-coran: \'Noto Naskh Arabic\'')
        self.assertIn("polices-citations", js)

    def test_le_fil_ne_mesure_pas_toute_la_page_avant_le_chargement(self) -> None:
        js = (SITE / "styles" / "motion.js").read_text(encoding="utf-8")
        self.assertIn("mesurerVoyage(true);", js)
        self.assertIn("document.readyState !== 'complete'", js)


class VeriteDesTextes(unittest.TestCase):
    PHRASES = ("taxes éventuelles", "banque convertit", "any taxes are calculated", "your bank converts",
               "impuestos eventuales", "su banco convierte", "impostos eventuais", "seu banco converte", "o seu banco converte",
               "الضرائب المحتملة", "مصرفكم المبلغ", "taxes éventuelles sont indiquées",
               # Restees en arabe seulement jusqu'au 23/12/2026 : « taxes comprises » (Aide), « les taxes qui pourraient s'y
               # ajouter » (accueil), « quant au montant final et aux taxes » (Tarifs). Aucune taxe ne s'ajoute aujourd'hui.
               "شاملًا الضرائب", "من ضرائب", "المبلغ النهائي والضرائب")

    def test_aucune_phrase_sur_les_taxes_calculees_a_l_achat_ni_sur_la_conversion_par_la_banque(self) -> None:
        for page in pages():
            texte = page.read_text(encoding="utf-8").lower()
            for phrase in self.PHRASES:
                self.assertNotIn(phrase.lower(), texte, f"{page.relative_to(sortie())} : « {phrase} »")

    @staticmethod
    def visible(page: Path) -> str:
        """Ce qu'une famille lit, et ce que Google affiche (description) ; ni les scripts, ni leurs donnees."""
        brut = page.read_text(encoding="utf-8")
        description = re.search(r'<meta name="description" content="([^"]*)"', brut)
        return (html.unescape(description.group(1) if description else "") + "\n" + balises.texte(brut)).lower().replace("’", "'")

    def test_un_seul_mois_a_la_fois_aucun_paiement_d_avance_annonce(self) -> None:
        # H22 (directeur, 18/12/2026) : « par defaut, il ne peut payer qu'un seul mois ». L'accueil et la description de Tarifs
        # annoncaient encore le paiement d'avance (23/12/2026). Les pages juridiques gardent la regle de remboursement.
        if B.tarifs_mod.choix_de_paiement(B.tarifs_mod.tarifs_depuis_fichier()):
            self.skipTest("la politique permet de payer plusieurs mois")
        for page in pages():
            if "legal" in page.parts:
                continue
            texte = self.visible(page)
            for phrase in ("paiement d'avance", "paying in advance", "pago por adelantado", "pagamento antecipado", "الدفع المسبق",
                           "ما قد يترتّب عليه من ضرائب"):
                self.assertNotIn(phrase, texte, f"{page.relative_to(sortie())} : « {phrase} »")

    def test_les_centaines_sont_des_candidatures_pas_des_enseignants(self) -> None:
        # Des centaines de personnes ont postule ; elles n'enseignent pas toutes ici (23/12/2026).
        interdits = re.compile(r"(centaines d'enseignant|enseignantes se comptent par centaines|hundreds of teachers|centenares de profesores|"
                               r"cientos de profesores|centenas de professores|contam-se às centenas|مئات\w* المعلّمين|معلّماتنا بالمئات)")
        for page in pages():
            self.assertIsNone(interdits.search(self.visible(page)), str(page.relative_to(sortie())))

    def test_le_site_dit_qui_l_academie_choisit_pas_qui_donne_cours_en_ce_moment(self) -> None:
        """Pilote, 25/12/2026. L'academie choisit des enseignants et des enseignantes, et le site le dit (directeur, 30/11/2026). Qui
        donne cours en ce moment change avec les classes ouvertes : le site n'en sait rien, il ne l'annonce pas. La page « Autres
        chemins » decrit d'autres instituts : elle n'est pas regardee."""
        sans_voyelles = lambda t: re.sub("[\u064b-\u0652\u0670]", "", t)
        elles = {"fr": "enseignantes", "ar": "معلمات", "en": "men and women", "es": "profesoras", "pt": "professoras"}
        donnent = {"fr": r"donn\w+ (?:des )?cours|\benseignent\b|\baccompagnent\b", "ar": r"\b(?:و|ف)?[يت](?:درس|علم)(?:ون|ن)?\b",
                   "en": r"\bteach\b|\bgive (?:classes|lessons)\b", "es": r"\bdan clases?\b|\benseñan\b|\bimparten\b",
                   "pt": r"\bdão aulas?\b|\bensinam\b"}
        une_par_classe = {"fr": "son enseignant ou son enseignante", "ar": "معلمه أو معلمته", "en": "his or her teacher",
                          "es": "su profesor o su profesora", "pt": "o seu professor ou a sua professora"}
        for page in pages():
            langue = page.relative_to(sortie()).parts[0]
            if langue not in elles or page.name == "autres-chemins.html":
                continue
            corps = page.read_text(encoding="utf-8").split("<main", 1)[1]
            texte = " ".join(sans_voyelles(balises.texte("<main" + corps)).lower().split())
            with self.subTest(page=str(page.relative_to(sortie()))):
                # Un titre n'a pas de point : il se lit avec la phrase qui le suit (« Des enseignantes Ils enseignent… »).
                fautives = [f for f in re.split(r"(?<=[.!?؟]) ", texte) if elles[langue] in f and re.search(donnent[langue], f)]
                self.assertEqual(fautives, [])
                self.assertNotIn(une_par_classe[langue], texte)
                if page.name in ("index.html", "familles.html", "cours.html", "academie.html"):
                    self.assertIn(elles[langue], texte)

    def test_aucun_delai_chiffre_promis_aux_candidats(self) -> None:
        interdits = re.compile(r"(sous|within|dans les|en moins de|less than|dentro de|em menos de|en menos de)\s*\d+\s*"
                               r"(h\b|heures?|hours?|horas?|jours?|days?|dias|días)|خلال\s*\d+\s*(ساعة|ساعات|يوم|أيام)", re.I)
        for page in pages():
            if page.name != "recrutement.html":
                continue
            self.assertIsNone(interdits.search(page.read_text(encoding="utf-8")), str(page.relative_to(sortie())))
        for fichier in sorted((SITE / "content").glob("*.json")):
            self.assertNotRegex(fichier.read_text(encoding="utf-8"), r"48\s*(h\b|heures|hours|horas|ساعة)", fichier.name)

    # H22 (directeur, 18/12/2026) : « par défaut, il ne peut payer qu'un seul mois ». L'accueil et la description de Tarifs, celle
    # que Google affiche, annonçaient encore le paiement d'avance (24/12/2026).
    AVANCE = {"": "paiement d'avance", ".en": "paying in advance", ".ar": "الدفع المسبق", ".es": "pago por adelantado", ".pt": "pagamento antecipado"}
    MOIS_PAR_MOIS = {"fr": "Vous payez mois par mois,", "en": "You pay one month at a time,", "ar": "تدفعون شهرًا بشهر،",
                     "es": "Se paga mes a mes,", "pt": "Paga-se mês a mês,"}

    def test_aucun_paiement_d_avance_annonce(self) -> None:
        """On lit les phrases écrites à la main, pas les pages construites : la page Tarifs renomme d'elle-même les remises d'avance
        le jour où la direction ouvre plusieurs mois, et ce jour-là ce test ne doit pas arrêter la mise en ligne. Les pages
        juridiques gardent la règle de remboursement de ceux qui ont payé plusieurs mois."""
        for langue, avance in self.AVANCE.items():
            pages_ecrites = json.loads((SITE / "content" / f"pages{langue}.json").read_text(encoding="utf-8"))["pages"]
            for route, page in pages_ecrites.items():
                if not route.startswith("/fr/legal/"):
                    self.assertNotIn(avance, json.dumps(page, ensure_ascii=False).replace("’", "'").lower().replace("للدفع", "الدفع"),
                                     f"{langue or '.fr'} {route}")
        # L'accueil le dit une fois, dans la liste sous les prix.
        for langue, dite in self.MOIS_PAR_MOIS.items():
            texte = re.sub(r"<[^>]+>", "", (sortie() / langue / "index.html").read_text(encoding="utf-8")).replace("\u00a0", " ").replace("\u2060", "")
            self.assertEqual(texte.count(dite), 1, langue)

    # Directeur, 24/12/2026 (relayé par le pilote) : une séance annulée par l'académie ou par l'enseignant « reste due : elle est
    # reportée à une autre date » ; son prix n'est jamais rendu passé les 14 jours. Le site disait « est remplacée » ; l'arabe
    # disait « تُعوَّض », qui se lit aussi « est dédommagée ».
    REPORTEE = {"fr": "est reportée à une autre date", "en": "is moved to another date", "ar": "إلى موعد آخر",
                "es": "se aplaza a otra fecha", "pt": "é remarcada para outra data"}
    PAS_REPORTEE = {"fr": r"annulée par[^.]{0,60}(?:remplacée|remboursée|rendue?)", "en": r"cancelled by[^.]{0,60}(?:replaced|refunded)",
                    "ar": r"(?:تلغيها|ألغت)[^.]{0,60}(?:تُعوَّض|عوّضتها|تُردّ|رُدّت)", "es": r"cancelada por[^.]{0,60}(?:sustituye|reembolsa|devuelve)",
                    "pt": r"cancelada pel[^.]{0,60}(?:substituída|reembolsada|devolvida)"}

    def test_une_seance_annulee_est_reportee_a_une_autre_date(self) -> None:
        for langue, dite in self.REPORTEE.items():
            for nom in ("index", "tarifs", "legal/conditions", "legal/annulation-remboursement"):
                texte = re.sub(r"<[^>]+>", "", (sortie() / langue / f"{nom}.html").read_text(encoding="utf-8")).replace("\u00a0", " ")
                self.assertEqual(texte.count(dite), 1, f"{langue}/{nom}")
            for page in sorted((sortie() / langue).rglob("*.html")):
                texte = re.sub(r"<[^>]+>", "", page.read_text(encoding="utf-8")).replace("\u00a0", " ")
                self.assertNotRegex(texte, self.PAS_REPORTEE[langue], str(page.relative_to(sortie())))

    def test_un_texte_juridique_porte_la_meme_version_dans_les_cinq_langues(self) -> None:
        # Le site promet une nouvelle version et une nouvelle date a chaque changement (Mentions). Un texte change dans une
        # langue sans les autres se verrait ici ; ni le numero ni la date ne sont recopies, ils peuvent donc changer librement.
        for route in ("conditions", "annulation-remboursement", "confidentialite"):
            entetes = {}
            for suffixe in self.AVANCE:
                pages_ecrites = json.loads((SITE / "content" / f"pages{suffixe}.json").read_text(encoding="utf-8"))["pages"]
                intro = pages_ecrites[f"/fr/legal/{route}"]["intro"]
                version = re.search(r"\b\d{4}-\d{2}-v\d+\b", intro)
                jour, annee = re.search(r"(?<!\d)(\d{1,2})(?!\d)\D+(\d{4})", intro[version.end():]).groups()
                entetes[suffixe or ".fr"] = (version.group(0), jour, annee)
            self.assertEqual(len(set(entetes.values())), 1, f"{route} : {entetes}")

    def test_l_accueil_ne_dit_pas_au_parent_qu_il_n_y_arrive_plus(self) -> None:
        # « You can no longer keep up the pace on your own » et « Vous ne tenez plus le rythme seul » (24/12/2026) : l'anglais disait
        # le contraire de ce qu'on voulait dire, le français se lisait des deux façons.
        enonce = {langue: re.sub(r"<[^>]+>", "", re.search(r'<p class="enonce__texte".*?</p>', (sortie() / langue / "index.html")
                  .read_text(encoding="utf-8"), re.S).group(0)).replace("\u00a0", " ") for langue in ("fr", "en")}
        self.assertIn("Le rythme ne repose plus sur vous.", enonce["fr"])
        self.assertNotRegex(enonce["fr"], r"ne tenez plus")
        self.assertNotRegex(enonce["en"], r"(?i)\bcan(?:not|'t|’t| no longer)\b")


if __name__ == "__main__":
    unittest.main()
