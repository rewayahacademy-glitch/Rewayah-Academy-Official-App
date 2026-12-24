"""La mise en forme ecrite dans chaque page (feuille.py, 23/12/2026) : elle garde tout ce qui peut jouer, et rien de trop.

Le controle complet se fait dans un navigateur, sur toutes les pages : aucune regle ecartee ne vise quoi que ce soit, page apres
page et bouton apres bouton, et chaque element a la meme mise en forme qu'avec la feuille entiere (docs/current/
SITE-AMELIORATION-2026-12-23/05-ETRE-TROUVE.md). Ici, les regles du tri, une par une, puis le vrai site."""
import os
import re
import sys
import tempfile
import unittest
import unittest.mock
import zlib
from contextlib import redirect_stdout
from io import StringIO
from pathlib import Path

SITE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SITE))
import build_site  # noqa: E402

F = build_site.feuille_mod
LIEN = '<link rel="stylesheet" href="/fr/assets/site.css">'


def page(corps: str = "", racine: str = 'lang="fr"', tete: str = "") -> str:
    return f"<!doctype html><html {racine}><head>{tete}{LIEN}</head><body>{corps}</body></html>"


def feuille(css: str, corps: str = "", racine: str = 'lang="fr"', scripts: dict[str, str] | None = None) -> str:
    """La feuille ecrite dans une page d'essai ; `scripts` : les fichiers que la page charge."""
    tete = "".join(f'<script src="/fr/assets/{nom}" defer></script>' for nom in scripts or {})
    rendu = F.poser(page(corps, racine, tete), css, lambda src: (scripts or {}).get(src.rsplit("/", 1)[-1], ""))
    return re.search(r"<style>(.*?)</style>", rendu, re.S).group(1)


class CeQuiReste(unittest.TestCase):
    def test_une_regle_reste_si_la_page_a_de_quoi_la_porter(self) -> None:
        css = ".carte { color: red; } .absente { color: blue; } #menu { top: 0; } table td { padding: 1px; } p, .absente { margin: 0; }"
        self.assertEqual(feuille(css, '<p class="carte" id="menu">x</p>'), ".carte{color:red}#menu{top:0}p{margin:0}")

    def test_ce_qui_attend_un_geste_reste(self) -> None:
        css = (".cta:hover { color: red; } a:focus-visible { outline: 1px solid; } details[open] p { top: 0; } "
               "p::before { content: 'x'; } p:not(.absente) { left: 0; } input:checked ~ p { right: 0; }")
        gardee = feuille(css, '<a class="cta" href="#">a</a><details><p>x</p></details><input>')
        for morceau in (".cta:hover", "a:focus-visible", "details[open] p", "p::before", "p:not(.absente)", "input:checked ~ p"):
            self.assertIn(morceau, gardee)

    def test_un_nom_pose_par_un_script_reste_meme_compose(self) -> None:
        css = (".est-visible { top: 0; } .etat--ok { top: 1px; } .oublie { top: 2px; } [data-court] p { top: 3px; } "
               "p[data-pays=\"FR\"] { top: 4px; } video { top: 5px; }")
        js = {"a.js": "x.classList.add('est-visible'); y.className = 'etat--' + nom; z.dataset.court = ''; "
                      "p.setAttribute('data-pays', v); document.createElement('video')"}
        gardee = feuille(css, "<p>x</p>", scripts=js)
        for morceau in (".est-visible", ".etat--ok", "[data-court] p", 'p[data-pays="FR"]', "video"):
            self.assertIn(morceau, gardee)
        self.assertNotIn("oublie", gardee)
        # Un script ecrit dans la page compte autant qu'un fichier ; des donnees ne sont pas un script.
        self.assertIn(".oublie", feuille(css, "<script>x.classList.add('oublie')</script>"))
        self.assertNotIn(".oublie", feuille(css, '<script type="application/json">{"a": "oublie"}</script>'))

    def test_une_liste_de_choix_reste_des_qu_un_seul_peut_jouer(self) -> None:
        css = ":is(.absente, .carte) { top: 0; } :where(.absente, .manque) { top: 1px; } p:has(.absente) { top: 2px; } p:has(> b) { top: 3px; }"
        gardee = feuille(css, '<p class="carte"><b>x</b></p>')
        self.assertIn(":is(.absente, .carte)", gardee)
        self.assertNotIn(":where", gardee)
        self.assertIn("p:has(> b)", gardee)
        self.assertNotIn("p:has(.absente)", gardee)

    def test_la_langue_et_l_ambiance_d_une_page_ne_changent_pas_en_route(self) -> None:
        css = 'html[lang="ar"] p { top: 0; } :root[data-teinte="jour"] { left: 0; } [dir="rtl"] p { right: 0; } [lang="ar"] { bottom: 0; }'
        francais = feuille(css, "<p>x</p>", 'lang="fr" dir="ltr"')
        self.assertEqual(francais, "")
        arabe = feuille(css, "<p>x</p>", 'lang="ar" dir="rtl" data-teinte="jour"')
        for morceau in ('html[lang="ar"] p', ':root[data-teinte="jour"]', '[dir="rtl"] p', '[lang="ar"]'):
            self.assertIn(morceau, arabe)
        self.assertIn('[lang="ar"]', feuille(css, '<p lang="ar">x</p>'))   # un mot arabe dans une page francaise

    def test_les_conditions_d_ecran_gardent_leur_ordre_et_disparaissent_vides(self) -> None:
        css = ("p { top: 0; } @media (min-width: 600px) { p { top: 1px; } .absente { top: 2px; } @supports (display: grid) { p { top: 3px; } } } "
               "@media print { .absente { top: 4px; } } p { top: 5px; }")
        self.assertEqual(feuille(css, "<p>x</p>"),
                         "p{top:0}@media (min-width: 600px){p{top:1px}@supports (display: grid){p{top:3px}}}p{top:5px}")

    def test_polices_animations_et_variables_suivent_les_regles_qui_les_nomment(self) -> None:
        css = ("@font-face { font-family: 'Titres'; src: url('../assets/t.woff2') format('woff2'); } @font-face { font-family: 'Perdue'; src: url(p.woff2); } "
               ":root { --a: var(--b); --b: 'Titres'; --morte: 'Perdue'; --script: 1; --page: 2; } "
               "@keyframes monte { from { top: 0; } } @keyframes perdue { from { top: 0; } } "
               "p { font-family: var(--a); animation: monte 1s; }")
        gardee = feuille(css, '<p style="top: var(--page)">x</p><script>e.style.getPropertyValue("--script")</script>')
        for morceau in ("@font-face{font-family:'Titres';src:url(/fr/assets/t.woff2) format('woff2')}", "--a:var(--b)", "--b:'Titres'", "--script:1", "--page:2",
                        "@keyframes monte"):
            self.assertIn(morceau, gardee)
        for morceau in ("Perdue", "--morte", "perdue"):
            self.assertNotIn(morceau, gardee)

    def test_une_chaine_ou_une_image_dans_la_feuille_ne_la_casse_pas(self) -> None:
        css = """p::after { content: "} ; { /* */ ,"; background: url("data:image/svg+xml;utf8,<svg fill='%23FFF'>{;}</svg>"); } p { color: red; }"""
        gardee = feuille(css + " /* l'apostrophe d'un commentaire } */ p { top: 0; }", "<p>x</p>")
        self.assertIn('content:"} ; { /* */ ,"', gardee)
        self.assertIn("url(\"data:image/svg+xml;utf8,<svg fill='%23FFF'>{;}<\\/svg>\")", gardee)
        self.assertTrue(gardee.endswith("p{color:red}p{top:0}"))

    def test_une_feuille_mal_fermee_arrete_la_construction(self) -> None:
        with self.assertRaises(ValueError):
            feuille("p { color: red;", "<p>x</p>")

    def test_une_page_sans_feuille_ne_change_pas(self) -> None:
        self.assertEqual(F.poser("<html><body>x</body></html>", "p { top: 0; }", lambda src: ""), "<html><body>x</body></html>")


class LeVraiSite(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.dossier = tempfile.TemporaryDirectory()
        cls.sortie = Path(cls.dossier.name)
        # D'autres fichiers de tests restreignent la construction au francais, pour tout le processus : ici, les cinq langues.
        with redirect_stdout(StringIO()), unittest.mock.patch.dict(os.environ, {"RA_LANGUES": ""}):
            build_site.build(cls.sortie, "https://rewayahacademy.com", True)
        cls.pages = {f.relative_to(cls.sortie): f.read_text(encoding="utf-8") for f in cls.sortie.rglob("*.html")}
        cls.css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")

    @classmethod
    def tearDownClass(cls) -> None:
        cls.dossier.cleanup()

    def test_chaque_page_s_affiche_sans_attendre_un_autre_fichier(self) -> None:
        for nom, source in self.pages.items():
            if nom.name == "verifier.html":   # sa mise en forme est deja dans la page
                continue
            with self.subTest(page=str(nom)):
                if nom.name == "404.html":   # sa langue change une fois ouverte : elle garde la feuille entiere
                    self.assertIn(LIEN, source)
                    continue
                self.assertNotIn('rel="stylesheet"', source)
                self.assertEqual(source.count("<style>"), 1)
                self.assertLess(len(zlib.compress(source.encode("utf-8"), 9)), 48 * 1024)   # la feuille seule en pesait 59

    def test_aucune_classe_de_la_page_ne_perd_sa_mise_en_forme(self) -> None:
        # Une lecture simple, independante du tri : toute classe de la page nommee par site.css est nommee par sa feuille.
        sans_commentaires = re.sub(r"/\*.*?\*/", "", self.css, flags=re.S)
        connues = set(re.findall(r"\.([A-Za-z_][\w-]*)", re.sub(r"\{[^{}]*\}", "{}", sans_commentaires)))
        for nom, source in self.pages.items():
            if "<style>" not in source or nom.name == "verifier.html":
                continue
            regles = re.search(r"<style>(.*?)</style>", source, re.S).group(1)
            nommees = set(re.findall(r"\.([A-Za-z_][\w-]*)", regles))
            classes = {c for valeur in re.findall(r' class="([^"]*)"', source) for c in valeur.split()}
            with self.subTest(page=str(nom)):
                # Une classe que seule une regle d'une autre langue ou d'une autre page nomme n'a rien a perdre ici.
                perdues = {c for c in (classes & connues) - nommees
                           if re.search(rf"(?:^|[,}}\s])\.{re.escape(c)}(?:\s*[,{{:]|\s*::)", sans_commentaires)}
                self.assertEqual(perdues, set())


if __name__ == "__main__":
    unittest.main()
