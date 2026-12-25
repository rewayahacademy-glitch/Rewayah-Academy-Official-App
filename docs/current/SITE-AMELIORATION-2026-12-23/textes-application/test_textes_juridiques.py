"""Le site et l'application disent la meme chose, sous le meme numero et a la meme date.

A ranger dans `site-public/tests/` le jour du geste, avec `textes.py` a cote de `build_site.py` : avant ce jour, il est rouge
(l'application n'a que deux numeros pour six textes).
"""
import re
import sys
import unittest
from pathlib import Path

for dossier in (Path(__file__).resolve().parent, Path(__file__).resolve().parents[1]):
    sys.path.insert(0, str(dossier))
import textes  # noqa: E402

MOIS = {
    "fr": "janvier février mars avril mai juin juillet août septembre octobre novembre décembre",
    "en": "January February March April May June July August September October November December",
    "es": "enero febrero marzo abril mayo junio julio agosto septiembre octubre noviembre diciembre",
    "pt": "janeiro fevereiro março abril maio junho julho agosto setembro outubro novembro dezembro",
    "ar": "يناير فبراير مارس أبريل مايو يونيو يوليو أغسطس سبتمبر أكتوبر نوفمبر ديسمبر",
}
DART = textes.RACINE / "lib/features/juridique/textes_juridiques.dart"
LIGNE = re.compile(r"TexteJuridique\.(\w+)\s*=>\s*\(\s*version:\s*'(\d{4}-\d{2}-v\d+)',\s*"
                   r"date:\s*DateTime\((\d{4}),\s*(\d{1,2}),\s*(\d{1,2})\),?\s*\)")


def versions_application() -> dict[str, tuple[str, int, int, int]]:
    return {t: (v, int(a), int(m), int(j)) for t, v, a, m, j in LIGNE.findall(DART.read_text(encoding="utf-8"))}


class TextesJuridiques(unittest.TestCase):
    maxDiff = None

    def test_un_numero_et_une_date_par_texte(self):
        application = versions_application()
        self.assertEqual(set(application), set(textes.PAGES), "l'application doit donner un numéro et une date à chaque texte")
        for langue, mois in MOIS.items():
            site = textes.lire_site(langue)
            for texte, route in textes.PAGES.items():
                version, annee, m, jour = application[texte]
                debut = re.match(r"[^.]*\d{4}\. ", site[route]["intro"])
                self.assertIsNotNone(debut, f"{langue} {route} : le numéro et la date ouvrent la page")
                with self.subTest(langue=langue, texte=texte):
                    self.assertIn(f" {version}", debut.group())
                    self.assertRegex(debut.group(), rf"\b{jour}(?:er)? (?:de )?{mois.split()[m - 1]}(?: de)? {annee}\. $")

    def test_les_memes_phrases(self):
        for langue in textes.LANGUES:
            application = textes.lire_application(langue)
            for cle, attendu in textes.construire(langue).items():
                with self.subTest(langue=langue, texte=cle):
                    lu = application[cle]
                    self.assertEqual({k: lu[k] for k in attendu} if cle == "valeurs" else lu, attendu)


if __name__ == "__main__":
    unittest.main()
