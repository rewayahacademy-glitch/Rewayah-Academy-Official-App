"""Le contrôle du site qui vient d'être mis en ligne (pilote, 25/12/2026) : « il AVERTIT sans faire échouer la mise en ligne, une seule lecture
par page, un refus 403 se note « non vérifié » et jamais « bon » ».

Tout se joue sur ce poste, avec un petit serveur qui tient la place du site : aucun essai ne lit le vrai site."""
from __future__ import annotations

import contextlib
import http.server
import importlib.util
import io
import json
import os
import subprocess
import sys
import tempfile
import threading
import unittest
import unittest.mock
from pathlib import Path

SITE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SITE))
import controle_servi as C  # noqa: E402

NUMERO = 1234
DEFI = {"x-vercel-mitigated": "challenge"}
Reponse = tuple[int, dict[str, str], bytes]


def construire(dossier: Path) -> Path:
    """Six pages par langue et un numéro : ce que la mise en ligne vient de fabriquer, en tout petit."""
    (dossier / C.VERSION).write_text(json.dumps({"version": "0.2.0", "build_number": str(NUMERO)}), encoding="utf-8")
    for langue in C.LANGUES:
        (dossier / langue / "articles").mkdir(parents=True)
        for nom in ("index", "aide", "cours", "familles", "tarifs", "articles/un-article"):
            (dossier / langue / f"{nom}.html").write_text(f"<h1>{langue}, {nom}</h1>", encoding="utf-8")
    return dossier


class FauxSite:
    """Le site servi : ce qu'on a construit, sauf ce qu'un essai change. Il garde chaque adresse demandée, dans l'ordre."""

    def __init__(self, construit: Path, changes: dict[str, Reponse]) -> None:
        self.demandes: list[str] = []
        fichiers = {"/" + C.VERSION: construit / C.VERSION}
        fichiers |= {C.adresse(p.relative_to(construit).as_posix()): p for p in construit.rglob("*.html")}
        site = self

        class Gestionnaire(http.server.BaseHTTPRequestHandler):
            def do_GET(self) -> None:  # noqa: N802
                site.demandes.append(self.path)
                statut, entetes, corps = changes.get(self.path) or (200, {}, fichiers[self.path].read_bytes())
                if statut:  # 0 : le site ne répond pas, la ligne se coupe
                    self.send_response(statut)
                    for nom, valeur in {**entetes, "Content-Length": str(len(corps))}.items():
                        self.send_header(nom, valeur)
                    self.end_headers()
                    self.wfile.write(corps)

            def log_message(self, *args) -> None:
                return

        self.serveur = http.server.HTTPServer(("127.0.0.1", 0), Gestionnaire)
        self.url = f"http://127.0.0.1:{self.serveur.server_address[1]}"

    def __enter__(self) -> "FauxSite":
        threading.Thread(target=self.serveur.serve_forever, kwargs={"poll_interval": 0.01}, daemon=True).start()
        return self

    def __exit__(self, *args) -> None:
        self.serveur.shutdown()
        self.serveur.server_close()


class MiseEnLigne(unittest.TestCase):
    def setUp(self) -> None:
        dossier = tempfile.TemporaryDirectory()
        self.addCleanup(dossier.cleanup)
        web = Path(dossier.name) / "web"
        web.mkdir()
        self.construit = construire(web)
        self.resume = Path(dossier.name) / "resume.md"
        self.adresses = ["/" + C.VERSION, *(C.adresse(p) for p in C.pages(self.construit, NUMERO))]

    def jouer(self, changes: dict[str, Reponse] | None = None) -> tuple[str, list[str]]:
        """Le contrôle comme la mise en ligne le lance ; ce qu'il écrit, et les adresses qu'il a demandées. Il ne fait jamais échouer."""
        ecrit = io.StringIO()
        vraie = C.lire
        with FauxSite(self.construit, changes or {}) as site:
            sur_ce_poste = lambda ou: vraie(ou.replace(C.SITE, site.url).replace(C.APPLICATION, site.url))  # noqa: E731
            with unittest.mock.patch.object(C, "lire", sur_ce_poste), unittest.mock.patch.object(C, "PAUSE", 0), \
                    unittest.mock.patch.dict(os.environ, {"no_proxy": "127.0.0.1", "GITHUB_STEP_SUMMARY": str(self.resume)}), \
                    contextlib.redirect_stdout(ecrit):
                self.assertEqual(C.main([str(self.construit)]), 0)
        self.assertEqual(len(site.demandes), len(set(site.demandes)), "une adresse a été lue deux fois")
        return ecrit.getvalue(), site.demandes

    def doute(self, sortie: str, mot: str) -> None:
        self.assertIn(f"::warning title=Site en ligne %3A {mot}::", sortie)
        self.assertNotIn("::notice", sortie)
        self.assertNotIn(" bon", sortie + self.resume.read_text(encoding="utf-8"))

    def test_tout_est_identique(self) -> None:
        sortie, demandes = self.jouer()
        self.assertIn("::notice title=Site en ligne %3A bon::6 lectures identiques sur 6.", sortie)
        self.assertNotIn("::warning", sortie)
        self.assertEqual(demandes, self.adresses)
        self.assertEqual([a.split("/")[1] for a in demandes[1:]], list(C.LANGUES))
        self.assertEqual(self.resume.read_text(encoding="utf-8").count("- identique : https://"), 6)

    def test_un_refus_se_dit_non_verifie_et_arrete_la_lecture(self) -> None:
        for refus in ((403, {}, b""), (429, {}, b""), (401, {}, b""), (403, DEFI, b""), (200, DEFI, b"<title>Vercel Security Checkpoint</title>"), (503, DEFI, b"")):
            with self.subTest(refus=refus):
                sortie, demandes = self.jouer({self.adresses[2]: refus})
                self.doute(sortie, "NON VÉRIFIÉ")
                self.assertEqual(demandes, self.adresses[:3])
                self.assertIn("2 lectures identiques sur 6.", sortie)
                self.assertIn(f"{C.SITE}{self.adresses[2]} : l’hébergeur a refusé la lecture", sortie)
                self.assertIn(f". Non lues ensuite : {', '.join(C.SITE + a for a in self.adresses[3:])}. Une personne", sortie)

    def test_un_refus_des_la_premiere_lecture(self) -> None:
        sortie, demandes = self.jouer({self.adresses[0]: (403, DEFI, b"")})
        self.doute(sortie, "NON VÉRIFIÉ")
        self.assertEqual(demandes, self.adresses[:1])
        self.assertIn("0 lecture identique sur 6.", sortie)

    def test_une_page_qui_n_est_pas_celle_qu_on_a_construite(self) -> None:
        for reponse, raison in (((200, {}, b"<h1>autre chose</h1>"), "le site montre autre chose que ce qui vient d’être construit"),
                                ((404, {}, b""), "le site répond 404 au lieu de la page"),
                                ((500, {}, b""), "le site répond 500 au lieu de la page"),
                                ((302, {"Location": "/ailleurs"}, b""), "le site répond 302 au lieu de la page")):
            with self.subTest(raison=raison):
                sortie, demandes = self.jouer({self.adresses[3]: reponse})
                self.doute(sortie, "À REGARDER")
                self.assertIn(f"5 lectures identiques sur 6. {C.SITE}{self.adresses[3]} : {raison}. Une personne", sortie)
                self.assertEqual(demandes, self.adresses)

    def test_l_ancienne_version_est_encore_en_ligne(self) -> None:
        # Les cinq pages n'ont pas changé d'une version à l'autre : sans le numéro, tout aurait l'air bon.
        ancienne = json.dumps({"version": "0.2.0", "build_number": str(NUMERO - 1)}).encode()
        sortie, _ = self.jouer({self.adresses[0]: (200, {}, ancienne)})
        self.doute(sortie, "À REGARDER")
        self.assertIn("le site montre encore la mise en ligne n° 1233, pas la n° 1234", sortie)

    def test_le_site_ne_repond_pas(self) -> None:
        sortie, demandes = self.jouer({self.adresses[1]: (0, {}, b"")})
        self.doute(sortie, "NON VÉRIFIÉ")
        self.assertIn("le site n’a pas répondu", sortie)
        self.assertEqual(demandes, self.adresses)

    def test_une_difference_passe_avant_un_refus_et_les_deux_se_disent(self) -> None:
        sortie, _ = self.jouer({self.adresses[1]: (200, {}, b"autre"), self.adresses[2]: (403, {}, b"")})
        self.doute(sortie, "À REGARDER")
        self.assertIn("autre chose que ce qui vient d’être construit", sortie)
        self.assertIn("a refusé la lecture (403)", sortie)

    def test_un_controle_casse_avertit_sans_rien_arreter(self) -> None:
        for arguments in ([str(self.construit / "nulle-part")], []):
            essai = subprocess.run([sys.executable, str(SITE / "controle_servi.py"), *arguments], capture_output=True, encoding="utf-8",
                                   env={**os.environ, "PYTHONIOENCODING": "utf-8", "GITHUB_STEP_SUMMARY": str(self.resume)}, timeout=30)
            self.assertEqual(essai.returncode, 0, essai.stderr)
            self.doute(essai.stdout, "NON VÉRIFIÉ")

    def test_les_signes_que_le_journal_reserve(self) -> None:
        ecrit = io.StringIO()
        with unittest.mock.patch.dict(os.environ), contextlib.redirect_stdout(ecrit):
            os.environ.pop("GITHUB_STEP_SUMMARY", None)
            C.annoncer("warning", "a : b, c", "50 %\nfin", [])
        self.assertEqual(ecrit.getvalue(), "::warning title=a %3A b%2C c::50 %25%0Afin\n")


class Choix(unittest.TestCase):
    def test_d_une_mise_en_ligne_a_l_autre_les_pages_changent(self) -> None:
        with tempfile.TemporaryDirectory() as dossier:
            construit = construire(Path(dossier))
            choix = [C.pages(construit, n) for n in range(1, 13)]
            for avant, apres in zip(choix, choix[1:]):
                self.assertFalse(set(avant) & set(apres))
            self.assertEqual({p for pages in choix for p in pages}, {p.relative_to(construit).as_posix() for p in construit.rglob("*.html")})

    def test_les_adresses_les_langues_et_les_noms_sont_ceux_du_site(self) -> None:
        _spec = importlib.util.spec_from_file_location("build_site_servi", SITE / "build_site.py")
        B = importlib.util.module_from_spec(_spec)
        _spec.loader.exec_module(B)
        self.assertEqual((C.SITE, C.APPLICATION), (B.ORIGINE_SITE, B.ORIGINE_APP))
        langues = json.loads((SITE / "content" / "langues.json").read_text(encoding="utf-8"))["publiees"]
        self.assertEqual(sorted(C.LANGUES), sorted(langues))
        routes = json.loads((SITE / "content" / "pages.json").read_text(encoding="utf-8"))["pages"]
        for route in (*(f"/{langue}/" for langue in langues), *routes, B.ROUTE_DESINSCRIPTION):
            self.assertEqual(C.adresse(B.output_file(Path(), route).as_posix()), route)


if __name__ == "__main__":
    unittest.main()
