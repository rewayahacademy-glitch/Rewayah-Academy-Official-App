"""L'image en tête des lettres aux organisations (image_lettre.py) : trois langues, aucun personnage, un texte à jour, rien qui parte seul."""
import re
import struct
import sys
import unittest
from pathlib import Path

SITE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SITE))
import cadres  # noqa: E402
import image_lettre as I  # noqa: E402

DEPOT = SITE.parent


def blocs(png: bytes) -> dict[bytes, bytes]:
    """Les blocs d'un fichier PNG, par nom (le premier de chaque nom)."""
    lus: dict[bytes, bytes] = {}
    i = 8
    while i < len(png):
        taille, nom = struct.unpack(">I4s", png[i:i + 8])
        lus.setdefault(nom, png[i + 8:i + 8 + taille])
        i += 12 + taille
    return lus


class ImageDesLettres(unittest.TestCase):
    def test_trois_images_legeres_a_la_bonne_taille_et_au_texte_a_jour(self) -> None:
        self.assertEqual(set(I.TEXTES), {"fr", "en", "ar"})
        for langue in I.TEXTES:
            fichier = SITE / "assets" / I.nom(langue)
            png = fichier.read_bytes()
            self.assertEqual(png[:8], b"\x89PNG\r\n\x1a\n")
            lus = blocs(png)
            self.assertEqual(struct.unpack(">II", lus[b"IHDR"][:8]), (1200, 630))
            self.assertLess(len(png), 60 * 1024)
            # Le texte ecrit dans le fichier est celui du code : s'il change, refaire les images (python3 site-public/image_lettre.py).
            self.assertEqual(lus[b"iTXt"].split(b"\0", 5)[-1].decode("utf-8"), I.ALT[langue])

    def test_un_vrai_ecran_de_l_application_et_aucun_personnage(self) -> None:
        for langue in I.TEXTES:
            cadre = I.cadre(langue)
            self.assertEqual(cadres.relire(cadre), [])
            self.assertEqual([c["nom"] for c in cadre.captures], ["salle"])
            self.assertTrue((SITE / "assets" / f"app-salle-{langue}-1440.webp").is_file())

    def test_le_texte_de_remplacement_dit_l_image_en_moins_de_200_caracteres(self) -> None:
        for langue, alt in I.ALT.items():
            self.assertLessEqual(len(alt), 200)   # le courriel coupe au-dela (supabase/functions/_shared/courriel/outils.ts)
            self.assertTrue(alt.startswith(I.TEXTES[langue]["titre"]))
            self.assertIn(I.TEXTES[langue]["sens"] or re.sub("[\u064b-\u0652]", "", I.HADITH), alt)
            self.assertIn("2670", alt)
            self.assertIn("2670", I.TEXTES[langue]["source"])

    def test_aucune_page_ni_aucun_envoi_ne_la_montre_seule(self) -> None:
        # Elle attend l'accord du directeur (pilote, 24/12/2026) : rien, dans le depot, ne la met dans une lettre.
        for dossier, motif in (("site-public/content", "*.json"), ("docs/prospection", "*.py"), ("supabase/migrations", "*prospection*.sql")):
            for fichier in (DEPOT / dossier).rglob(motif):
                self.assertNotIn("courriel-organisations", fichier.read_text(encoding="utf-8"), str(fichier))


if __name__ == "__main__":
    unittest.main()
