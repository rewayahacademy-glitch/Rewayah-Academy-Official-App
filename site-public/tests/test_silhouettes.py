"""Les images du site (lot « images » du 23/12/2026) : des dessins au style Silhouette et de vraies captures de l'application.

Le controle du style vit dans silhouettes.controler (section H de la competence « style-silhouette-rewayah ») : un seul Bab par
image, le plus petit, de proportion 4 x 7 ; de l'air entre les personnes ; rien devant une capture ; le livre sur un pupitre ou
tenu ; les deux bracelets des femmes ; un aplat, les seules couleurs de la marque, ni degrade, ni flou, ni texte."""
import json
import os
import re
import sys
import tempfile
import unittest
import unittest.mock
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path

SITE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SITE))
import build_site  # noqa: E402

S = build_site.silhouettes_mod
LANGUES = ("fr", "ar", "en", "es", "pt")


class Dessins(unittest.TestCase):
    def test_chaque_dessin_respecte_le_style(self) -> None:
        self.assertGreater(len(S.SCENES), 40)
        for ident in S.SCENES:
            with self.subTest(dessin=ident):
                self.assertEqual(S.controler(ident), [])

    def test_en_arabe_le_dessin_se_retourne_mais_jamais_la_porte_du_logo_ni_une_lettre(self) -> None:
        for ident in S.SCENES:
            droit, retourne = S.dessiner(ident), S.dessiner(ident, miroir=True)
            with self.subTest(dessin=ident):
                self.assertIn(f'<g transform="translate({droit.largeur} 0) scale(-1 1)">', retourne.svg())
                self.assertNotIn("scale(-1 1)", droit.svg())
                # Une fente par Bab : elle est retournee une seconde fois, donc droite.
                self.assertEqual(retourne.svg().count(S.RETOURNE), 1)
                for a, b in zip(droit.captures, retourne.captures):
                    self.assertAlmostEqual(a["x"] + a["l"] / 2, droit.largeur - (b["x"] + b["l"] / 2))
                    self.assertEqual((a["y"], a["l"], a["h"]), (b["y"], b["l"], b["h"]))

    def test_le_controle_refuse_ce_que_le_style_interdit(self) -> None:
        # Un controle qui ne refuse rien ne prouve rien : chaque faute est posee expres, puis retiree.
        def fautes(poser) -> str:
            S.SCENES["essai"] = {"largeur": 800, "hauteur": 1000, "fonction": poser}
            try:
                return " ; ".join(S.controler("essai"))
            finally:
                del S.SCENES["essai"]

        def base(d) -> None:
            d.fenetre(S.VIOLET)
            d.arche(250, 940, 180, 420)
            d.bab(560, 940, 90, "bras-leve")

        self.assertEqual(fautes(base), "")
        self.assertIn("0 Bab", fautes(lambda d: d.fenetre(S.VIOLET).arche(250, 940, 180, 420)))
        self.assertIn("2 Bab", fautes(lambda d: (base(d), d.bab(700, 940, 60, "saut"))))
        self.assertIn("pas la plus petite", fautes(lambda d: (base(d), d.arche(720, 940, 70, 120))))
        self.assertIn("trop proches", fautes(lambda d: (base(d), d.arche(420, 940, 150, 300))))
        self.assertIn("ni sur un pupitre ni tenu", fautes(lambda d: (base(d), d.livre_tenu(560, 300, 1))))
        self.assertIn("couvre la capture", fautes(lambda d: (base(d), d.telephone(180, 300, 200, "accueil"))))
        self.assertIn("plus d'un aplat", fautes(lambda d: (base(d), d.fenetre(S.LAVANDE))))
        self.assertIn("hors de la palette", fautes(lambda d: (base(d), d.ajoute('<path d="M0 0" fill="#FF0000"/>'))))
        self.assertIn("degrade", fautes(lambda d: (base(d), d.ajoute('<filter id="f"/>'))))


class PagesEtImages(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.dossier = tempfile.TemporaryDirectory()
        cls.sortie = Path(cls.dossier.name)
        # D'autres fichiers de tests restreignent la construction au francais, pour tout le processus : ici, les cinq langues.
        with redirect_stdout(StringIO()), unittest.mock.patch.dict(os.environ, {"RA_LANGUES": ""}):
            build_site.build(cls.sortie, "https://exemple.test", False)
        cls.images = json.loads((SITE / "content" / "images.json").read_text(encoding="utf-8"))
        cls.pages = {f: f.read_text(encoding="utf-8") for f in sorted(cls.sortie.rglob("*.html"))}

    @classmethod
    def tearDownClass(cls) -> None:
        cls.dossier.cleanup()

    @staticmethod
    def dessins(source: str) -> list[str]:
        """Les dessins d'une page, dans l'ordre ; un dessin repris pour le telephone juste apres ne compte qu'une fois."""
        suite: list[str] = []
        for ident in re.findall(r'<figure class="scene dessin dessin--([a-z-]+)', source):
            if ident not in suite:
                suite.append(ident)
        return suite

    def test_seules_les_pages_arabes_retournent_leurs_dessins(self) -> None:
        for fichier, source in self.pages.items():
            dessins = re.findall(r'<svg role="img"[^>]*>(<g transform="translate\(\d+ 0\) scale\(-1 1\)">)?', source)
            with self.subTest(page=str(fichier.relative_to(self.sortie))):
                arabe = fichier.relative_to(self.sortie).parts[0] == "ar"
                self.assertTrue(all(bool(d) == arabe for d in dessins))

    def geste(self, ident: str) -> str:
        return next(a["geste"] for a in S.dessiner(ident).arches if a["bab"])

    def test_bab_ne_refait_jamais_le_geste_de_l_image_d_avant(self) -> None:
        for fichier, source in self.pages.items():
            suite = self.dessins(source)
            for avant, apres in zip(suite, suite[1:]):
                with self.subTest(page=str(fichier.relative_to(self.sortie)), images=f"{avant} puis {apres}"):
                    self.assertNotEqual(self.geste(avant), self.geste(apres))

    def test_un_dessin_n_est_montre_qu_a_un_seul_endroit_du_site(self) -> None:
        # Sauf celui d'un article : sur sa carte et en haut de l'article, c'est lui qu'on reconnait.
        lieux: dict[str, set[str]] = {}
        for fichier, source in self.pages.items():
            if fichier.relative_to(self.sortie).parts[0] == "fr" or fichier.name == "404.html":
                for ident in self.dessins(source):
                    lieux.setdefault(ident, set()).add(fichier.stem)
        self.assertEqual(set(lieux), set(S.SCENES), "un dessin n'est montre nulle part, ou une page montre un dessin inconnu")
        self.assertEqual({i: l for i, l in lieux.items() if len(l) > 1 and not i.startswith("article-")}, {})

    def test_chaque_image_dit_ce_qu_elle_montre_dans_la_langue_de_la_page(self) -> None:
        francais = {d["alt"] if isinstance(d, dict) else d for d in self.images["dessins"].values()} | {c["alt"] for c in self.images["captures"].values()}
        for fichier, source in self.pages.items():
            langue = fichier.relative_to(self.sortie).parts[0]
            for alt in re.findall(r'<svg role="img" aria-label="([^"]*)"', source) + re.findall(r'<span class="dessin__capture[^>]*><img [^>]*alt="([^"]*)"', source):
                with self.subTest(page=str(fichier.relative_to(self.sortie)), alt=alt[:60]):
                    self.assertGreaterEqual(len(alt), 15)
                    if langue in LANGUES[1:]:
                        self.assertNotIn(alt.replace("\u00a0", " ").replace("\u202f", " "), francais)

    def test_les_captures_sont_dans_la_langue_de_la_page_et_disent_quand_elles_ne_le_sont_pas(self) -> None:
        attendue = {"fr": "fr", "ar": "ar", "en": "en", "es": "en", "pt": "en"}
        vues = 0
        for fichier, source in self.pages.items():
            langue = fichier.relative_to(self.sortie).parts[0]
            noms = re.findall(r'/fr/assets/app-([a-z-]+)-(fr|ar|en)-\d+\.webp', source)
            if not noms:
                continue
            vues += 1
            with self.subTest(page=str(fichier.relative_to(self.sortie))):
                self.assertEqual({l for _, l in noms}, {attendue[langue]})
                # Une seule mention par page, sous la premiere capture : ce sont des donnees de demonstration.
                mentions = re.findall(r'<figcaption class="dessin__mention">([^<]+)</figcaption>', source)
                self.assertEqual(len(mentions), 1)
                if langue in ("es", "pt"):
                    self.assertRegex(mentions[0], r"en inglés|em inglês")
        self.assertEqual(vues, 4 * len(LANGUES))   # accueil, cours, familles, comment ca marche

    def test_chaque_capture_existe_et_pese_peu(self) -> None:
        for nom, c in self.images["captures"].items():
            for langue in ("fr", "ar", "en"):
                for largeur in c["largeurs"]:
                    fichier = SITE / "assets" / f"app-{nom}-{langue}-{largeur}.webp"
                    with self.subTest(fichier=fichier.name):
                        self.assertTrue(fichier.exists())
                        self.assertLess(fichier.stat().st_size, 60 * 1024)

    def test_la_page_du_coran_ne_se_montre_qu_a_la_page_des_cours(self) -> None:
        # Manifeste, §16 : le texte du Coran ne sort que des sources validees de l'application, jamais dans une publicite.
        for fichier, source in self.pages.items():
            if "app-salle-" in source:
                self.assertEqual(fichier.stem, "cours")

    def test_aucun_ancien_rendu(self) -> None:
        for dossier in (SITE / "assets", self.sortie / "fr" / "assets"):
            self.assertEqual([f.name for f in dossier.glob("scene-*") if not f.name.startswith("scene-portrait-")], [])


if __name__ == "__main__":
    unittest.main()
