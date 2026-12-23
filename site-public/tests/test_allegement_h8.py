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
import os
import re
import sys
import tempfile
import unittest
import unittest.mock
from pathlib import Path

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
            for balise in re.findall(r"<script\b[^>]*\bsrc=[^>]*>", page.read_text(encoding="utf-8")):
                self.assertRegex(balise, r"\b(defer|async)\b|type=\"module\"", f"{page.name} : {balise}")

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
               "الضرائب المحتملة", "مصرفكم المبلغ", "taxes éventuelles sont indiquées")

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
        return html.unescape((description.group(1) if description else "") + "\n"
                             + re.sub(r"<script\b.*?</script>|<[^>]+>", " ", brut, flags=re.S)).lower().replace("’", "'")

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

    def test_aucun_delai_chiffre_promis_aux_candidats(self) -> None:
        interdits = re.compile(r"(sous|within|dans les|en moins de|less than|dentro de|em menos de|en menos de)\s*\d+\s*"
                               r"(h\b|heures?|hours?|horas?|jours?|days?|dias|días)|خلال\s*\d+\s*(ساعة|ساعات|يوم|أيام)", re.I)
        for page in pages():
            if page.name != "recrutement.html":
                continue
            self.assertIsNone(interdits.search(page.read_text(encoding="utf-8")), str(page.relative_to(sortie())))
        for fichier in sorted((SITE / "content").glob("*.json")):
            self.assertNotRegex(fichier.read_text(encoding="utf-8"), r"48\s*(h\b|heures|hours|horas|ساعة)", fichier.name)


if __name__ == "__main__":
    unittest.main()
