"""La page publique « Verifier un document » : une page legere par langue, les six reponses du serveur et deux pannes, chacune
avec sa phrase et quoi faire ; rien de personnel ne passe par du HTML ; le lien est au pied de page du site."""
import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
import unittest.mock
from datetime import date
from pathlib import Path

import balises

SITE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SITE))


def _module(nom):
    spec = importlib.util.spec_from_file_location(nom, SITE / f"{nom}.py")
    m = importlib.util.module_from_spec(spec)
    sys.modules[nom] = m
    spec.loader.exec_module(m)
    return m


verifier = _module("page_verifier")
build_site = _module("build_site")

ETATS_SERVEUR = {"authentique", "annule", "remplace", "expire", "inconnu", "altere"}
CLE = "sb_publishable_cle_de_test_0123456789"
ENV = {"SUPABASE_URL": "https://base-de-test.supabase.co", "SUPABASE_PUBLISHABLE_KEY": CLE}


def _reglages(page: str) -> dict:
    return json.loads(balises.contenus(page, "script", id="reglages")[0])


class TextesTest(unittest.TestCase):
    def test_chaque_langue_a_tous_les_mots(self):
        modele = verifier.TEXTES["fr"]
        for langue, t in verifier.TEXTES.items():
            self.assertEqual(set(t), set(modele), langue)
            for groupe in ("etats", "lignes", "types", "sortes", "scan", "etats_contrat"):
                self.assertEqual(set(t[groupe]), set(modele[groupe]), f"{langue} {groupe}")
            self.assertLessEqual(set(modele["roles"]), set(t["roles"]), langue)

    def test_les_six_reponses_et_les_deux_pannes_disent_quoi_faire(self):
        for langue, t in verifier.TEXTES.items():
            self.assertEqual(set(t["etats"]), ETATS_SERVEUR | {"trop", "panne"}, langue)
            self.assertEqual(set(verifier.TONS), set(t["etats"]))
            titres = [titre for titre, _ in t["etats"].values()]
            self.assertEqual(len(set(titres)), len(titres), f"{langue} : deux reponses ont le meme titre")
            for etat, (titre, phrase) in t["etats"].items():
                self.assertGreater(len(phrase), 40, f"{langue} {etat}")
                self.assertNotIn("\u2014", titre + phrase)
        # Une panne ne met jamais le document en cause.
        self.assertIn("ne dit rien du document", verifier.TEXTES["fr"]["etats"]["panne"][1])
        self.assertNotEqual(verifier.TONS["panne"], "non")

    def test_les_types_sont_ceux_du_registre(self):
        migration = next((SITE.parent / "supabase" / "migrations").glob("*_documents_verifiables.sql")).read_text(encoding="utf-8")
        bloc = re.search(r"CHECK \(type IN \((.*?)\)\)", migration, re.S).group(1)
        # Un type ajoute plus tard par une migration (les contrats, 22/12/2026) a aussi son nom.
        contrats = next((SITE.parent / "supabase" / "migrations").glob("20261225100000_contrats.sql")).read_text(encoding="utf-8")
        ajoutes = set(re.findall(r"'documents_emis_type_check', '\(type = ''(\w+)''", contrats))
        self.assertTrue(ajoutes)
        self.assertEqual(set(re.findall(r"'(\w+)'", bloc)) | ajoutes, set(verifier.TEXTES["fr"]["types"]))
        espaces = re.search(r"CHECK \(espace IN \((.*?)\)\)", migration, re.S).group(1)
        self.assertLessEqual(set(re.findall(r"'(\w+)'", espaces)), set(verifier.TEXTES["fr"]["roles"]))


class PageTest(unittest.TestCase):
    def setUp(self):
        self.source = verifier.source_verification({"url": "https://b.supabase.co/rest/v1/rpc/avis_publics", "cle": CLE})
        self.pages = {l: verifier.page(l, list(verifier.TEXTES), self.source, "/fr/assets") for l in verifier.TEXTES}

    def test_elle_appelle_la_seule_porte_publique(self):
        r = _reglages(self.pages["fr"])
        self.assertEqual(r["url"], "https://b.supabase.co/rest/v1/rpc/verifier_document")
        self.assertEqual(r["entetes"]["apikey"], CLE)
        self.assertIsNone(verifier.source_verification(None))
        sans = verifier.page("fr", ["fr"], None, "/fr/assets")
        self.assertEqual(_reglages(sans)["url"], "")
        self.assertNotIn("apikey", sans)

    def test_elle_ne_charge_rien_d_inutile(self):
        for langue, page in self.pages.items():
            # Le lecteur de code carre (40 Ko) n'arrive qu'a l'appui sur « Scanner ».
            self.assertLess(len(page.encode()), 24_000, langue)
            self.assertEqual(_reglages(page)["lecteur"], "/fr/assets/lecteur-qr.js")
            self.assertNotIn('rel="stylesheet"', page)
            self.assertEqual([a["src"] for a, _ in balises.elements(page, "script") if "src" in a], [])
            self.assertEqual(len(re.findall(r"<img", page)), 1, "le logo seul")
            self.assertIn('content="noindex,follow"', page)
            # Le code ne part pas a un autre site par l'adresse de provenance.
            self.assertIn('name="referrer" content="no-referrer"', page)

    def test_le_sens_de_lecture_et_les_autres_langues(self):
        self.assertIn('<html lang="ar" dir="rtl">', self.pages["ar"])
        self.assertIn("logo-horizontal-rtl.svg", self.pages["ar"])
        self.assertIn('<html lang="fr" dir="ltr">', self.pages["fr"])
        for langue, page in self.pages.items():
            liens = re.findall(r'href="(/\w\w/verifier\.html)" hreflang', page)
            self.assertEqual(liens, [verifier.adresse(l) for l in verifier.TEXTES])
            self.assertEqual(page.count('aria-current="page"'), 1)

    def test_les_couleurs_passent_4_5_pour_un(self):
        def lum(h):
            c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
            c = [x / 12.92 if x <= .03928 else ((x + .055) / 1.055) ** 2.4 for x in c]
            return .2126 * c[0] + .7152 * c[1] + .0722 * c[2]
        v = dict(re.findall(r"--([\w-]+):(#[0-9A-Fa-f]{6})", verifier.STYLE))
        blanc = "#ffffff"
        for encre, fond in ((v["encre"], v["toile"]), (v["douce"], blanc), (v["douce"], v["toile"]), (v["lien"], blanc),
                            (v["lien"], v["toile"]), (blanc, v["violet"]), (v["oui-encre"], v["oui"]),
                            (v["attention-encre"], v["attention"]), (v["non-encre"], v["non"]), (v["non-encre"], v["toile"])):
            a, b = sorted((lum(encre), lum(fond)), reverse=True)
            self.assertGreaterEqual((a + .05) / (b + .05), 4.5, (encre, fond))

    def test_rien_du_serveur_ne_devient_du_html(self):
        # Le seul innerHTML pose un signe de la page, choisi par le ton.
        self.assertEqual(verifier.SCRIPT.count("innerHTML"), 1)
        self.assertIn("innerHTML=R.signes[ton]", verifier.SCRIPT)
        self.assertNotIn("insertAdjacentHTML", verifier.SCRIPT)

    def test_le_code_se_lit_comme_au_serveur(self):
        essai = ("var lire=%s;console.log(JSON.stringify([lire('oi1l-abcd 2345'),lire(' 7k2m-9qxr-4tbd '),lire(null)]))"
                 % re.search(r"function lire\(s\)\{.*?\}\n", verifier.SCRIPT, re.S).group(0).strip())
        try:
            sortie = subprocess.run(["node", "-e", essai], capture_output=True, text=True, timeout=30, check=True).stdout
        except FileNotFoundError:
            self.skipTest("node absent")
        self.assertEqual(json.loads(sortie), ["0111ABCD2345", "7K2M9QXR4TBD", ""])


class ConstructionTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.dossier = tempfile.TemporaryDirectory()
        cls.sortie = Path(cls.dossier.name)
        tarifs, _ = build_site.tarifs_mod.charger_tarifs(env={})
        avis, _ = build_site.avis_mod.charger_avis(env={})
        with unittest.mock.patch.dict(os.environ, {"RA_LANGUES": ""}):   # d'autres tests restreignent la construction au francais
            build_site.build(cls.sortie, "https://rewayahacademy.com", True, tarifs=tarifs, avis=avis, env=ENV, today=date(2026, 12, 22))

    @classmethod
    def tearDownClass(cls):
        cls.dossier.cleanup()

    def test_une_page_par_langue_en_ligne(self):
        langues = [l for l in build_site.langues_mod.NOMS if (self.sortie / l / "index.html").exists()]
        self.assertIn("ar", langues)
        for langue in langues:
            page = (self.sortie / langue / "verifier.html").read_text(encoding="utf-8")
            self.assertEqual(_reglages(page)["url"], "https://base-de-test.supabase.co/rest/v1/rpc/verifier_document")

    def test_l_exemple_de_code_ne_se_coupe_jamais_en_fin_de_ligne(self):
        for langue in ("fr", "ar", "en", "es", "pt"):
            page = (self.sortie / langue / "verifier.html").read_text(encoding="utf-8")
            aide = re.search(r'<p class="aide" id="aide">(.*?)</p>', page, re.S).group(1)
            self.assertIn(f"<span>{verifier.EXEMPLE}</span>", aide, langue)
            self.assertIn(".aide span{white-space:nowrap}", page, langue)

    def test_le_lien_se_voit_dans_le_menu_le_pied_de_page_et_la_page_contact(self):
        for langue, mot in (("fr", "Vérifier un document"), ("en", "Verify a document"), ("ar", "التحقق من وثيقة"),
                            ("es", "Verificar un documento"), ("pt", "Verificar um documento")):
            accueil = (self.sortie / langue / "index.html").read_text(encoding="utf-8")
            menu = re.search(r'<details class="mobile-menu">.*?</details>', accueil, re.S).group(0)
            self.assertIn(f'<a href="/{langue}/verifier.html">{mot}</a>', menu, langue)
            identite = re.search(r'<div class="footer-identity">.*?</div>', accueil, re.S).group(0)
            self.assertIn(f'<a class="pied-verifier" href="/{langue}/verifier.html">{mot}</a>', identite, langue)
            contact = (self.sortie / langue / "contact.html").read_text(encoding="utf-8")
            self.assertIn(f'/{langue}/verifier.html', re.search(r'id="verification".*?</section>', contact, re.S).group(0), langue)

    def test_la_camera_n_est_permise_que_sur_cette_page(self):
        regles = json.loads((self.sortie / "vercel.json").read_text(encoding="utf-8"))["headers"]
        def politique(chemin):
            valeurs = [h["value"] for r in regles if "has" not in r
                       and re.fullmatch(r["source"].replace("(.*)", ".*"), chemin)
                       for h in r["headers"] if h["key"] == "Permissions-Policy"]
            self.assertEqual(len(valeurs), 1, chemin)
            return valeurs[0]
        for chemin in ("/fr/verifier.html", "/ar/verifier", "/pt/verifier.html"):
            self.assertIn("camera=(self)", politique(chemin))
        for chemin in ("/fr", "/fr/", "/fr/contact", "/en/verifier-autre", "/fr/assets/site.css"):
            self.assertIn("camera=()", politique(chemin))

    def test_un_code_carre_d_ailleurs_n_est_pas_des_notres(self):
        essai = ("%s%sconsole.log(JSON.stringify([duCode('https://rewayahacademy.com/fr/verifier.html?c=7K2M9QXR4TBD'),"
                 "duCode('https://rewayahacademy.com.pirate.example/fr/verifier.html?c=7K2M9QXR4TBD'),duCode('https://faux-rewayahacademy.com/fr/verifier?c=7K2M9QXR4TBD'),"
                 "duCode('7K2M-9QXR-4TBD'),duCode('bonjour')]))"
                 % (re.search(r"function lire\(s\)\{.*?\}\n", verifier.SCRIPT, re.S).group(0),
                    re.search(r"function duCode\(x\).*?\n .*?\n", verifier.SCRIPT, re.S).group(0)))
        try:
            sortie = subprocess.run(["node", "-e", essai], capture_output=True, text=True, timeout=30, check=True).stdout
        except FileNotFoundError:
            self.skipTest("node absent")
        self.assertEqual(json.loads(sortie), ["7K2M9QXR4TBD", "", "", "7K2M9QXR4TBD", ""])

    def test_hors_du_plan_du_site_et_l_adresse_courte_mene_a_la_page(self):
        self.assertNotIn("verifier", (self.sortie / "sitemap.xml").read_text(encoding="utf-8"))
        regles = json.loads((self.sortie / "vercel.json").read_text(encoding="utf-8"))["rewrites"]
        self.assertIn({"source": "/ar/verifier", "destination": "/ar/verifier.html"}, regles)


if __name__ == "__main__":
    unittest.main()
