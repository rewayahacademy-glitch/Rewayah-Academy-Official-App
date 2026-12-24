"""Les cinq livres de classe, nommés une fois, page Cours, là où le site dit comment se passe la classe (pilote, 24/12/2026 :
« les cinq livres de classe nommés là où le site parle des supports, sans promesse de gratuité »).

Les noms français, anglais et arabes sont ceux de l'application (« livresClasse.titres », `assets/i18n/`) ; elle n'a ni
espagnol ni portugais. Ils sont recopiés ici, pas lus là-bas : un nom changé dans l'application ne doit pas arrêter la mise
en ligne. Le jour où l'un change, il se change aussi dans `content/pages*.json` et ici."""
import json
import re
import unittest
from pathlib import Path

CONTENU = Path(__file__).resolve().parents[1] / "content"
LIVRES = {
    "": ("« Juz ’Amma en grands mots »", "« Apprendre à lire »", "« Les ablutions »", "« La prière »", "« Les invocations quotidiennes »"),
    ".en": ("“Juz ’Amma in large print”", "“Learning to read”", "“The ablutions”", "“The prayer”", "“Daily invocations”"),
    ".ar": ("«جزء عمّ بخطّ كبير»", "«تعلّم القراءة»", "«الوضوء»", "«الصلاة»", "«الأذكار اليومية»"),
    ".es": ("«Juz ’Amma en letra grande»", "«Aprender a leer»", "«Las abluciones»", "«La oración»", "«Las invocaciones diarias»"),
    ".pt": ("«Juz ’Amma em letra grande»", "«Aprender a ler»", "«As abluções»", "«A oração»", "«As invocações diárias»"),
}
# Le Juz 'Amma est en arabe ; les explications des quatre autres sont en français, quelle que soit la langue du site : une
# famille le sait avant de s'inscrire. « Le premier » suppose que le Juz 'Amma reste nommé en tête : l'ordre est vérifié.
LANGUE_DES_LIVRES = {
    "": "Le premier est en arabe ; les explications des quatre autres sont en français.",
    ".en": "The first is in Arabic; the explanations in the other four are in French.",
    ".ar": "والأول منها بالعربية، أما الأربعة الأخرى فشروحها بالفرنسية.",
    ".es": "El primero está en árabe; las explicaciones de los otros cuatro están en francés.",
    ".pt": "O primeiro está em árabe; as explicações dos outros quatro estão em francês.",
}
# Un accès payé les ouvre : jamais « gratuit ». L'académie a mis en page le Juz 'Amma, elle ne l'a pas écrit : « préparés ».
JAMAIS = re.compile(r"gratuit|offert|\bfree\b|gratis|grátis|مجّ?ان|écrits? par|written by|escritos? (?:por|pela)|ألّ?ف|كتبتها", re.I)


def _textes(noeud):
    if isinstance(noeud, dict):
        for valeur in noeud.values():
            yield from _textes(valeur)
    elif isinstance(noeud, list):
        for valeur in noeud:
            yield from _textes(valeur)
    elif isinstance(noeud, str):
        yield noeud.replace("\u00a0", " ")


class LivresDeClasse(unittest.TestCase):
    def test_nommes_une_fois_page_cours_dans_chaque_langue(self) -> None:
        for suffixe, livres in LIVRES.items():
            with self.subTest(langue=suffixe or ".fr"):
                pages = json.loads((CONTENU / f"pages{suffixe}.json").read_text(encoding="utf-8"))["pages"]
                self.assertEqual(sum(livres[0] in t for t in _textes(pages)), 1, "les livres se nomment à un seul endroit")
                methode = next(s for s in pages["/fr/cours"]["sections"] if s["id"] == "methode")
                phrase = methode["paragraphs"][1].replace("\u00a0", " ")
                places = [phrase.find(livre) for livre in livres]
                self.assertNotIn(-1, places, f"un livre manque : {phrase}")
                self.assertEqual(places, sorted(places), "l'ordre est celui de l'application")
                self.assertIn(LANGUE_DES_LIVRES[suffixe], phrase)
                self.assertNotRegex(phrase, JAMAIS)


if __name__ == "__main__":
    unittest.main()
