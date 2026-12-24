"""Les ecrans animes (directeur, 24/12/2026 : « ces ecrans pourraient etre animes, montrer quelque chose, quelques actions, peut-etre de 3 a 4
secondes ou 5 »). Un film tourne dans la vraie application, sans son, leger, demande seulement quand on le regarde, et qu'on peut arreter.

Ce qui se voit (il joue, il s'arrete quand on passe, il commence sur l'image fixe) s'essaie dans un navigateur :
docs/current/SITE-AMELIORATION-2026-12-23/17-ECRANS-ANIMES.md. Ici, ce qui le ferait revenir en arriere."""
from __future__ import annotations

import importlib.util
import json
import os
import re
import struct
import sys
import tempfile
import unittest
import unittest.mock
from pathlib import Path

SITE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SITE))
_spec = importlib.util.spec_from_file_location("build_site_films", SITE / "build_site.py")
B = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(B)

JS = (SITE / "styles" / "motion.js").read_text(encoding="utf-8")
CSS = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
FILMS = sorted((SITE / "assets").glob("film-*"))
NOMS = ("accueil", "salle", "salle-telephone", "recitation")
IMAGES = json.loads((SITE / "content" / "images.json").read_text(encoding="utf-8"))["captures"]


def boites(donnees: bytes, chemin: tuple[str, ...]) -> list[bytes]:
    """Les boites d'un MP4 au bout de [chemin] : taille sur quatre octets, nom sur quatre, puis le contenu."""
    trouvees, i = [], 0
    while i + 8 <= len(donnees):
        taille, nom = struct.unpack(">I4s", donnees[i:i + 8])
        if taille < 8:
            break
        if nom.decode("latin1") == chemin[0]:
            dedans = donnees[i + 8:i + taille]
            trouvees += [dedans] if len(chemin) == 1 else boites(dedans, chemin[1:])
        i += taille
    return trouvees


class Fichiers(unittest.TestCase):
    def test_chaque_ecran_anime_a_ses_deux_formats_dans_les_trois_langues(self) -> None:
        self.assertEqual({f.name for f in FILMS},
                         {f"film-{n}-{l}.{e}" for n in NOMS for l in B.LANGUES_APPLICATION for e in ("webm", "mp4")})

    def test_leger_sans_son_et_pret_a_partir(self) -> None:
        for f in FILMS:
            donnees = f.read_bytes()
            self.assertLess(len(donnees), 200_000, f.name)
            if f.suffix == ".mp4":
                self.assertEqual([b[8:12] for b in boites(donnees, ("moov", "trak", "mdia", "hdlr"))], [b"vide"], f"{f.name} : une image, aucun son")
                # Le sommaire avant les images : la lecture part sans attendre la fin du fichier.
                self.assertLess(donnees.index(b"moov"), donnees.index(b"mdat"), f.name)
            else:
                self.assertTrue(donnees.startswith(b"\x1a\x45\xdf\xa3"), f.name)
                self.assertNotIn(b"A_OPUS", donnees)
                self.assertNotIn(b"A_VORBIS", donnees)

    def test_trois_a_cinq_secondes_a_la_taille_de_l_image(self) -> None:
        for f in (x for x in FILMS if x.suffix == ".mp4"):
            nom, langue = re.fullmatch(r"film-(.+)-(\w\w)", f.stem).groups()
            donnees = f.read_bytes()
            echelle, duree = struct.unpack(">II", boites(donnees, ("moov", "mvhd"))[0][12:20])
            self.assertGreaterEqual(duree / echelle, 3, f.name)
            self.assertLessEqual(duree / echelle, 5.3, f.name)
            piste = boites(donnees, ("moov", "trak", "tkhd"))[0]
            self.assertEqual([x >> 16 for x in struct.unpack(">II", piste[-8:])], IMAGES[nom]["tailles"][langue], f"{f.name} : rien ne saute")


class Pages(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.dossier = tempfile.TemporaryDirectory()
        cls.sortie = Path(cls.dossier.name)
        tarifs, _ = B.tarifs_mod.charger_tarifs(env={})
        avis, _ = B.avis_mod.charger_avis(env={})
        with unittest.mock.patch.dict(os.environ, {"RA_LANGUES": ""}):   # d'autres tests restreignent la construction au francais
            B.build(cls.sortie, "https://rewayahacademy.com", True, tarifs=tarifs, avis=avis, env={})

    @classmethod
    def tearDownClass(cls) -> None:
        cls.dossier.cleanup()

    def test_l_accueil_montre_ses_films_dans_sa_langue(self) -> None:
        for langue, application, arreter in (("fr", "fr", "Arrêter l’animation"), ("ar", "ar", "إيقاف الحركة"), ("en", "en", "Stop the animation"),
                                             ("es", "en", "Detener la animación"), ("pt", "en", "Parar a animação")):
            page = (self.sortie / langue / "index.html").read_text(encoding="utf-8")
            films = re.findall(r'<span class="ecran__capture[^>]* data-film="/fr/assets/film-([\w-]+)" data-arreter="([^"]+)" data-relancer="([^"]+)"><img ', page)
            self.assertEqual({f for f, _, _ in films}, {f"{n}-{application}" for n in NOMS}, langue)
            self.assertEqual({a for _, a, _ in films}, {arreter}, langue)
            # La page ne demande rien d'elle-meme : ni balise video, ni annonce.
            self.assertNotIn("<video", page)
            self.assertNotRegex(page, r"<link[^>]*film-")

    def test_un_film_se_garde_comme_une_image(self) -> None:
        regles = json.loads((self.sortie / "vercel.json").read_text(encoding="utf-8"))["headers"]
        garde = [r for r in regles if any(h["key"] == "Cache-Control" for h in r["headers"])]
        for f in FILMS:
            self.assertTrue((self.sortie / "fr" / "assets" / f.name).is_file(), f.name)
            self.assertTrue(any(re.fullmatch(r["source"], f"/fr/assets/{f.name}") for r in garde), f.name)


class Lecture(unittest.TestCase):
    corps = JS.split("  function preparerFilms() {", 1)[1].split("\n  var quitterFilms", 1)[0]

    def test_rien_ne_se_demande_avant_qu_on_le_regarde(self) -> None:
        self.assertIn("if (document.readyState === 'complete') preparerFilms(); else window.addEventListener('load', preparerFilms);", JS)
        self.assertEqual(JS.count("createElement('video')"), 1)
        self.assertIn("if (!f.video) { creer(f); deciderFilms(); return; }", self.corps)
        self.assertIn("if (e.intersectionRatio >= 0.6) f.attente = setTimeout(", self.corps)

    def test_les_donnees_et_le_repos_passent_avant(self) -> None:
        self.assertIn("reduit.matches || reseau.saveData || /2g/.test(reseau.effectiveType || '')", self.corps)
        self.assertIn("if (reduit.matches) { quitterGestes(); quitterFilms(); }", JS)
        self.assertIn("!document.hidden", self.corps)
        self.assertIn("else if (e.intersectionRatio < 0.3) { f.vu = false; deciderFilms(); }", self.corps)

    def test_muet_dans_la_page_et_l_image_garde_sa_description(self) -> None:
        for mot in ("v.muted = true;", "v.setAttribute('muted', '');", "v.setAttribute('playsinline', '');", "v.setAttribute('aria-hidden', 'true');"):
            self.assertIn(mot, self.corps)

    def test_un_bouton_arrete_tout(self) -> None:
        # Un mouvement qui dure plus de cinq secondes doit pouvoir s'arreter (WCAG 2.2.2). Dans l'arche epinglee, il joue une fois.
        self.assertIn("v.loop = !f.chapitre;", self.corps)
        self.assertIn("sessionStorage.setItem('films', arretes ? 'non' : 'oui')", self.corps)
        # Arrete sur une page, il l'est sur la suivante, et le bouton y est pour le relancer.
        self.assertIn("b.hidden = !arretes;", self.corps)
        cote = int(re.search(r"\.ecran__pause \{[^}]*width: (\d+)px", CSS).group(1))
        marge = int(re.search(r"\.ecran__pause::before \{[^}]*inset: -(\d+)px", CSS).group(1))
        self.assertGreaterEqual(cote + 2 * marge, 44)

    def test_il_ne_se_montre_qu_une_fois_peint(self) -> None:
        self.assertRegex(CSS, r"\.ecran \.ecran__film \{[^}]*opacity: 0; \}")
        self.assertIn(".ecran .ecran__film[data-peint] { opacity: 1; }", CSS)
        self.assertIn("v.requestVideoFrameCallback(peint)", self.corps)


if __name__ == "__main__":
    unittest.main()
