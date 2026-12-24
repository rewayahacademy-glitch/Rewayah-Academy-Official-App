"""EN-CLASSE : près de chaque prix et de chaque bouton d'inscription, le site dit que l'élève entre dans une classe ; le cours
individuel vient après, sur demande, avec son prix et sa durée.

Directeur, 23/12/2026 : « sur le site public, tu dois aussi ajouter le cours individuel. Mais par défaut […] c'est les cours
en groupe ». Une mère inscrite croyait avoir demandé des cours pour son enfant seul. Tout se lit dans les réglages de la
direction : la construction de ce fichier en prend d'autres (7 et 9 élèves ; 81 $, 87 $, 4 séances, 40 minutes), pour prouver
que chaque phrase les suit dans les cinq langues. Sans l'offre individuelle de la base, le site n'en dit pas un mot."""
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

import balises

SITE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SITE))
SPEC = importlib.util.spec_from_file_location("build_site_en_classe", SITE / "build_site.py")
B = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(B)

LANGUES = ("fr", "ar", "en", "es", "pt")
ENFANTS, ADULTES = 7, 9
OFFRE = {"prixEnfantMineur": 8100, "prixAdulteMineur": 8700, "dureeMinutes": 40, "seancesParSemaine": 4}
# Comment une famille demande un cours individuel (direction.json) : ces essais suivent l'état choisi, et vérifient les deux.
ETAT = json.loads((SITE / "content" / "direction.json").read_text(encoding="utf-8"))["demande_individuel"]
PLACE = {"contact": B.PHRASE_PLACE, "inscription": B.PHRASE_PLACE_CHOIX}
# Les pages qui portent un bouton d'inscription, et combien d'endroits le portent.
PAGES = {"index": 3, "tarifs": 3, "cours": 2, "familles": 2, "comment-ca-marche": 2}
_SORTIE: dict = {}
INDIVIDUEL = r"(?i)cours (?:individuel|particulier)|one[- ](?:to|on)[- ]one|private (?:class|lesson)|(?:clase|curso)s? (?:individual|particular)|aulas? (?:individua|particular)|(?:ال)?(?:درس|دروس) (?:ال)?(?:فردي|خصوصي)"


def _simple(texte: str) -> str:
    """Le texte tel qu'on le lit : sans balises, sans espaces spéciales."""
    texte = html_mod.unescape(re.sub(r"<[^>]+>", "", texte))
    return re.sub(r"\s+", " ", texte.replace("\u2060", "").replace("\u202f", " ").replace("\u00a0", " ")).strip()


def sortie(offre: bool = True) -> Path:
    """Le site construit avec d'autres tailles : avec l'offre individuelle (cinq langues), ou sans (français et arabe)."""
    if offre not in _SORTIE:
        tarifs = copy.deepcopy(B.tarifs_mod.tarifs_depuis_fichier())
        for politique in (tarifs["courante"], tarifs.get("suivante")):
            if politique:
                politique["classes"].update(tailleEnfant=ENFANTS, tailleAdulte=ADULTES)
        tarifs["individuel"] = dict(OFFRE) if offre else None
        dossier = Path(tempfile.mkdtemp(prefix="site-en-classe-"))
        try:
            with unittest.mock.patch.dict(os.environ, {"RA_LANGUES": "" if offre else "fr,ar"}):
                B.build(dossier, "https://rewayahacademy.com", True, tarifs=tarifs)
            if offre:
                _SORTIE["textes"] = {l: B.langues_mod.textes_code(l) for l in LANGUES}
        finally:
            B.poser_valeurs(B.tarifs_mod.tarifs_depuis_fichier())   # les autres fichiers de tests lisent le même module
        _SORTIE[offre] = dossier
    return _SORTIE[offre]


def lire(langue: str, page: str, offre: bool = True) -> str:
    return (sortie(offre) / langue / f"{page}.html").read_text(encoding="utf-8")


def sans_script(page: str) -> str:
    return balises.sans(page, "script", "style")


def dite(langue: str, phrase: str) -> str:
    """La phrase française du code, telle que cette langue l'écrit."""
    sortie()
    for jeton, valeur in (("enfants", ENFANTS), ("adultes", ADULTES), ("seances_ind", OFFRE["seancesParSemaine"]), ("minutes_ind", OFFRE["dureeMinutes"])):
        phrase = phrase.replace("{" + jeton + "}", str(valeur))
    return _simple(phrase if langue == "fr" else _SORTIE["textes"][langue][phrase])


def carte(langue: str, page: str) -> str:
    cartes = re.findall(r'<article class="individuel".*?</article>', lire(langue, page), re.S)
    assert len(cartes) == 1, f"{langue}/{page} : {len(cartes)} carte(s)"
    return cartes[0]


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
        """Avec le choix à l'inscription, la phrase dit la règle et son exception ; sans l'offre, elle ne parle que de la classe."""
        for langue, offre, phrase in (*((l, True, PLACE[ETAT]) for l in LANGUES), ("fr", False, B.PHRASE_PLACE), ("ar", False, B.PHRASE_PLACE)):
            phrase = dite(langue, phrase)
            for page, nombre in PAGES.items():
                blocs = _Blocs()
                blocs.feed(lire(langue, page, offre))
                self.assertEqual(len(blocs.trouves), nombre, f"{langue}/{page} : boutons d'inscription")
                for texte in blocs.trouves:
                    self.assertEqual(texte.count(phrase), 1, f"{langue}/{page} : {texte[:90]}")

    def test_le_site_ne_dit_jamais_les_deux_manieres_de_demander(self) -> None:
        """« Vous demandez une place dans une petite classe », sous un bouton où le cours individuel se demande aussi, serait faux ;
        « écrivez-nous » enverrait ailleurs que là où la demande se fait."""
        autre = {"contact": "inscription", "inscription": "contact"}[ETAT]
        for langue in LANGUES:
            for fichier in sorted((sortie() / langue).glob("*.html")):
                texte = _simple(sans_script(fichier.read_text(encoding="utf-8")))
                for phrase in (PLACE[autre], B.DEMANDES_INDIVIDUEL[autre], B.PAYER_INDIVIDUEL[autre]):
                    self.assertNotIn(dite(langue, phrase), texte, f"{langue}/{fichier.name}")

    def test_un_bouton_qui_mene_ailleurs_ne_la_dit_pas(self) -> None:
        for langue in LANGUES:
            for page in ("aide", "contact", "avis", "recrutement"):
                for phrase in PLACE.values():
                    self.assertNotIn(dite(langue, phrase), _simple(lire(langue, page)), f"{langue}/{page}")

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

    def test_sans_l_offre_de_la_base_le_site_n_en_dit_pas_un_mot(self) -> None:
        for langue in ("fr", "ar"):
            for page in (*PAGES, "aide"):
                texte = _simple(sans_script(lire(langue, page, offre=False)))
                self.assertIsNone(re.search(INDIVIDUEL, texte), f"{langue}/{page}")
                self.assertNotRegex(texte, r"\{\w+\}", f"{langue}/{page} : jeton oublié")
            self.assertIn("7", _simple(re.search(r'class="entete-prix__classe">(.*?)<', lire(langue, "tarifs", offre=False)).group(1)))

    def test_le_cours_individuel_vient_apres_la_classe_avec_son_prix_et_sa_duree(self) -> None:
        for langue in LANGUES:
            for page, prix_de_classe in (("index", 'class="champ__montant"'), ("tarifs", 'class="entete-prix__montant"'), ("cours", 'class="fiche__montant"'), ("familles", 'class="fiche__montant"')):
                html, bloc = lire(langue, page), carte(langue, page)
                self.assertGreater(html.index('class="individuel"'), html.rindex(prix_de_classe), f"{langue}/{page} : la classe d'abord")
                montants = [_simple(m) for m in re.findall(r'class="individuel__montant">(.*?)<', bloc)]
                self.assertEqual(montants, ["$81", "$87"] if langue == "en" else ["81 $", "87 $"], f"{langue}/{page}")
                self.assertIn(dite(langue, B._SEANCES_INDIVIDUEL_N), _simple(bloc), f"{langue}/{page}")
                self.assertNotRegex(_simple(bloc), r"79|85|45", f"{langue}/{page} : une valeur écrite à la main")
                self.assertNotRegex(_simple(sans_script(html)), r"\{\w+\}", f"{langue}/{page} : jeton oublié")

    def test_le_titre_de_la_carte_reste_plein(self) -> None:
        """Les titres loin de la ligne lue s'éclaircissent, sauf dans les cartes : celui-ci pâlissait à côté de son propre texte."""
        script = (SITE / "styles" / "motion.js").read_text(encoding="utf-8")
        self.assertRegex(script, r"el\.closest\('a, [^']*\.individuel[^']*'\)\) return;")

    def test_une_et_deux_seances_s_ecrivent_en_toutes_lettres(self) -> None:
        for langue in LANGUES[1:]:
            for phrase in B._SEANCES_INDIVIDUEL.values():
                self.assertIn(str(OFFRE["dureeMinutes"]), dite(langue, phrase))

    def test_la_demande_a_deux_etats_et_ne_promet_rien(self) -> None:
        """« contact » tant que l'application ne permet pas de choisir un cours individuel ; « inscription » ensuite. Changer
        ce mot dans direction.json suffit : ce test suit l'état choisi, et vérifie toujours les deux."""
        for langue in LANGUES:
            bloc = carte(langue, "tarifs")
            self.assertIn(dite(langue, B.DEMANDES_INDIVIDUEL[ETAT]), _simple(bloc))
            self.assertEqual(f'href="/{langue}/contact"' in bloc, ETAT == "contact", langue)
            self.assertEqual("/connexion" in bloc, ETAT == "inscription", langue)
            for phrase in (*B.DEMANDES_INDIVIDUEL.values(), *B.PAYER_INDIVIDUEL.values(), B.DELAI_INDIVIDUEL, B.HORAIRE_INDIVIDUEL):
                self.assertNotRegex(dite(langue, phrase), r"(?i)garanti|guarant|garant|مضمون|\d")
        tarifs = dict(B.tarifs_mod.tarifs_depuis_fichier(), individuel=dict(OFFRE))
        for etat, debut, liens in (("contact", "Pour le demander, écrivez-nous.", ["/fr/tarifs#cours-individuel", "/fr/contact"]),
                                   ("inscription", "Il se demande à l’inscription.", ["/fr/tarifs#cours-individuel", "/connexion"])):
            with unittest.mock.patch.dict(B._DEMANDE_INDIVIDUEL, {"v": etat}):
                bloc = B.carte_individuel(tarifs)
                self.assertIn(debut, _simple(bloc))
                self.assertEqual("/contact" in bloc, etat == "contact")
                self.assertEqual("/connexion" in bloc, etat == "inscription")
                self.assertEqual([l["href"] for l in B.question_individuel()["links"]], liens)
                # Le délai qu'on ne promet pas se dit là où la famille demande elle-même.
                self.assertEqual(B.DELAI_INDIVIDUEL in B.question_individuel()["paragraphs"], etat == "inscription")

    def test_la_carte_et_l_aide_disent_quand_on_paie_un_cours_individuel(self) -> None:
        """En classe, le premier mois se paie avec la demande ; en cours individuel, seulement quand un enseignant est trouvé
        (contrat des familles ; pilote, 24/12/2026). La phrase de la classe n'entre jamais dans la carte individuelle."""
        for langue in LANGUES:
            for page in ("index", "tarifs", "cours", "familles"):
                bloc = _simple(carte(langue, page))
                self.assertIn(dite(langue, B.PAYER_INDIVIDUEL[ETAT]), bloc, f"{langue}/{page}")
                self.assertNotIn(dite(langue, B.phrase_premier_mois()), bloc, f"{langue}/{page}")
            aide = lire(langue, "aide")
            for phrase, question in ((B.PAYER_INDIVIDUEL[ETAT], "cours-individuel"), (B.PAYER_INDIVIDUEL_COURT, "premier-mois")):
                self.assertEqual(_simple(aide).count(dite(langue, phrase)), 1, f"{langue} : {question}")
                self.assertGreater(aide.index(f'id="{question}"'), 0, langue)

    def test_chaque_langue_n_a_qu_un_mot_pour_le_cours_individuel(self) -> None:
        """« Private lessons » en anglais, comme le contrat (pilote, 24/12/2026) ; un seul nom aussi dans les quatre autres langues.
        Les articles du directeur ne sont pas relus ici, ni « Autres chemins » en anglais : « one-to-one » y parle d'autres écoles."""
        autres = {"fr": r"cours particulier|leçons? particulière", "en": r"one[- ](?:to|on)[- ]one|private class|individual (?:lesson|class)",
                  "ar": r"(?:درس|دروس|حصة|حصص) (?:ال)?خصوصي|(?:حصة|حصص) (?:ال)?فردية", "es": r"(?:clase|curso)s? particular|curso individual",
                  "pt": r"aulas? particular|(?:curso|sessão) individual"}
        for langue, motif in autres.items():
            for fichier in sorted((sortie() / langue).rglob("*.html")):
                if "articles" not in fichier.parts and (langue, fichier.stem) != ("en", "autres-chemins"):
                    trouve = re.search("(?i)" + motif, _simple(sans_script(fichier.read_text(encoding="utf-8"))))
                    self.assertIsNone(trouve, f"{langue}/{fichier.name} : {trouve and trouve[0]}")
        self.assertIn("Private lessons", _simple(carte("en", "tarifs")))
        self.assertIn("Rewayah also offers private lessons, on request.", _simple(lire("en", "autres-chemins")))

    def test_l_aide_explique_le_cours_individuel_et_renvoie_a_son_prix(self) -> None:
        for langue in LANGUES:
            aide = lire(langue, "aide")
            self.assertEqual(_simple(aide).count(dite(langue, "Peut-on demander un cours individuel ?")), 1, langue)
            self.assertIn(f'href="/{langue}/tarifs#cours-individuel"', aide)
            self.assertIn('id="cours-individuel"', lire(langue, "tarifs"))
            for page in ("index", "aide"):
                self.assertEqual(_simple(lire(langue, page)).count(dite(langue, B.PHRASE_SAUF_INDIVIDUEL)), 1, f"{langue}/{page}")

    def test_contact_nomme_la_demande_quand_elle_se_fait_par_ecrit(self) -> None:
        """Tant que la carte envoie la famille sur Contact, elle doit y trouver sa demande, et l'adresse à qui l'écrire. Quand la
        demande se fait à l'inscription, Contact reste ce qu'il est sans elle."""
        for langue in LANGUES:
            contact = _simple(re.search(r'id="general".*?</section>', lire(langue, "contact"), re.S).group(0))
            avant_l_adresse = dite(langue, B.CONTACT_INDIVIDUEL["paragraphs"][0]).split("contact@")[0].strip()
            for phrase in (dite(langue, B.CONTACT_INDIVIDUEL["title"]), avant_l_adresse):
                (self.assertIn if ETAT == "contact" else self.assertNotIn)(phrase, contact, langue)
        sections = [{"id": "general", "title": "T", "paragraphs": ["P"]}]
        with unittest.mock.patch.dict(B._DEMANDE_INDIVIDUEL, {"v": "inscription"}):
            self.assertEqual(B.avec_individuel("/fr/contact", sections), sections)
        with unittest.mock.patch.dict(B._DEMANDE_INDIVIDUEL, {"v": "contact"}):
            self.assertEqual(B.avec_individuel("/fr/contact", sections), [{"id": "general", **B.CONTACT_INDIVIDUEL}])

    def test_comment_ca_marche_dit_que_l_individuel_se_paie_plus_tard(self) -> None:
        """À l'étape de l'horaire, la classe se paie avec la demande : sans cette phrase, une famille le croirait aussi du cours
        individuel. Elle suit la phrase sur le paiement, dans la même étape."""
        for langue in LANGUES:
            etape = _simple(re.search(r'id="horaire".*?</section>', lire(langue, "comment-ca-marche"), re.S).group(0))
            self.assertEqual(etape.count(dite(langue, B.HORAIRE_INDIVIDUEL)), int(ETAT == "inscription"), langue)
        self.assertNotRegex(_simple(sans_script(lire("fr", "comment-ca-marche", offre=False))), INDIVIDUEL)
        with unittest.mock.patch.dict(B._DEMANDE_INDIVIDUEL, {"v": "contact"}):
            sections = [{"id": "horaire", "paragraphs": ["P"]}]
            self.assertEqual(B.avec_individuel("/fr/comment-ca-marche", sections), sections)

    def test_autres_chemins_dit_que_rewayah_en_propose_un_sans_prix(self) -> None:
        for langue in LANGUES:
            page = lire(langue, "autres-chemins")
            texte = _simple(sans_script(page))
            for phrase in (B.CHEMINS_INDIVIDUEL, B.CHEMINS_MANIERE, B.CHEMINS_LIEN["label"]):
                self.assertEqual(texte.count(dite(langue, phrase)), 1, f"{langue} : {phrase[:40]}")
            self.assertIn(f'href="/{langue}/tarifs#cours-individuel"', page)
            self.assertNotRegex(texte, r"\$|\b(?:81|87)\b", f"{langue} : aucun prix sur cette page")
            for site in ("noorelbayanacademy.com", "quranweblearning.com"):
                self.assertIn(f"https://{site}", page, langue)

    def test_les_conditions_et_leur_resume_nomment_le_cours_individuel(self) -> None:
        """« À savoir avant de commander » (Tarifs) renvoie à la carte de la même page, si la base donne l'offre. Les Conditions
        portent la phrase du contrat, sans aucun chiffre : un texte juridique ne change pas quand un réglage change."""
        for langue in LANGUES:
            savoir = _simple(re.search(r'id="conditions".*?</section>', lire(langue, "tarifs"), re.S).group(0))
            self.assertEqual(savoir.count(dite(langue, B.SAVOIR_INDIVIDUEL)), 1, langue)
            service = _simple(re.search(r'id="s1".*?</section>', lire(langue, "legal/conditions"), re.S).group(0))
            self.assertRegex(service, INDIVIDUEL, langue)
            self.assertNotRegex(service, r"\$|\b(?:79|85|81|87|45|40)\b", langue)
        for langue in ("fr", "ar"):
            savoir = _simple(re.search(r'id="conditions".*?</section>', lire(langue, "tarifs", offre=False), re.S).group(0))
            self.assertNotRegex(savoir, INDIVIDUEL, langue)

    def test_sans_l_offre_contact_et_autres_chemins_restent_comme_avant(self) -> None:
        for langue in ("fr", "ar"):
            self.assertIsNone(re.search(INDIVIDUEL, _simple(sans_script(lire(langue, "contact", offre=False)))), langue)
            chemins = _simple(sans_script(lire(langue, "autres-chemins", offre=False)))
            for phrase in (B.CHEMINS_INDIVIDUEL, B.CHEMINS_MANIERE, B.CHEMINS_LIEN["label"]):
                self.assertNotIn(dite(langue, phrase), chemins, langue)

    def test_le_titre_de_l_accueil_dit_classe_jamais_groupe(self) -> None:
        """Le titre que Google et les messageries affichent."""
        for langue in LANGUES:
            page = lire(langue, "index")
            for titre in (re.search(r"<title>(.*?)</title>", page, re.S), re.search(r'property="og:title" content="([^"]*)"', page)):
                texte = html_mod.unescape(titre.group(1))
                self.assertNotRegex(texte, r"(?i)\bgroup|\bgrup|مجموع", langue)
                self.assertLessEqual(len(texte), 60, langue)

    def test_les_encarts_disent_classe_jamais_groupe(self) -> None:
        """La décision des tarifs écrit « dans un groupe de 4 à 5 élèves » ; le site dit « classe » (mots-rewayah). Seuls les
        encarts sont lus ici : une famille reste libre d'écrire « groupe » dans son avis."""
        for langue, mot in (("fr", "dans une classe de"), ("en", "in a class of"), ("ar", "ضمن فصل من"), ("es", "en una clase de"), ("pt", "numa turma de")):
            for page in ("cours", "familles"):
                fiches = _simple(" ".join(re.findall(r'<article class="fiche">.*?</article>', lire(langue, page), re.S)))
                self.assertEqual(fiches.count(mot), 2, f"{langue}/{page}")
                self.assertNotRegex(fiches, r"(?i)\bgroup|\bgrup|مجموعة", f"{langue}/{page}")

    def test_aucune_taille_de_classe_n_est_ecrite_a_la_main(self) -> None:
        a_la_main = r"\d+ élèves au plus|\d+ students at most|\d+ at most for|classes (?:have )?up to \d+|\d+ alumnos como máximo|\d+ alunos, no máximo|لا يزيد على \d+ طلاب|\d+ طلاب على الأكثر"
        contenu = SITE / "content"
        for fichier in (contenu / "direction.json", *contenu.glob("pages*.json"), *contenu.glob("ui.*.json"), SITE / "build_site.py"):
            texte = fichier.read_text(encoding="utf-8")
            if fichier.suffix == ".json":
                json.loads(texte)
            self.assertIsNone(re.search(a_la_main, texte), fichier.name)


if __name__ == "__main__":
    unittest.main()
