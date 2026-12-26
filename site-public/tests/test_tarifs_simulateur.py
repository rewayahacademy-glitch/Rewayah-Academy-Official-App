"""Tarifs lus dans la base au build, et simulateur de prix.

Trois familles de controles :
- le module bloc_tarifs : validation stricte, lecture par un faux serveur, repli ;
- le HTML produit : prix, donnees injectees, aucune adresse ni cle ;
- le calcul JavaScript (node) compare au calcul de reference Python, cas par cas.
"""

from __future__ import annotations

import contextlib
import copy
import html
import http.server
import importlib.util
import io
import itertools
import json
import re
import shutil
import subprocess
import threading
import unittest
import unittest.mock
from datetime import date
from pathlib import Path
import os as _os

import balises

_os.environ.setdefault("RA_LANGUES", "fr")   # ces tests portent sur le site francais ; tests/test_langues.py construit les autres langues

SITE = Path(__file__).resolve().parents[1]
OUTPUT = SITE / "tests" / ".qa-tarifs"


def _charger(nom: str):
    spec = importlib.util.spec_from_file_location(nom, SITE / f"{nom}.py")
    module = importlib.util.module_from_spec(spec)
    import sys
    sys.modules[nom] = module
    spec.loader.exec_module(module)
    return module


BUILDER = _charger("build_site")
TARIFS = BUILDER.tarifs_mod
TARIFS_DECISION = TARIFS.TARIFS_FALLBACK
NODE = shutil.which("node")
NBSP = " "


def politique_valide() -> dict:
    tarifs, _ = TARIFS.charger_tarifs(env={}, journal=lambda *_: None)
    return copy.deepcopy(tarifs["courante"])


def donnees() -> dict:
    """Les donnees du simulateur quand la direction ouvre 12 mois payables en une fois (H22) : le calcul du paiement
    d'avance reste juste pour le jour ou elle l'ouvre. Ce que le site publie par defaut (un mois) : `TestUnMois`."""
    tarifs, _ = TARIFS.charger_tarifs(env={}, journal=lambda *_: None)
    tarifs = copy.deepcopy(tarifs)
    decision = json.loads(TARIFS_DECISION.read_text(encoding="utf-8"))
    tarifs["courante"]["prepaiement"] = TARIFS.prepaiement_permis(decision["remises"]["prepaiement"], 12)
    return TARIFS.donnees_simulateur_dict(tarifs)


def eleve(age: int, bourse: bool = False) -> dict:
    return {"age": age, "bourse": bourse}


class FauxServeur:
    """Un faux PostgREST local : rend ce qu'on lui demande, note la requete."""

    def __init__(self, statut: int = 200, corps: object = None, redirige: bool = False) -> None:
        self.requetes: list[dict] = []
        outer = self

        class Gestionnaire(http.server.BaseHTTPRequestHandler):
            def do_POST(self) -> None:  # noqa: N802
                longueur = int(self.headers.get("Content-Length", "0"))
                outer.requetes.append({"chemin": self.path, "apikey": self.headers.get("apikey"),
                                       "corps": self.rfile.read(longueur)})
                if redirige:
                    self.send_response(302)
                    self.send_header("Location", "http://127.0.0.1:9/ailleurs")
                    self.end_headers()
                    return
                octets = (corps if isinstance(corps, bytes) else json.dumps(corps).encode("utf-8"))
                self.send_response(statut)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(octets)))
                self.end_headers()
                self.wfile.write(octets)

            def log_message(self, *args) -> None:  # silence
                return

        self.serveur = http.server.HTTPServer(("127.0.0.1", 0), Gestionnaire)
        self.fil = threading.Thread(target=self.serveur.serve_forever, daemon=True)

    def __enter__(self) -> "FauxServeur":
        self.fil.start()
        self.url = f"http://127.0.0.1:{self.serveur.server_address[1]}"
        return self

    def __exit__(self, *args) -> None:
        self.serveur.shutdown()
        self.serveur.server_close()


class ValidationStricte(unittest.TestCase):
    def test_la_reponse_valide_est_acceptee(self) -> None:
        brut = {"courante": politique_valide(), "suivante": None}
        self.assertEqual(TARIFS.valider_tarifs(brut)["courante"]["tarifEnfantMineur"], 5500)

    def test_l_offre_individuelle_de_la_base_est_lue_et_ne_fait_jamais_refuser_le_reste(self) -> None:
        """La base joint l'offre du cours individuel à la même réponse. Absente ou illisible, elle ne se dit pas ; dans tous
        les cas le site continue de suivre les réglages de la direction (origine « base »)."""
        politiques = {"courante": politique_valide(), "suivante": None}
        offre = {"prixEnfantMineur": 7900, "prixAdulteMineur": 8500, "dureeMinutes": 45, "seancesParSemaine": 3}
        cas = [(offre, offre), (None, None), ({}, None), ({**offre, "autre": 1}, None), ({**offre, "dureeMinutes": "45"}, None),
               ({**offre, "prixAdulteMineur": None}, None), ({**offre, "seancesParSemaine": 0}, None), ([offre], None)]
        for envoyee, attendue in cas:
            with FauxServeur(corps={**politiques, "individuel": envoyee}) as serveur:
                lus, origine = TARIFS.charger_tarifs({"SUPABASE_URL": serveur.url, "SUPABASE_ANON_KEY": "cle-publiable"}, journal=lambda *_: None)
            self.assertEqual(origine, "base", envoyee)
            self.assertEqual(TARIFS.offre_individuelle(lus), attendue, envoyee)
            self.assertEqual(lus["courante"], politiques["courante"], envoyee)

    def test_le_depot_ne_porte_aucun_prix_individuel(self) -> None:
        self.assertIsNone(TARIFS.offre_individuelle(TARIFS.tarifs_depuis_fichier()))

    def test_cle_inconnue_refusee(self) -> None:
        p = politique_valide()
        p["margeEnseignant"] = 1
        with self.assertRaises(TARIFS.TarifsInvalides):
            TARIFS.valider_tarifs({"courante": p, "suivante": None})

    def test_le_delai_de_remboursement_servi_par_la_base_est_accepte(self) -> None:
        p = politique_valide()
        p["remboursementDelaiJours"] = 14
        self.assertEqual(TARIFS.valider_tarifs({"courante": p, "suivante": None})["courante"]["tarifEnfantMineur"], 5500)

    def test_types_et_bornes_refuses(self) -> None:
        for cle, valeur in (("tarifEnfantMineur", "55"), ("tarifEnfantMineur", 0), ("tarifAdulteMineur", True),
                            ("ageAdulte", 3), ("devise", "usd"), ("version", "<b>"), ("dateEffet", "2026-13-40"),
                            ("cumulMaxPourMille", 1001), ("horsTaxes", "oui")):
            with self.subTest(cle=cle, valeur=valeur):
                p = politique_valide()
                p[cle] = valeur
                with self.assertRaises(TARIFS.TarifsInvalides):
                    TARIFS.valider_tarifs({"courante": p, "suivante": None})

    def test_remises_foyer_mal_rangees_refusees(self) -> None:
        p = politique_valide()
        p["remisesFoyer"] = [{"aPartirDuRang": 3, "pourMille": 150}, {"aPartirDuRang": 2, "pourMille": 80}]
        with self.assertRaises(TARIFS.TarifsInvalides):
            TARIFS.valider_tarifs({"courante": p, "suivante": None})

    def test_suivante_doit_etre_posterieure(self) -> None:
        p = politique_valide()
        with self.assertRaises(TARIFS.TarifsInvalides):
            TARIFS.valider_tarifs({"courante": p, "suivante": copy.deepcopy(p)})

    def test_cle_dupliquee_dans_le_json_refusee(self) -> None:
        brut = b'{"courante":null,"courante":null,"suivante":null}'
        with FauxServeur(corps=brut) as faux:
            with self.assertRaises(TARIFS.TarifsInvalides):
                TARIFS.tarifs_depuis_base({"SUPABASE_URL": faux.url, "SUPABASE_PUBLISHABLE_KEY": "cle-test"})


class LectureDeLaBase(unittest.TestCase):
    def reponse_v2(self) -> dict:
        p = politique_valide()
        p["tarifEnfantMineur"] = 6000
        p["dateEffet"] = "2099-01-01"
        p["version"] = "v-futur"
        return {"courante": politique_valide(), "suivante": p}

    def test_lecture_par_faux_serveur_avec_la_cle_publiable(self) -> None:
        with FauxServeur(corps=self.reponse_v2()) as faux:
            tarifs, origine = TARIFS.charger_tarifs(
                env={"SUPABASE_URL": faux.url, "SUPABASE_PUBLISHABLE_KEY": "cle-test"}, journal=lambda *_: None)
        self.assertEqual(origine, "base")
        self.assertEqual(faux.requetes[0]["chemin"], "/rest/v1/rpc/tarifs_publics")
        self.assertEqual(faux.requetes[0]["apikey"], "cle-test")
        self.assertEqual(faux.requetes[0]["corps"], b"{}")
        self.assertEqual(TARIFS.politique_affichee(tarifs)["tarifEnfantMineur"], 6000)

    def test_une_politique_qui_ne_change_rien_pour_les_familles_ne_s_annonce_pas(self) -> None:
        """Celle du 1er janvier 2027 change la paie des enseignants : la page Tarifs disait que les prix valent à partir du
        1er janvier, puis redonnait les mêmes « jusqu'à cette date », en français même dans les autres langues."""
        jour = date(2026, 12, 23)
        courante = {**politique_valide(), "dateEffet": "2026-12-01", "version": "v1"}
        meme = {**courante, "dateEffet": "2027-01-01", "version": "v2"}
        autre = {**meme, "tarifAdulteMineur": courante["tarifAdulteMineur"] + 500}
        self.assertEqual(TARIFS.note_date_effet({"courante": courante, "suivante": meme}, jour), "")
        self.assertNotIn("price-note", TARIFS.rendre_tarifs_section("echeances", {"courante": courante, "suivante": meme}, jour))
        self.assertIn("1er janvier 2027", TARIFS.note_date_effet({"courante": courante, "suivante": autre}, jour))
        # Une première politique pas encore en vigueur, elle, se dit toujours.
        self.assertIn("1er janvier 2027", TARIFS.note_date_effet({"courante": meme, "suivante": None}, jour))

    def test_les_prix_du_html_suivent_la_base_et_ni_url_ni_cle_ne_sortent(self) -> None:
        with FauxServeur(corps=self.reponse_v2()) as faux:
            env = {"SUPABASE_URL": faux.url, "SUPABASE_PUBLISHABLE_KEY": "cle-secrete-de-test"}
            sortie = SITE / "tests" / ".qa-base"
            BUILDER.build(sortie, "https://rewayah-academy.vercel.app", False, env=env, today=date(2026, 10, 19))
        rendu = "\n".join(p.read_text(encoding="utf-8") for p in sortie.rglob("*.html"))
        self.assertIn(f"60{NBSP}$", rendu)
        self.assertIn("à partir du 1er janvier 2099", rendu)
        # Les encarts de la décision suivent la politique affichée : jamais deux prix pour la même formule.
        cours = (sortie / "fr" / "cours.html").read_text(encoding="utf-8")
        # La place de chaque tuile au bureau (style calculé au build) n'entre pas dans la comparaison des mots.
        fiches = re.sub(r' style="--c: [^"]*"', "", cours[cours.index('class="fiches"'):])
        # Le montant se pose en grand dans sa propre balise ; la phrase de l'encart reste entiere une fois les balises otees.
        self.assertIn(f'<li class="fiche__prix"><span class="fiche__montant">60{NBSP}$</span> par mois.<span class="fiche__monnaie">Prix en dollars américains.', fiches)
        texte_fiches = re.sub(r"<[^>]+>", "", fiches)
        self.assertIn(f"60{NBSP}$ par mois.", texte_fiches)
        self.assertNotIn(f"55{NBSP}$ par mois", texte_fiches)
        recrutement = (sortie / "fr" / "recrutement.html").read_text(encoding="utf-8")
        # La paie des enseignants reste dans l'application (directeur, 06/11/2026) : aucun montant ni pourcentage de paie.
        self.assertIn("classes de 4 à 6 élèves", recrutement.replace(NBSP, " "))
        for interdit in ("par mois pour une classe", "47", "550", "141", "avant le 5"):
            self.assertNotIn(interdit, re.sub(r"<[^>]+>", " ", recrutement.split("<main", 1)[1]).replace(NBSP, " "))
        for interdit in (faux.url, "127.0.0.1", "cle-secrete-de-test", "apikey", "rpc/tarifs_publics"):
            self.assertNotIn(interdit, rendu)
        self.assertIsNone(re.search(r"supabase\.co(?!m)", rendu.replace(BUILDER.FONCTION_DESINSCRIPTION, "")))
        shutil.rmtree(sortie, ignore_errors=True)

    def test_repli_sur_erreur_http_json_invalide_redirection_et_variables_absentes(self) -> None:
        cas = {
            "http 500": FauxServeur(statut=500, corps={"message": "boum"}),
            "json invalide": FauxServeur(corps=b"pas du json"),
            "schema invalide": FauxServeur(corps={"courante": {"prix": 1}, "suivante": None}),
            "schema invalide, offre individuelle presente": FauxServeur(corps={
                "courante": {"prix": 1}, "suivante": None,
                "individuel": {"prixEnfantMineur": 7900, "prixAdulteMineur": 8500, "dureeMinutes": 45, "seancesParSemaine": 3}}),
            "redirection": FauxServeur(redirige=True),
        }
        for nom, faux in cas.items():
            with self.subTest(nom), faux:
                messages: list[str] = []
                tarifs, origine = TARIFS.charger_tarifs(
                    env={"SUPABASE_URL": faux.url, "SUPABASE_PUBLISHABLE_KEY": "k"}, journal=messages.append)
                self.assertEqual(origine, "fichier")
                self.assertTrue(any("repli" in m for m in messages))
                self.assertIsNone(TARIFS.offre_individuelle(tarifs))
                self.assertEqual(tarifs["courante"]["tarifEnfantMineur"], 5500)
        messages = []
        _, origine = TARIFS.charger_tarifs(env={}, journal=messages.append)
        self.assertEqual(origine, "fichier")
        self.assertIn("absentes", messages[0])

    def test_la_construction_finit_par_dire_que_le_cours_individuel_n_est_plus_affiche(self) -> None:
        """Le cours individuel ne vient que de la base. Si une construction ne peut pas la lire, il quitte le site : la dernière
        ligne du journal le dit en clair, une fois. Quand la base répond, cette alerte n'existe pas."""
        offre = {"prixEnfantMineur": 7900, "prixAdulteMineur": 8500, "dureeMinutes": 45, "seancesParSemaine": 3}
        cas = (({"courante": {"prix": 1}, "suivante": None, "individuel": offre}, True),
               ({"courante": politique_valide(), "suivante": None, "individuel": offre}, False),
               ({"courante": politique_valide(), "suivante": None}, False))
        for corps, alerte in cas:
            with self.subTest(alerte=alerte), FauxServeur(corps=corps) as faux, \
                    unittest.mock.patch.dict("os.environ", {"SUPABASE_URL": faux.url, "SUPABASE_ANON_KEY": "k"}), \
                    unittest.mock.patch.object(BUILDER, "build") as construire, \
                    unittest.mock.patch("sys.argv", ["build_site.py", "--output", "sortie"]), \
                    contextlib.redirect_stdout(io.StringIO()) as journal:
                BUILDER.main()
            lignes = journal.getvalue().strip().splitlines()
            self.assertEqual(sum("NON AFFICHÉ" in l for l in lignes), int(alerte), lignes)
            self.assertEqual(lignes[-1].startswith("Cours individuel : NON AFFICHÉ"), alerte, lignes)
            construire.assert_called_once()
            self.assertEqual(construire.call_args.kwargs["tarifs"]["courante"]["tarifEnfantMineur"], 5500)

    def test_adresse_non_https_distante_refusee(self) -> None:
        with self.assertRaises(ValueError):
            TARIFS.tarifs_depuis_base({"SUPABASE_URL": "http://exemple.org", "SUPABASE_PUBLISHABLE_KEY": "k"})

    def test_le_repli_donne_les_valeurs_en_vigueur(self) -> None:
        tarifs = TARIFS.tarifs_depuis_fichier()
        p = tarifs["courante"]
        self.assertEqual((p["tarifEnfantMineur"], p["tarifAdulteMineur"], p["ageAdulte"], p["horsTaxes"]),
                         (5500, 6500, 18, True))
        self.assertFalse(p["essaiActif"])
        self.assertEqual(p["remisesFoyer"], [{"aPartirDuRang": 2, "pourMille": 80},
                                             {"aPartirDuRang": 3, "pourMille": 150}])
        self.assertEqual(p["cumulMaxPourMille"], 250)

    def test_la_copie_du_repli_est_la_decision(self) -> None:
        decision = SITE.parent / "docs" / "current" / "tarifs-2026-10-18.json"
        if decision.exists():
            self.assertEqual(decision.read_bytes(), (SITE / "content" / "tarifs.json").read_bytes())

    def test_le_prix_d_une_seance_est_celui_de_la_decision(self) -> None:
        """Le site le calcule depuis le prix du mois, pour suivre la base : avec les prix d'aujourd'hui, il retombe au centime
        pres sur les 4,23 $ et 5,00 $ ecrits dans la decision du 18/10/2026."""
        formules = json.loads((SITE / "content" / "tarifs.json").read_text(encoding="utf-8"))["formules"]
        for cle in ("enfant", "adulte"):
            f = formules[cle]
            with self.subTest(formule=cle):
                self.assertEqual(TARIFS.prix_par_seance(f["prix_mensuel_mineur"], f["seances_par_semaine"]), f["prix_seance_mineur"])

    def test_echappement_html_des_valeurs(self) -> None:
        self.assertEqual(TARIFS.esc("<script>"), "&lt;script&gt;")
        self.assertNotIn("<", TARIFS.donnees_simulateur(TARIFS.tarifs_depuis_fichier()))
        self.assertEqual(TARIFS.fmt_montant(10560, "USD"), f"105,60{NBSP}$")
        self.assertEqual(TARIFS.fmt_montant(5500, "USD"), f"55{NBSP}$")


class PageGeneree(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        BUILDER.build(OUTPUT, "https://rewayah-academy.vercel.app", False, env={}, today=date(2026, 10, 19))
        cls.tarifs_html = (OUTPUT / "fr" / "tarifs.html").read_text(encoding="utf-8")
        cls.accueil = (OUTPUT / "fr" / "index.html").read_text(encoding="utf-8")

    def test_la_page_tarifs_affiche_les_valeurs_en_vigueur(self) -> None:
        texte = re.sub(r"<[^>]+>", "|", self.tarifs_html)
        # Le texte courant lie ses petits mots par des espaces insecables : les phrases se comparent sans elles.
        plat = texte.replace(NBSP, " ")
        for attendu in (f"55{NBSP}$", f"65{NBSP}$", f"105,60{NBSP}$", f"152,35{NBSP}$", f"199,10{NBSP}$",
                        f"8{NBSP}%", f"15{NBSP}%", f"30{NBSP}%", f"25{NBSP}%",
                        f"20{NBSP}$", "6 à 17 ans", "18 ans et plus", "aucune taxe n’est ajoutée",
                        "dans les 14 jours qui suivent votre premier paiement", "moins les séances déjà suivies"):
            self.assertIn(attendu, texte if NBSP in attendu else plat)
        for caduc in ("Aucun montant n'est affiché", "Les deux premiers membres gardent leur tarif",
                      "momentanément indisponibles", "50 $", "60 $", "première semaine", "en entier", "intégral",
                      # H22 (directeur, 18/12/2026) : un mois a la fois ; aucune remise de paiement d'avance promise.
                      "Paiement au trimestre", "Paiement à l'année", "prépaiement"):
            self.assertNotIn(caduc, self.tarifs_html)
        self.assertNotIn("—", self.tarifs_html)

    def test_les_dates_du_paiement_sont_celles_de_la_decision(self) -> None:
        # La page Annulation renvoie à la page Tarifs pour les dates exactes : elles doivent y être, et ce sont
        # celles de la décision du 18/10 (renouvellement le 1er, rappels J-7, J-3, J-1, délai de grâce du 1er au 3,
        # suspension le 4), avec la place gardée jusqu'au 15 et libérée le 16 (23/10) ; remboursement possible pendant
        # 14 jours à compter du premier paiement, moins les séances suivies (décisions du 02/11 et du 23/11/2026).
        plat = re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", self.tarifs_html).replace(NBSP, " "))
        for attendu in ("Les dates du paiement", "14 jours Après votre premier paiement", "Le 1er Le début du mois à payer",
                        "des rappels 7 jours, 3 jours et 1 jour avant", "Du 1er au 3", "À partir du 4 Sans paiement",
                        "La place est gardée jusqu’au 15", "Le 16 La place est libérée"):
            self.assertIn(attendu, plat)
        # Un nombre ne se separe pas de son unite en fin de ligne.
        self.assertIn(f"1{NBSP}jour", self.tarifs_html)
        self.assertIn(f"14{NBSP}jours", self.tarifs_html)
        annulation = (OUTPUT / "fr" / "legal" / "annulation-remboursement.html").read_text(encoding="utf-8")
        self.assertIn("politique tarifaire en vigueur (page Tarifs)", annulation.replace(NBSP, " "))
        c = json.loads(TARIFS_DECISION.read_text(encoding="utf-8"))["calendrier_paiement"]
        mauvais = copy.deepcopy(json.loads(TARIFS_DECISION.read_text(encoding="utf-8")))
        mauvais["calendrier_paiement"]["place_liberee_jour"] = c["suspension_jour"] + c["place_gardee_jours"]
        chemin = OUTPUT.parent / ".qa-calendrier.json"
        chemin.write_text(json.dumps(mauvais), encoding="utf-8")
        try:
            with self.assertRaisesRegex(ValueError, "incohérent"):
                TARIFS.calendrier_paiement(chemin)
        finally:
            chemin.unlink()

    def test_les_tuiles_des_encarts_remplissent_leur_rangee(self) -> None:
        # Au bureau, le prix puis sa phrase sur toute la largeur ; chaque rangée de tuiles occupe exactement les six
        # colonnes, avec des tuiles de même largeur, pour que les bords des rangées tombent sur la même grille.
        for cle in ("encart_enfant", "encart_adulte"):
            phrases = re.split(r"(?<=\.) (?=[A-ZÀ-Ý0-9])", TARIFS.encarts_publics()[cle])
            places = TARIFS.places_fiche(phrases)
            self.assertEqual((places[1], places[0]), ("--c: 1 / -1; --r: 1", "--c: 1 / -1; --r: 2"))
            rangees: dict[int, list[tuple[int, int]]] = {}
            for k in range(2, len(phrases)):
                m = re.fullmatch(r"--c: (\d+) / span (\d+); --r: (\d+)", places[k])
                self.assertIsNotNone(m, places[k])
                rangees.setdefault(int(m[3]), []).append((int(m[1]), int(m[2])))
            for rang, cases in rangees.items():
                cases.sort()
                self.assertEqual(sum(s for _, s in cases), 6, (cle, rang))
                self.assertEqual(len({s for _, s in cases}), 1, (cle, rang))
                self.assertTrue(all(a + s == b for (a, s), (b, _) in zip(cases, cases[1:])), (cle, rang))

    def test_l_accueil_lit_les_memes_donnees(self) -> None:
        self.assertIn(f"55{NBSP}$", self.accueil)
        self.assertIn("Dès le 2e inscrit de la famille, une remise s’applique.", self.accueil.replace(NBSP, " "))
        self.assertNotIn("Selon le tarif en vigueur", self.accueil)
        for page in (self.accueil, self.tarifs_html):
            self.assertIn(f'<span class="prix-seance">soit 4,23{NBSP}$ la séance</span>', page)
            self.assertIn(f'<span class="prix-seance">soit 5{NBSP}$ la séance</span>', page)
            # Et sur quoi il est calcule : un mois peut compter douze ou quatorze seances (pilote, 23/12/2026).
            self.assertIn("Le prix d’une séance est calculé sur 13 séances par mois, en moyenne.", html.unescape(page).replace(NBSP, " "))

    def test_les_treize_seances_du_mois_suivent_la_decision(self) -> None:
        """Pilote, 24/12/2026 : aucun nombre écrit à la main. Les séances par semaine se lisent dans la décision des tarifs ; la phrase
        est la même pour l'enfant et l'adulte tant que les deux formules en ont autant."""
        formules = json.loads(TARIFS.TARIFS_FALLBACK.read_text(encoding="utf-8"))["formules"]
        par_semaine = {formules[nom]["seances_par_semaine"] for nom in ("enfant", "adulte")}
        self.assertEqual(len(par_semaine), 1)
        self.assertEqual(TARIFS.seances_par_mois(), 52 * par_semaine.pop() // 12)

    def test_les_donnees_injectees_sont_celles_du_calcul(self) -> None:
        for page in (self.tarifs_html, self.accueil):
            blocs = balises.contenus(page, "script", type="application/json", id="tarifs-data")
            self.assertEqual(len(blocs), 1)
            tarifs, _ = TARIFS.charger_tarifs(env={}, journal=lambda *_: None)
            self.assertEqual(json.loads(blocs[0]), TARIFS.donnees_simulateur_dict(tarifs))

    def test_aucune_adresse_ni_cle_dans_le_html(self) -> None:
        # avis.js (avis en direct, directeur 06/11/2026) nomme l'en-tete « apikey » qu'il envoie ; il ne porte ni adresse ni cle :
        # elles ne viennent que du bloc #avis-direct, absent ici (aucune source publiable), et teste dans test_avis.
        rendu = "\n".join(p.read_text(encoding="utf-8") for p in OUTPUT.rglob("*") if p.suffix in {".html", ".js", ".css", ".json", ".xml", ".txt"} and p.name != "avis.js")
        script = (SITE / "styles" / "avis.js").read_text(encoding="utf-8")
        self.assertIsNone(re.search(r"supabase\.co|eyJ[A-Za-z0-9_-]{20,}|sb_(publishable|secret)_", script))
        self.assertIsNone(re.search(r"supabase\.co(?!m)", rendu.replace(BUILDER.FONCTION_DESINSCRIPTION, "")))
        for interdit in ("apikey", "service_role", "sb_publishable", "sb_secret", "SUPABASE_"):
            self.assertNotIn(interdit, rendu)
        self.assertIsNone(re.search(r"eyJ[A-Za-z0-9_-]{20,}", rendu))

    def test_accessibilite_et_repli_sans_javascript(self) -> None:
        self.assertIn('role="status" aria-live="polite"', self.tarifs_html)
        self.assertIn("<noscript>", self.tarifs_html)
        self.assertIn("Le simulateur demande JavaScript", self.tarifs_html)
        for identifiant in ("sim-total", "sim-paiement", "sim-parrainage", "sim-students", "sim-result"):
            self.assertIn(f'id="{identifiant}"', self.tarifs_html)
        for libelle in ('<label for="sim-total">Combien de personnes de votre foyer inscrivez-vous', "<label>Parrainage"):
            self.assertIn(libelle, self.tarifs_html.replace("\u2060", ""))  # le trait d'union insecable
        # Un mois a la fois (H22) : le menu « Paiement » n'a qu'une reponse, il ne se montre pas. Il revient des que la
        # politique permet de payer un trimestre ou une annee.
        self.assertIn("<label hidden>Paiement", self.tarifs_html)
        fermee = TARIFS.tarifs_depuis_fichier()
        ouverte = {**fermee, "courante": {**fermee["courante"], "prepaiement": {"trimestrielPourMille": 50, "annuelPourMille": 100}}}
        self.assertFalse(TARIFS.choix_de_paiement(fermee))
        self.assertTrue(TARIFS.choix_de_paiement(ouverte))

    def test_le_simulateur_n_a_aucun_nombre_de_tarif_en_dur(self) -> None:
        source = (SITE / "styles" / "site.js").read_text(encoding="utf-8")
        source = re.sub(r"/\*.*?\*/", "", source, flags=re.S)
        source = re.sub(r"//.*", "", source)
        for nombre in ("5500", "6500", "2000", "250", "150", "80", "55", "65", "18", "20", "30", "12", "1000", "100"):
            self.assertIsNone(re.search(rf"(?<![\w.]){nombre}(?![\w.])", source), nombre)

    def test_apercu_jamais_indexe(self) -> None:
        # L'indexation n'est ouverte que par la construction de production (test_build_site_qa.ProductionSiteQA).
        self.assertIn('content="noindex,nofollow"', self.tarifs_html)

    def test_pages_juridiques_sans_repere_a_completer(self) -> None:
        for route in ("legal/mentions", "legal/conditions", "legal/annulation-remboursement",
                      "legal/confidentialite", "legal/cookies", "protection-des-enfants"):
            texte = (OUTPUT / "fr" / f"{route}.html").read_text(encoding="utf-8")
            self.assertNotIn("à compléter", texte.replace(NBSP, " "))
            self.assertNotIn("Cette page est en préparation", texte)
        mentions = (OUTPUT / "fr" / "legal" / "mentions.html").read_text(encoding="utf-8")
        self.assertIn("Supabase Inc.", mentions)
        self.assertIn("Irlande", mentions)


class TestUnMois(unittest.TestCase):
    """H22 (directeur, 18/12/2026 : « par défaut, il ne peut payer qu'un seul mois ») : le site suit la même règle que la
    base (`private.pub_tarifs_politique`) ; la remise du trimestre n'est dite qu'à partir de 3 mois payables en une
    fois, celle de l'année qu'à 12."""

    def test_la_decision_publie_un_mois(self) -> None:
        decision = json.loads(TARIFS_DECISION.read_text(encoding="utf-8"))
        self.assertEqual(decision["regles_publiques"]["mois_payables_en_une_fois"], 1)
        self.assertNotIn("trimestre", decision["site_public"]["encart_remises"])
        self.assertNotIn("année", decision["site_public"]["encart_remises"])
        self.assertIsNone(TARIFS.tarifs_depuis_fichier()["courante"]["prepaiement"])

    def test_le_simulateur_ne_propose_que_chaque_mois(self) -> None:
        tarifs, _ = TARIFS.charger_tarifs(env={}, journal=lambda *_: None)
        d = TARIFS.donnees_simulateur_dict(tarifs)
        self.assertIsNone(d["prepaiement"]["trimestre"]["pourMille"])
        self.assertIsNone(d["prepaiement"]["annee"]["pourMille"])

    def test_les_seuils_sont_ceux_de_la_base(self) -> None:
        pre = {"trimestriel_pour_mille": 50, "annuel_pour_mille": 100}
        self.assertIsNone(TARIFS.prepaiement_permis(pre, 1))
        self.assertIsNone(TARIFS.prepaiement_permis(pre, 2))
        self.assertEqual(TARIFS.prepaiement_permis(pre, 3), {"trimestrielPourMille": 50, "annuelPourMille": None})
        self.assertEqual(TARIFS.prepaiement_permis(pre, 11), {"trimestrielPourMille": 50, "annuelPourMille": None})
        self.assertEqual(TARIFS.prepaiement_permis(pre, 12), {"trimestrielPourMille": 50, "annuelPourMille": 100})
        for faux in (0, 13, "3", None):
            with self.assertRaises(TARIFS.TarifsInvalides):
                TARIFS.prepaiement_permis(pre, faux)


# --- Calcul : reference Python et JavaScript --------------------------------

PAIEMENTS = ("mensuel", "trimestre", "annee")


def lancer_node(d: dict, cas: list[dict]) -> list[dict]:
    script = SITE / "tests" / "calcul_node.js"
    entree = json.dumps({"donnees": d, "cas": cas})
    sortie = subprocess.run([NODE, str(script)], input=entree, capture_output=True, text=True, timeout=60)
    if sortie.returncode != 0:
        raise AssertionError(sortie.stderr)
    return json.loads(sortie.stdout)


class CalculReference(unittest.TestCase):
    """Cas chiffres, a la main : 1 enfant, 1 adulte, 3 enfants, etc."""

    def calcul(self, eleves, paiement="mensuel", parrainage=False) -> dict:
        return TARIFS.calcul_reference(donnees(), eleves, paiement, parrainage)

    def test_un_enfant_un_adulte(self) -> None:
        self.assertEqual(self.calcul([eleve(9)])["totalPeriode"], 5500)
        self.assertEqual(self.calcul([eleve(17)])["totalPeriode"], 5500)
        self.assertEqual(self.calcul([eleve(18)])["totalPeriode"], 6500)
        self.assertEqual(self.calcul([eleve(40)])["totalPeriode"], 6500)

    def test_foyer(self) -> None:
        self.assertEqual(self.calcul([eleve(8)] * 2)["totalPeriode"], 10560)
        self.assertEqual(self.calcul([eleve(8)] * 3)["totalPeriode"], 15235)
        self.assertEqual(self.calcul([eleve(8)] * 4)["totalPeriode"], 19910)
        self.assertEqual(self.calcul([eleve(30)] * 2)["totalPeriode"], 12480)

    def test_prepaiement_seul_un_enfant(self) -> None:
        self.assertEqual(self.calcul([eleve(8)], "trimestre")["totalPeriode"], 15700)
        self.assertEqual(self.calcul([eleve(8)], "annee")["totalPeriode"], 59400)
        self.assertEqual(self.calcul([eleve(30)], "trimestre")["totalPeriode"], 18500)
        self.assertEqual(self.calcul([eleve(30)], "annee")["totalPeriode"], 70200)

    def test_foyer_et_annee_plafond_atteint(self) -> None:
        r = self.calcul([eleve(8)] * 3, "annee")
        self.assertEqual([l["total"] for l in r["lignes"]], [59400, 54100, 49500])
        # 3e : 15 % + 10 % = 25 % du prix : le plafond est atteint sans etre depasse (depuis le 23/11/2026 ; avec
        # 17 % il valait 1 320 centimes de moins). Le plafond qui joue se prouve en base (scenarios_paiement_famille).
        self.assertEqual(r["lignes"][2]["plafond"], 0)
        self.assertEqual(r["lignes"][1]["plafond"], 0)
        self.assertEqual(r["totalPeriode"], 163000)

    def test_bourse_seule(self) -> None:
        r = self.calcul([eleve(8, True)])
        self.assertEqual(r["totalPeriode"], 3850)
        self.assertEqual(self.calcul([eleve(30, True)])["totalPeriode"], 4550)

    def test_bourse_non_cumulable(self) -> None:
        # Le 2e est boursier : 30 % et non 8 %, ni 30 % + 8 %.
        r = self.calcul([eleve(8), eleve(8, True)])
        self.assertEqual([l["total"] for l in r["lignes"]], [5500, 3850])
        self.assertEqual(r["lignes"][1]["foyer"], 0)
        # Pas de prepaiement ni de parrainage sur la bourse.
        r = self.calcul([eleve(8, True)], "annee", True)
        self.assertEqual(r["totalPeriode"], 3850 * 12)
        self.assertEqual(r["credit"], 0)

    def test_parrainage_et_plafond(self) -> None:
        # Un enfant : le credit de 20 $ est borne par la marge de 25 % (13,75 $).
        r = self.calcul([eleve(8)], "mensuel", True)
        self.assertEqual((r["credit"], r["totalPeriode"], r["totalSansCredit"]), (1375, 4125, 5500))
        # Trois enfants : la marge restante (28,60 $) laisse passer les 20 $.
        r = self.calcul([eleve(8)] * 3, "mensuel", True)
        self.assertEqual((r["credit"], r["totalPeriode"]), (2000, 13235))  # 152,35 $ - 20 $ (23/11/2026, 15 % au 3e)
        # Annee : 10 % utilises sur 25 %, le credit passe entier.
        r = self.calcul([eleve(8)], "annee", True)
        self.assertEqual((r["credit"], r["totalPeriode"]), (2000, 57400))

    def test_invariants(self) -> None:
        d = donnees()
        for n, paiement, parrainage in itertools.product(range(1, 6), PAIEMENTS, (False, True)):
            for ages in itertools.product((6, 17, 18, 60), repeat=min(n, 3)):
                eleves = [eleve(a) for a in (list(ages) + [10] * n)[:n]]
                r = TARIFS.calcul_reference(d, eleves, paiement, parrainage)
                base = sum(l["base"] for l in r["lignes"])
                self.assertLessEqual(r["totalPeriode"], base)
                # Foyer + prepaiement + parrainage : au plus 25 % du prix (l'arrondi au dollar peut
                # ajouter au plus un demi-dollar par eleve).
                remise = base - r["totalPeriode"]
                self.assertLessEqual(remise, base * 250 // 1000 + 50 * n)


@unittest.skipUnless(NODE, "node absent : le calcul JavaScript n'est pas compare")
class CalculJavaScript(unittest.TestCase):
    def cas_exhaustifs(self) -> list[dict]:
        cas = []
        ages = (6, 12, 17, 18, 45)
        for n in range(1, 5):
            for combinaison in itertools.product(ages, repeat=n) if n <= 3 else [(8, 8, 30, 12)]:
                for bourses in itertools.product((False, True), repeat=n) if n <= 2 else [(False,) * n, (False, True, False, True)[:n]]:
                    for paiement, parrainage in itertools.product(PAIEMENTS, (False, True)):
                        cas.append({"eleves": [eleve(a, b) for a, b in zip(combinaison, bourses)],
                                    "paiement": paiement, "parrainage": parrainage})
        return cas

    def test_le_javascript_donne_exactement_le_calcul_de_reference(self) -> None:
        d = donnees()
        cas = self.cas_exhaustifs()
        self.assertGreater(len(cas), 1000)
        resultats = lancer_node(d, cas)
        self.assertEqual(len(resultats), len(cas))
        for c, js in zip(cas, resultats):
            attendu = TARIFS.calcul_reference(d, c["eleves"], c["paiement"], c["parrainage"])
            self.assertEqual(js["totalPeriode"], attendu["totalPeriode"], c)
            self.assertEqual(js["totalSansCredit"], attendu["totalSansCredit"], c)
            self.assertEqual(js["credit"], attendu["credit"], c)
            self.assertEqual(js["mois"], attendu["mois"], c)
            self.assertEqual([l["total"] for l in js["lignes"]], [l["total"] for l in attendu["lignes"]], c)
            self.assertEqual([l["plafond"] for l in js["lignes"]], [l["plafond"] for l in attendu["lignes"]], c)
            for valeur in [js["totalPeriode"], js["parMois"], *[l["total"] for l in js["lignes"]]]:
                self.assertIsInstance(valeur, int)

    def test_les_montants_sont_formates_comme_le_serveur_les_ecrit(self) -> None:
        d = donnees()
        valeurs = [0, 5, 100, 5500, 10560, 15235, 1234567, 59400, -1375]
        sortie = lancer_node(d, [{"montant": v} for v in valeurs])
        for v, texte in zip(valeurs, sortie):
            self.assertEqual(texte["texte"], TARIFS.fmt_montant(v, d["devise"]).replace(" ", " "))

    def test_un_montant_s_ecrit_comme_dans_sa_langue_sur_la_page_et_dans_le_simulateur(self) -> None:
        # « $4.23 » en anglais, « 4.23 $ » en arabe, « 4,23 $ » ailleurs ; la page et le simulateur ecrivent pareil.
        d = donnees()
        attendus = {"fr": "4,23 $", "es": "4,23 $", "pt": "4,23 $", "en": "$4.23", "ar": "4.23 $"}
        espaces = lambda t: " ".join(t.split())
        for langue, attendu in attendus.items():
            with self.subTest(langue=langue), unittest.mock.patch.object(TARIFS, "LANGUE", langue):
                montants, taux = [423, 5500, 6500, 10560, 123456], [80, 125, 300]
                self.assertEqual(espaces(TARIFS.fmt_montant(423, d["devise"])), attendu)
                page = [TARIFS.fmt_montant(m, d["devise"]) for m in montants] + [TARIFS.fmt_pour_mille(p) for p in taux]
                cas = [{"montant": m, "langue": langue} for m in montants] + [{"montant": p, "pourMille": True, "langue": langue} for p in taux]
                self.assertEqual([espaces(r["texte"]) for r in lancer_node(d, cas)], [espaces(t) for t in page])

    def test_la_fourchette_est_le_min_et_le_max_de_tous_les_ordres(self) -> None:
        d = donnees()
        melanges = [[eleve(8), eleve(30)], [eleve(30), eleve(8), eleve(8)], [eleve(8), eleve(8), eleve(30), eleve(30)],
                    [eleve(30), eleve(30), eleve(9), eleve(9), eleve(9)]]
        cas = [{"fourchette": True, "eleves": e, "paiement": p, "parrainage": False}
               for e in melanges for p in PAIEMENTS]
        for c, js in zip(cas, lancer_node(d, cas)):
            totaux = [TARIFS.calcul_reference(d, list(ordre), c["paiement"], False)["totalPeriode"]
                      for ordre in set(itertools.permutations(tuple(tuple(x.items()) for x in c["eleves"])))
                      for ordre in [[dict(t) for t in ordre]]]
            self.assertEqual((js["min"], js["max"]), (min(totaux), max(totaux)), c)

    def test_exemple_de_la_decision_deux_adultes(self) -> None:
        d = donnees()
        js = lancer_node(d, [{"eleves": [eleve(30), eleve(30)], "paiement": "mensuel", "parrainage": False}])[0]
        self.assertEqual(js["totalPeriode"], 12480)


if __name__ == "__main__":
    unittest.main()
