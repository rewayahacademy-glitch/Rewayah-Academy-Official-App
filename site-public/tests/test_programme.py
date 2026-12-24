"""Combien de temps durent les bases : le site dit les memes nombres que la decision, une seule source pour toutes les pages,
et jamais une promesse. Et une classe n'annonce que sa taille maximale."""
from __future__ import annotations

import importlib.util
import json
import os
import re
import shutil
import sys
import unittest
import unittest.mock
from datetime import date
from pathlib import Path

SITE = Path(__file__).resolve().parents[1]
REGLAGES = SITE.parent / "docs" / "current" / "pedagogie" / "REGLAGES.md"
SORTIE = SITE / "tests" / ".qa-programme"


def _module(nom: str):
    if nom in sys.modules:
        return sys.modules[nom]
    spec = importlib.util.spec_from_file_location(nom, SITE / f"{nom}.py")
    module = importlib.util.module_from_spec(spec)
    sys.modules[nom] = module
    spec.loader.exec_module(module)
    return module


PROGRAMME = _module("bloc_programme")
BUILDER = _module("build_site")


class DureesDecidees(unittest.TestCase):
    def test_les_nombres_sont_ceux_de_la_decision(self) -> None:
        """REGLAGES.md, partie 1 bis, ligne « Total » : 37 (48), 28 (36), 24 (31), 15 (20), decides le 14/10/2026."""
        texte = REGLAGES.read_text(encoding="utf-8")
        partie = texte.split("### 1 bis.", 1)[1].split("\n## ", 1)[0]
        entetes = next(l for l in partie.splitlines() if l.startswith("| Étape"))
        total = next(l for l in partie.splitlines() if l.startswith("| **Total**"))
        decides = [(int(a), int(b)) for a, b in re.findall(r"\*\*(\d+) \((\d+)\)\*\*", total)]
        ages = [c.strip() for c in entetes.strip("|").split("|")[1:]]
        self.assertEqual(ages, ["6-9 ans", "10-13 ans", "14-17 ans", "Adultes"])
        self.assertEqual([(t["prevues"], t["limite"]) for t in PROGRAMME.tranches()], decides)
        self.assertEqual([(t["de"], t["a"]) for t in PROGRAMME.tranches()], [(6, 9), (10, 13), (14, 17), (18, None)])

    def test_une_duree_n_est_jamais_une_promesse(self) -> None:
        self.assertIn("jamais une promesse", PROGRAMME.PRUDENCE)
        rendu = PROGRAMME.rendre_durees(str, str)
        self.assertIn("jamais une promesse", rendu)
        self.assertEqual(rendu.count('class="duree"'), 4)
        # La barre est a l'echelle : les quatre se comparent sur la meme mesure, la plus longue date limite.
        self.assertIn('style="--echelle: 48"', rendu)
        self.assertIn("--prevues: 37; --limite: 48", rendu)


class PagesDuSite(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        shutil.rmtree(SORTIE, ignore_errors=True)
        # D'autres fichiers de tests restreignent la construction au francais, pour tout le processus : ici, les cinq langues.
        with unittest.mock.patch.dict(os.environ, {"RA_LANGUES": ""}):
            BUILDER.build(SORTIE, "https://exemple.test", False, env={}, today=date(2026, 12, 23))

    @classmethod
    def tearDownClass(cls) -> None:
        shutil.rmtree(SORTIE, ignore_errors=True)

    def texte(self, page: str) -> str:
        source = (SORTIE / page).read_text(encoding="utf-8").split("<main", 1)[1]
        return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", source).replace("\u00a0", " ").replace("\u202f", " "))

    def test_les_durees_sont_dites_dans_chaque_langue(self) -> None:
        for langue in ("fr", "ar", "en", "es", "pt"):
            cours, aide, accueil = (self.texte(f"{langue}/{p}") for p in ("cours.html", "aide.html", "index.html"))
            for t in PROGRAMME.tranches():
                with self.subTest(langue=langue, tranche=t["de"]):
                    self.assertRegex(cours, rf"(?<!\d){t['prevues']}(?!\d)")
                    self.assertRegex(cours, rf"(?<!\d){t['limite']}(?!\d)")
                    self.assertRegex(aide, rf"(?<!\d){t['prevues']}(?!\d)")
                    self.assertRegex(accueil, rf"(?<!\d){t['prevues']}(?!\d)")

    def test_aucune_page_n_annonce_le_nombre_qui_ouvre_une_classe(self) -> None:
        """L'application ouvre une classe au nombre que le directeur regle (4 au 13/12/2026) ; tarifs_publics() rend encore 3.
        Tant que les deux ne disent pas la meme chose, le site dit la taille maximale, et rien d'autre."""
        interdits = {"fr": r"de 3 à [56]|[Dd]ès (?:3|trois) (?:élèves|inscrits)", "ar": r"من 3 إلى [56]", "en": r"3 to [56]", "es": r"de 3 a [56]", "pt": r"de 3 a [56]"}
        for langue, motif in interdits.items():
            for page in sorted((SORTIE / langue).rglob("*.html")):
                with self.subTest(page=str(page.relative_to(SORTIE))):
                    self.assertIsNone(re.search(motif, page.read_text(encoding="utf-8").replace("\u00a0", " ")))

    def test_le_numero_whatsapp_ne_se_voit_que_sur_la_page_contact(self) -> None:
        """Registre de la marque, M-36 (directeur, 22/12/2026) : il craint les spams. La page Contact a son accord (#1054) ;
        l'ajouter ailleurs demande une decision ecrite."""
        for page in SORTIE.rglob("*.html"):
            if page.name != "contact.html":
                with self.subTest(page=str(page.relative_to(SORTIE))):
                    self.assertIsNone(re.search(r"wa\.me|4620[ \u00a0]6465", page.read_text(encoding="utf-8")))

    def test_rien_n_est_facture_avant_l_ouverture_ne_se_dit_plus(self) -> None:
        """Depuis le 22/12/2026, le premier mois se paie avec la demande et se rend en entier si la classe n'ouvre pas : aucune
        page ne dit encore que rien n'est facture avant l'ouverture. Les Conditions et l'Annulation le disent tant que celles de
        l'application le disent (#1068 change les deux ensemble) ; des que l'application ne le dit plus, elles sont controlees
        aussi. Le numero de version ne suffit pas : « 2026-12-v1 » a deja servi a la seance reportee (#1104)."""
        juridique = json.loads((SITE.parent / "assets" / "i18n" / "fr.i18n.json").read_text(encoding="utf-8"))["juridique"]
        textes_app = json.dumps([juridique["conditions"], juridique["annulation"]], ensure_ascii=False).replace("’", "'")
        encore_dit = "rien n'est facturé" in textes_app
        interdits = {"fr": "rien n(?:'|’|&#x27;)est facturé", "ar": "أيّ فاتورة", "en": "nothing is charged", "es": "no se factura nada", "pt": "nada é cobrado"}
        for langue, motif in interdits.items():
            for page in ("legal/conditions.html", "legal/annulation-remboursement.html", "comment-ca-marche.html", "tarifs.html", "index.html"):
                texte = (SORTIE / langue / page).read_text(encoding="utf-8").replace("\u00a0", " ")
                if page.startswith("legal/") and encore_dit:
                    continue
                with self.subTest(langue=langue, page=page):
                    self.assertIsNone(re.search(motif, texte))


if __name__ == "__main__":
    unittest.main()
