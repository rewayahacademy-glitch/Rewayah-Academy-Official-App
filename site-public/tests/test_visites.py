"""Les visites d'un parent pendant une séance : le site dit la règle réglée par la direction, jamais un nombre écrit à la main.

Les nombres viennent de `tarifs_publics()`, clé « observation » (bloc_tarifs) ; la phrase s'écrit dans chaque langue
(bloc_visites). Fiche : docs/current/SITE-AMELIORATION-2026-12-23/13-VISITES-ET-LETTRES.md."""
import contextlib
import copy
import importlib.util
import io
import re
import sys
import tempfile
import unittest
import unittest.mock
from pathlib import Path

import balises

SITE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SITE))
SPEC = importlib.util.spec_from_file_location("build_site_visites", SITE / "build_site.py")
B = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(B)
T, V = B.tarifs_mod, B.visites_mod

LANGUES = ("fr", "ar", "en", "es", "pt")
DECISION = {"visitesParSeance": 2, "secondesParVisite": 120, "secondesParSeance": 240}
# Ce que les familles lisent depuis le 24/12/2026, mot pour mot.
AUJOURDHUI = {
    "fr": "deux visites de deux minutes au plus par séance, soit quatre minutes au plus",
    "ar": "زيارتان في الحصة الواحدة، لا تزيد كلٌّ منهما على دقيقتين، أي أربع دقائق على الأكثر",
    "en": "no more than two visits per session, of no more than two minutes each, so four minutes at most",
    "es": "dos visitas por sesión como máximo, de hasta dos minutos cada una, es decir, cuatro minutos en total como máximo",
    "pt": "até duas visitas por sessão, de dois minutos no máximo cada uma, ou seja, nunca mais de quatro minutos",
}
ARTICLE = {
    "fr": AUJOURDHUI["fr"],
    "ar": "زيارتان في الحصة، لا تتجاوز كلٌّ منهما دقيقتين، أي أربع دقائق على الأكثر",
    "en": "two visits of at most two minutes per session, so four minutes at most",
    "es": "dos visitas de dos minutos como máximo por sesión, es decir, cuatro minutos como máximo",
    "pt": "duas visitas de dois minutos, no máximo, por sessão, ou seja, quatro minutos no máximo",
}
PAGES = ("index", "familles", "cours", "legal/conditions", "articles/apprendre-le-coran-en-groupe")


def regle(visites: int, par_visite: int | None, en_tout: int) -> dict:
    return {"visitesParSeance": visites, "secondesParVisite": par_visite, "secondesParSeance": en_tout}


def reponse(**cles) -> dict:
    """Une réponse de la base, avec ou sans la clé « observation »."""
    tarifs = T.tarifs_depuis_fichier()
    return {"courante": tarifs["courante"], "suivante": tarifs["suivante"], **cles}


def pages_lues(tarifs: dict) -> dict[tuple[str, str], str]:
    """Le texte des cinq pages qui disent la règle, dans les cinq langues."""
    with tempfile.TemporaryDirectory(prefix="site-visites-") as dossier:
        try:
            with unittest.mock.patch.dict(B.os.environ, {"RA_LANGUES": ""}), contextlib.redirect_stdout(io.StringIO()):
                B.build(Path(dossier), "https://rewayahacademy.com", True, tarifs=tarifs)
        finally:
            B.poser_valeurs(T.tarifs_depuis_fichier())
        return {(langue, page): re.sub(r"\s+", " ", balises.texte((Path(dossier) / langue / f"{page}.html").read_text(encoding="utf-8"))
                                       .replace("\u2060", "").replace("\u00a0", " ").replace("\u202f", " "))
                for langue in LANGUES for page in PAGES}


class LaPhrase(unittest.TestCase):
    def test_la_regle_d_aujourd_hui_garde_ses_mots_dans_les_cinq_langues(self) -> None:
        self.assertEqual({l: V.clause(DECISION, l) for l in LANGUES}, AUJOURDHUI)
        self.assertEqual({l: V.clause(DECISION, l, article=True) for l in LANGUES}, ARTICLE)

    def test_chaque_langue_accorde_un_autre_nombre(self) -> None:
        attendus = {
            "fr": ("trois visites d’une minute au plus par séance, soit trois minutes au plus",
                   "deux visites de deux minutes au plus par séance, et trois minutes au plus en tout",
                   "deux visites au plus par séance, et quatre minutes au plus en tout",
                   "une visite de 90 secondes au plus par séance",
                   "12 visites d’une minute au plus par séance, soit 12 minutes au plus"),
            "en": ("no more than three visits per session, of no more than one minute each, so three minutes at most",
                   "no more than two visits per session, of no more than two minutes each, and three minutes at most in total",
                   "no more than two visits per session, and four minutes at most in total",
                   "one visit per session, of no more than 90 seconds",
                   "no more than 12 visits per session, of no more than one minute each, so 12 minutes at most"),
            "ar": ("ثلاث زيارات في الحصة الواحدة، لا تزيد كلٌّ منها على دقيقة واحدة، أي ثلاث دقائق على الأكثر",
                   "زيارتان في الحصة الواحدة، لا تزيد كلٌّ منهما على دقيقتين، ولا يزيد مجموعهما على ثلاث دقائق",
                   "زيارتان في الحصة الواحدة على الأكثر، ولا يزيد مجموعهما على أربع دقائق",
                   "زيارة واحدة في الحصة، لا تزيد على 90 ثانية",
                   "12 زيارة في الحصة الواحدة، لا تزيد كلٌّ منها على دقيقة واحدة، أي 12 دقيقة على الأكثر"),
            "es": ("tres visitas por sesión como máximo, de hasta un minuto cada una, es decir, tres minutos en total como máximo",
                   "dos visitas por sesión como máximo, de hasta dos minutos cada una, y tres minutos en total como máximo",
                   "dos visitas por sesión como máximo, y cuatro minutos en total como máximo",
                   "una visita por sesión, de hasta 90 segundos",
                   "12 visitas por sesión como máximo, de hasta un minuto cada una, es decir, 12 minutos en total como máximo"),
            "pt": ("até três visitas por sessão, de um minuto no máximo cada uma, ou seja, nunca mais de três minutos",
                   "até duas visitas por sessão, de dois minutos no máximo cada uma, e nunca mais de três minutos no total",
                   "até duas visitas por sessão, e nunca mais de quatro minutos no total",
                   "uma visita por sessão, de 90 segundos no máximo",
                   "até 12 visitas por sessão, de um minuto no máximo cada uma, ou seja, nunca mais de 12 minutos"),
        }
        cas = (regle(3, 60, 180), regle(2, 120, 180), regle(2, None, 240), regle(1, 90, 240), regle(12, 60, 720))
        for langue, phrases in attendus.items():
            self.assertEqual(tuple(V.clause(c, langue) for c in cas), phrases, langue)
        # Le total ne peut pas dépasser ce que donnent les visites, ni une visite durer plus que le total.
        self.assertEqual(V.clause(regle(2, 120, 600), "fr"), AUJOURDHUI["fr"])
        self.assertEqual(V.clause(regle(2, 600, 240), "fr"), V.clause(regle(2, None, 240), "fr"))

    def test_sans_regle_aucun_nombre(self) -> None:
        for langue in LANGUES:
            for article in (False, True):
                phrase = V.clause(None, langue, article=article)
                self.assertNotRegex(phrase, r"\d", langue)
                self.assertNotIn(V._MOTS[langue][3], phrase, langue)


class LaRegleVientDeLaBase(unittest.TestCase):
    def test_la_cle_de_la_base_commande(self) -> None:
        self.assertEqual(T.regle_visites(T.valider_tarifs(reponse(observation=regle(3, 60, 180)))), regle(3, 60, 180))
        self.assertEqual(T.regle_visites(T.valider_tarifs(reponse(observation=regle(2, None, 240)))), regle(2, None, 240))

    def test_sans_la_cle_la_decision_du_directeur_reste(self) -> None:
        self.assertEqual(T.regle_visites(T.valider_tarifs(reponse())), DECISION)
        self.assertEqual(T.regle_visites(T.tarifs_depuis_fichier()), DECISION)

    def test_fermee_ou_illisible_le_site_ne_donne_aucun_nombre_et_garde_les_prix_de_la_base(self) -> None:
        for brut in (None, {}, [], "2", regle(0, 120, 240), regle(2, 5, 240), regle(2, 120, None), regle(True, 120, 240),
                     {**DECISION, "autre": 1}, {"visitesParSeance": 2}):
            tarifs = reponse(observation=brut)
            tarifs["courante"] = {**tarifs["courante"], "tarifEnfantMineur": 6100}
            lus = T.valider_tarifs(tarifs)
            self.assertIsNone(T.regle_visites(lus), brut)
            self.assertEqual(lus["courante"]["tarifEnfantMineur"], 6100)

    def test_le_journal_de_la_mise_en_ligne_dit_d_ou_vient_la_regle(self) -> None:
        for cles, attendu in (({}, "la base ne la donne pas"), ({"observation": regle(3, 60, 180)}, "règle lue dans la base"),
                              ({"observation": None}, "aucun nombre affiché")):
            lignes: list[str] = []
            with unittest.mock.patch.object(T, "tarifs_depuis_base", return_value=T.valider_tarifs(reponse(**cles))):
                T.charger_tarifs(journal=lignes.append)
            self.assertEqual(sum(l.startswith("Visites d'un parent : ") and attendu in l for l in lignes), 1, lignes)


class ToutLeSiteLaDit(unittest.TestCase):
    def test_aucun_texte_n_ecrit_la_regle_a_la_main(self) -> None:
        a_la_main = re.compile(r"(?i)\b(?:deux|trois|\d+) visites?\b|\b(?:two|three|\d+) visits?\b|\b(?:dos|duas|tres|três|\d+) visitas?\b|زيارتان|زيارتين")
        for fichier in [*(SITE / "content").glob("pages*.json"), *(SITE / "content").glob("ui.*.json"), SITE / "content" / "direction.json", SITE / "build_site.py"]:
            self.assertIsNone(a_la_main.search(fichier.read_text(encoding="utf-8")), fichier.name)

    def test_les_cinq_pages_disent_la_regle_reglee(self) -> None:
        tarifs = copy.deepcopy(T.tarifs_depuis_fichier())
        for nouvelle in (DECISION, regle(3, 60, 180), None):
            tarifs["observation"] = nouvelle
            for (langue, page), lu in pages_lues(tarifs).items():
                voulue = V.clause(nouvelle, langue, article=page.startswith("articles/"))
                with self.subTest(langue=langue, page=page, regle=nouvelle):
                    self.assertIn(voulue, lu)
                    self.assertNotIn("{visites", lu)
                    if nouvelle is not DECISION:
                        self.assertNotIn(AUJOURDHUI[langue], lu)
                        self.assertNotIn(ARTICLE[langue], lu)


if __name__ == "__main__":
    unittest.main()
