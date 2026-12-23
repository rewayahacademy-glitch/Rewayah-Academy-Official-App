"""EN-CLASSE : près de chaque prix et de chaque bouton d'inscription, le site dit que l'élève entre dans une classe.

Directeur, 23/12/2026 : « pour le site, ça doit rester le groupe ». Une mère inscrite croyait avoir demandé des cours pour
son enfant seul. Les tailles se lisent dans le réglage de la direction : la construction de ce fichier en prend d'autres
(7 et 9), pour prouver que chaque phrase les suit dans les cinq langues."""
import copy
import html as html_mod
import importlib.util
import json
import os
import re
import sys
import tempfile
import unittest
import unittest.mock
from html.parser import HTMLParser
from pathlib import Path

SITE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SITE))
SPEC = importlib.util.spec_from_file_location("build_site_en_classe", SITE / "build_site.py")
B = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(B)

LANGUES = ("fr", "ar", "en", "es", "pt")
ENFANTS, ADULTES = 7, 9
# Les pages qui portent un bouton d'inscription, et combien d'endroits le portent.
PAGES = {"index": 3, "tarifs": 3, "cours": 2, "familles": 2, "comment-ca-marche": 2}
_SORTIE: dict[str, Path] = {}


def _simple(texte: str) -> str:
    """Le texte tel qu'on le lit : sans balises, sans espaces spéciales."""
    texte = html_mod.unescape(re.sub(r"<[^>]+>", "", texte))
    return re.sub(r"\s+", " ", texte.replace("\u2060", "").replace("\u202f", " ").replace("\u00a0", " ")).strip()


def sortie() -> Path:
    if "dossier" not in _SORTIE:
        tarifs = copy.deepcopy(B.tarifs_mod.tarifs_depuis_fichier())
        for politique in (tarifs["courante"], tarifs.get("suivante")):
            if politique:
                politique["classes"].update(tailleEnfant=ENFANTS, tailleAdulte=ADULTES)
        dossier = Path(tempfile.mkdtemp(prefix="site-en-classe-"))
        try:
            with unittest.mock.patch.dict(os.environ, {"RA_LANGUES": ""}):
                B.build(dossier, "https://rewayahacademy.com", True, tarifs=tarifs)
            _SORTIE["textes"] = {l: B.langues_mod.textes_code(l) for l in LANGUES}
        finally:
            B.poser_valeurs(B.tarifs_mod.tarifs_depuis_fichier())   # les autres fichiers de tests lisent le même module
        _SORTIE["dossier"] = dossier
    return _SORTIE["dossier"]


def lire(langue: str, page: str) -> str:
    return (sortie() / langue / f"{page}.html").read_text(encoding="utf-8")


def dite(langue: str, phrase: str) -> str:
    """La phrase française du code, telle que cette langue l'écrit."""
    sortie()
    phrase = phrase.replace("{enfants}", str(ENFANTS)).replace("{adultes}", str(ADULTES))
    return _simple(phrase if langue == "fr" else _SORTIE["textes"][langue][phrase])


class _Blocs(HTMLParser):
    """Chaque section (ou feuille) qui porte un bouton d'inscription, avec tout son texte."""

    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.pile: list[dict] = []
        self.trouves: list[str] = []

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag in ("section", "dialog"):
            self.pile.append({"texte": [], "bouton": False})
        classes = (a.get("class") or "").split()
        if tag == "a" and (a.get("href") or "").split("?")[0].endswith("/connexion") and self.pile and {"cta", "appel__titre-lien"} & set(classes):
            self.pile[-1]["bouton"] = True

    def handle_endtag(self, tag):
        if tag in ("section", "dialog") and self.pile:
            bloc = self.pile.pop()
            if bloc["bouton"]:
                self.trouves.append(_simple("".join(bloc["texte"])))

    def handle_data(self, data):
        for bloc in self.pile:
            bloc["texte"].append(data)


class EnClasse(unittest.TestCase):
    def test_chaque_bouton_d_inscription_dit_qu_on_demande_une_place_en_classe(self) -> None:
        for langue in LANGUES:
            phrase = dite(langue, B.PHRASE_PLACE)
            for page, nombre in PAGES.items():
                blocs = _Blocs()
                blocs.feed(lire(langue, page))
                self.assertEqual(len(blocs.trouves), nombre, f"{langue}/{page} : boutons d'inscription")
                for texte in blocs.trouves:
                    self.assertEqual(texte.count(phrase), 1, f"{langue}/{page} : {texte[:90]}")

    def test_un_bouton_qui_mene_ailleurs_ne_la_dit_pas(self) -> None:
        for langue in LANGUES:
            for page in ("aide", "contact", "avis", "recrutement"):
                self.assertNotIn(dite(langue, B.PHRASE_PLACE), _simple(lire(langue, page)), f"{langue}/{page}")

    def test_sous_chaque_prix_de_tarifs_la_taille_de_la_classe_suit_le_reglage(self) -> None:
        for langue in LANGUES:
            lignes = [_simple(l) for l in re.findall(r'<span class="entete-prix__classe">(.*?)</span>', lire(langue, "tarifs"))]
            self.assertEqual(lignes, [dite(langue, "En classe, {enfants} élèves au plus"), dite(langue, "En classe, {adultes} élèves au plus")], langue)
            self.assertEqual([re.findall(r"\d+", l) for l in lignes], [[str(ENFANTS)], [str(ADULTES)]], langue)

    def test_l_aide_et_l_accueil_repondent_a_la_question_des_familles(self) -> None:
        question = next(q for q, r in B.QUESTIONS_ACCUEIL if "{enfants}" in r)
        reponse = dict(B.QUESTIONS_ACCUEIL)[question]
        for langue in LANGUES:
            for page in ("index", "aide"):
                texte = _simple(lire(langue, page))
                self.assertEqual(texte.count(dite(langue, question)), 1, f"{langue}/{page}")
                self.assertEqual(texte.count(dite(langue, reponse)), 1, f"{langue}/{page}")
            self.assertEqual(re.findall(r"\d+", dite(langue, reponse)), [str(ENFANTS), str(ADULTES)], langue)

    def test_le_simulateur_compte_les_personnes_du_foyer(self) -> None:
        for langue in LANGUES:
            for page in ("index", "tarifs"):
                libelle = re.search(r'<label for="sim-total">(.*?)</label>', lire(langue, page))
                self.assertIsNotNone(libelle, f"{langue}/{page}")
                self.assertEqual(_simple(libelle.group(1)), dite(langue, "Combien de personnes de votre foyer inscrivez-vous ?"), f"{langue}/{page}")

    def test_aucune_page_d_inscription_ne_nomme_un_cours_individuel(self) -> None:
        interdits = r"(?i)cours (?:individuel|particulier)|one[- ](?:to|on)[- ]one|private (?:class|lesson)|(?:clase|curso)s? (?:individual|particular)|aulas? (?:individua|particular)|(?:درس|دروس) (?:فردي|خصوصي)"
        for langue in LANGUES:
            for page in (*PAGES, "aide"):
                self.assertIsNone(re.search(interdits, _simple(re.sub(r"<(script|style)\b.*?</\1>", " ", lire(langue, page), flags=re.S))), f"{langue}/{page}")

    def test_aucune_taille_de_classe_n_est_ecrite_a_la_main(self) -> None:
        a_la_main = r"\d+ élèves au plus|\d+ students at most|\d+ at most for|\d+ alumnos como máximo|\d+ alunos, no máximo|لا يزيد على \d+ طلاب|\d+ طلاب على الأكثر"
        contenu = SITE / "content"
        for fichier in (contenu / "direction.json", *contenu.glob("pages*.json"), *contenu.glob("ui.*.json"), SITE / "build_site.py"):
            texte = fichier.read_text(encoding="utf-8")
            if fichier.suffix == ".json":
                json.loads(texte)
            self.assertIsNone(re.search(a_la_main, texte), fichier.name)


if __name__ == "__main__":
    unittest.main()
