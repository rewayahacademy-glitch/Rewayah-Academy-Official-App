"""Les images du site : de vrais ecrans de l'application sur l'arche de la marque, ou pas d'image du tout.

Directeur, 24/12/2026, devant le premier ecran : « Les personnages abstraits ici ne sont pas adaptes. » Aucune page ne montre plus
ni personnage ni objet dessine ; les photos des fondateurs restent. cadres.relire refuse tout ce qui n'est pas une fenetre, un
appareil ou une carte ; ces controles relisent aussi les pages construites, dans les cinq langues."""
import hashlib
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

C = build_site.cadres_mod
LANGUES = ("fr", "ar", "en", "es", "pt")
APPLICATION = ("fr", "ar", "en")
PAGES_AVEC_ECRANS = {"index", "cours", "familles", "adultes", "poular", "comment-ca-marche", "academie", "recrutement"}


class Compositions(unittest.TestCase):
    def test_chaque_image_montre_un_vrai_ecran_et_rien_d_autre(self) -> None:
        self.assertGreater(len(C.SCENES), 15)
        for ident in C.SCENES:
            for langue in APPLICATION:
                with self.subTest(image=ident, langue=langue):
                    self.assertEqual(C.controler(ident, langue), [])

    def test_le_controle_refuse_un_personnage_et_tout_dessin(self) -> None:
        # Un controle qui ne refuse rien ne prouve rien : chaque faute est posee expres, puis retiree.
        def fautes(poser) -> str:
            C.SCENES["essai"] = {"large": {"largeur": 800, "hauteur": 1000, "fonction": poser}}
            try:
                return " ; ".join(C.controler("essai"))
            finally:
                del C.SCENES["essai"]

        def base(d) -> None:
            d.fenetre(C.VIOLET)
            d.carte("profils", 100, 300, 500)

        silhouette = '<path d="M-68 0 C-70 -99 -68 -176 -68 -218 A68 68 0 0 1 68 -218 C68 -176 70 -99 68 0 Z" fill="#110E20"/>'
        self.assertEqual(fautes(base), "")
        self.assertIn("ni personnage ni objet", fautes(lambda d: (base(d), d.traces.append(silhouette))))
        self.assertIn("ni personnage ni objet", fautes(lambda d: (base(d), d.traces.append('<circle cx="9" cy="9" r="9" fill="#110E20"/>'))))
        self.assertIn("aucun ecran", fautes(lambda d: d.fenetre(C.VIOLET)))
        self.assertIn("plus d'un aplat", fautes(lambda d: (base(d), d.fenetre(C.LAVANDE))))
        self.assertIn("hors de la palette", fautes(lambda d: (base(d), d.pose("carte", '<path d="M0 0" fill="#FF0000"/>'))))
        self.assertIn("degrade", fautes(lambda d: (base(d), d.pose("carte", '<path d="M0 0" fill="#110E20" opacity=".5"/>'))))
        self.assertIn("sort de l'image", fautes(lambda d: (base(d), d.telephone(700, 700, 400, "accueil"))))
        self.assertIn("couvre", fautes(lambda d: (base(d), d.telephone(120, 100, 300, "accueil"))))
        self.assertIn("deforme", fautes(lambda d: (d.fenetre(C.VIOLET), d.telephone(300, 0, 200, "accueil", bas=990))))

    def test_en_arabe_la_composition_se_retourne_mais_jamais_l_ecran(self) -> None:
        for ident, compositions in C.SCENES.items():
            for ecran in compositions:
                droit, retourne = C.dessiner(ident, "ar", ecran=ecran), C.dessiner(ident, "ar", miroir=True, ecran=ecran)
                with self.subTest(image=ident, ecran=ecran):
                    self.assertIn(f'<g transform="translate({droit.largeur} 0) scale(-1 1)">', retourne.svg())
                    self.assertNotIn("scale(-1 1)", droit.svg())
                    for a, b in zip(droit.captures, retourne.captures):
                        self.assertAlmostEqual(a["x"] + a["l"] / 2, droit.largeur - (b["x"] + b["l"] / 2))
                        self.assertEqual((a["y"], a["l"], a["h"]), (b["y"], b["l"], b["h"]))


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

    def langue(self, fichier: Path) -> str:
        return fichier.relative_to(self.sortie).parts[0]

    def test_aucune_page_ne_montre_un_personnage_ni_un_objet_dessine(self) -> None:
        for fichier, source in self.pages.items():
            with self.subTest(page=str(fichier.relative_to(self.sortie))):
                figures = re.findall(r'<figure class="scene ecran .*?</figure>', source, re.S)
                for figure in figures:
                    self.assertIn("ecran__capture", figure)
                    for balise in re.findall(r"<(?:path|rect|circle|ellipse|line|polygon|text|image)\b[^>]*>", figure):
                        self.assertRegex(balise, r'data-piece="(fenetre|appareil|carte|ombre)"')
                # Hors de ces cadres, un svg de la page est une icone, jamais une illustration.
                reste = re.sub(r'<figure class="scene ecran .*?</figure>', "", source, flags=re.S)
                for l, h in re.findall(r'<svg[^>]*viewBox="0 0 (\d+) (\d+)"', reste):
                    self.assertLessEqual(max(int(l), int(h)), 256, "un dessin dans la page")
                self.assertNotRegex(source, r'class="(bab|bras|piece)"|data-bracelet|data-livre')

    def test_une_image_n_est_montree_qu_a_un_endroit_du_site(self) -> None:
        lieux: dict[str, list[str]] = {}
        for fichier, source in self.pages.items():
            if self.langue(fichier) == "fr":
                for ident in set(re.findall(r'<figure class="scene ecran ecran--([a-z-]+)', source)):
                    lieux.setdefault(ident, []).append(fichier.stem)
        self.assertEqual(set(lieux), set(C.SCENES), "une image n'est montree nulle part, ou une page montre une image inconnue")
        self.assertEqual({i: l for i, l in lieux.items() if len(l) > 1}, {})
        self.assertEqual({l[0] for l in lieux.values()}, PAGES_AVEC_ECRANS)

    def test_une_page_ne_demande_pas_une_image_qu_elle_ne_montre_pas(self) -> None:
        # Deux compositions en haut de page, l'ordinateur et le telephone : jusqu'au 25/12/2026, un telephone telechargeait aussi celle de
        # l'ordinateur (46 Ko pour rien sur Familles), et la sienne en dernier. Paresseuse et cachee, une image n'est jamais demandee.
        ailleurs = {"large": "(max-width: 599px)", "tel": "(min-width: 600px)"}
        for fichier, source in self.pages.items():
            for morceau in re.split(r'(?=<span class="scene__cadre)', source)[1:]:
                sorte = re.match(r'<span class="scene__cadre scene__cadre--(large|tel)">', morceau)
                for avant, balise in re.findall(r'(<picture><source [^>]*>)?(<img [^>]*>)', morceau) if sorte else []:
                    if "assets/app-" in balise and 'loading="lazy"' not in balise:
                        with self.subTest(page=str(fichier.relative_to(self.sortie)), sorte=sorte.group(1)):
                            self.assertIn(f'media="{ailleurs[sorte.group(1)]}" srcset="data:image/gif', avant)
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        self.assertIn("@media (max-width: 599px) { .ecran > .scene__cadre--tel { display: block; } .ecran > .scene__cadre--large { display: none; } }", css)

    def test_chaque_ecran_se_decrit_dans_la_langue_de_la_page(self) -> None:
        francais = {c["alt"] for c in self.images["captures"].values()}
        for fichier, source in self.pages.items():
            for alt in re.findall(r'<span class="ecran__capture[^>]*>(?:<picture><source [^>]*>)?<img [^>]*alt="([^"]*)"', source):
                with self.subTest(page=str(fichier.relative_to(self.sortie)), alt=alt[:60]):
                    self.assertGreaterEqual(len(alt), 40)
                    if self.langue(fichier) in LANGUES[1:]:
                        self.assertNotIn(alt.replace("\u00a0", " ").replace("\u202f", " ").replace("\u2060", ""), francais)
                    if self.langue(fichier) in ("es", "pt"):
                        self.assertRegex(alt, "en inglés|em inglês")

    def test_les_ecrans_sont_dans_la_langue_de_la_page_et_disent_quand_ils_ne_le_sont_pas(self) -> None:
        attendue = {"fr": "fr", "ar": "ar", "en": "en", "es": "en", "pt": "en"}
        vues = 0
        for fichier, source in self.pages.items():
            noms = re.findall(r'/fr/assets/app-([a-z-]+)-(fr|ar|en)-\d+\.webp', source)
            if not noms:
                continue
            vues += 1
            with self.subTest(page=str(fichier.relative_to(self.sortie))):
                self.assertEqual({l for _, l in noms}, {attendue[self.langue(fichier)]})
                # Une seule mention par page, sous la premiere image : ce sont des donnees de demonstration.
                mentions = re.findall(r'<figcaption class="ecran__mention">([^<]+)</figcaption>', source)
                self.assertEqual(len(mentions), 1)
                if self.langue(fichier) in ("es", "pt"):
                    self.assertRegex(mentions[0], r"en inglés|em inglês")
        self.assertEqual(vues, len(PAGES_AVEC_ECRANS) * len(LANGUES))

    def test_chaque_fichier_d_ecran_existe_sert_et_pese_peu(self) -> None:
        attendus = {f"app-{nom}-{langue}-{largeur}.webp" for nom, c in self.images["captures"].items() for langue in APPLICATION for largeur in c["largeurs"]}
        self.assertEqual({f.name for f in (SITE / "assets").glob("app-*")}, attendus)
        montres = {c["nom"] for ident, compositions in C.SCENES.items() for ecran in compositions for c in C.dessiner(ident, ecran=ecran).captures}
        self.assertEqual(montres, set(self.images["captures"]), "un ecran decoupe que le site ne montre pas, ou l'inverse")
        for nom in attendus:
            with self.subTest(fichier=nom):
                self.assertLess((SITE / "assets" / nom).stat().st_size, 60 * 1024)

    def test_une_image_refaite_change_d_adresse(self) -> None:
        # Un navigateur garde une image un jour, et peut la montrer encore une semaine : sous la meme adresse, un ecran refait restait l'ancien
        # chez qui etait deja venu, et son film ne commencait plus sur la meme image.
        vues = set()
        for fichier, source in self.pages.items():
            for nom, version in re.findall(r"/fr/assets/((?:app|scene)-[\w-]+\.webp)(?:\?v=(\w+))?", source):
                vues.add(nom)
                with self.subTest(page=str(fichier.relative_to(self.sortie)), image=nom):
                    self.assertEqual(version, hashlib.sha256((self.sortie / "fr" / "assets" / nom).read_bytes()).hexdigest()[:10])
        self.assertEqual({n for n in vues if n.startswith("app-")}, {f.name for f in (SITE / "assets").glob("app-*")})
        self.assertTrue(any(n.startswith("scene-portrait-") for n in vues))

    def test_la_composition_du_telephone_remplace_celle_de_l_ordinateur_jamais_les_deux(self) -> None:
        doubles = {ident for ident, compositions in C.SCENES.items() if "tel" in compositions}
        self.assertIn("accueil-telephone", doubles)
        for fichier, source in self.pages.items():
            for ident, figure in re.findall(r'<figure class="scene ecran ecran--([a-z-]+)(.*?)</figure>', source, re.S):
                with self.subTest(page=str(fichier.relative_to(self.sortie)), image=ident):
                    self.assertEqual(figure.count("scene__cadre--tel"), int(ident in doubles))
                    self.assertEqual(figure.count("scene__cadre--large"), int(ident in doubles))
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        self.assertIn(".ecran > .scene__cadre--tel { display: none; }", css)
        self.assertIn("@media (max-width: 599px) { .ecran > .scene__cadre--tel { display: block; } .ecran > .scene__cadre--large { display: none; } }", css)

    def test_aucun_ancien_rendu(self) -> None:
        for dossier in (SITE / "assets", self.sortie / "fr" / "assets"):
            self.assertEqual([f.name for f in dossier.glob("scene-*") if not f.name.startswith("scene-portrait-")], [])


if __name__ == "__main__":
    unittest.main()
