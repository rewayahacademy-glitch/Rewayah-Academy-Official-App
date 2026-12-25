"""Le site au telephone (directeur, 24/12/2026) : des entrees qu'on voit, et un defilement que rien ne retient.

Les chiffres (images sautees, part de chaque entree reellement vue) se mesurent dans un navigateur :
docs/current/SITE-AMELIORATION-2026-12-23/15-TELEPHONE-ET-ECRANS.md. Ici, ce qui les ferait revenir en arriere."""
from __future__ import annotations

import importlib.util
import json
import re
import subprocess
import sys
import unittest
from pathlib import Path

SITE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SITE))
_spec = importlib.util.spec_from_file_location("build_site_telephone", SITE / "build_site.py")
B = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(B)

JS = (SITE / "styles" / "motion.js").read_text(encoding="utf-8")
CSS = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
TELEPHONE = CSS.split("/* === Au telephone", 1)[1]


def fonction(nom: str, arguments: str | None = None) -> str:
    """Le corps d'une fonction de premier niveau du script."""
    return JS.split(f"  function {nom}(" + ("" if arguments is None else f"{arguments})"), 1)[1].split("\n  }\n", 1)[0]


class Defilement(unittest.TestCase):
    def test_la_page_n_est_ecoutee_pendant_qu_elle_defile_qu_a_l_ordinateur(self) -> None:
        # Ecouter suffisait : 93 images sautees et 249 en retard sur 1 137, contre 0 et 11 sans ecoute (24/12/2026).
        self.assertEqual(JS.count("addEventListener('scroll'"), 1)
        ecouter = fonction("ecouter")
        self.assertIn("ecoute = large.matches;", ecouter)
        self.assertIn("if (ecoute) window.addEventListener('scroll', auDefilement", ecouter)
        self.assertIn("else window.removeEventListener('scroll', auDefilement);", ecouter)

    def test_la_barre_d_adresse_ne_fait_pas_remesurer_la_page(self) -> None:
        # Elle se cache et revient a chaque changement de sens : jusqu'a 440 ms de blocage a chaque fois.
        self.assertIn("if (!large.matches && racine.clientWidth === voyage.largeur) return;", fonction("preparerVoyage"))
        for ecoute in re.findall(r"addEventListener\('resize', function \(\) \{(.*?)\n?\s*\}, \{ passive", JS, re.S):
            self.assertRegex(ecoute, r"(large\.matches|if \(ecoute\))")

    def test_au_telephone_la_mesure_se_fait_par_morceaux(self) -> None:
        corps = fonction("voyageAuPouce")
        self.assertIn("performance.now() + 6", corps)
        self.assertIn("zones.lire(12)", corps)
        self.assertNotIn("getPointAtLength", corps)

    def test_aucun_fond_fixe_ne_se_repeint_en_defilant(self) -> None:
        self.assertNotRegex(re.sub(r"/\*.*?\*/", "", CSS, flags=re.S), r"background-attachment\s*:\s*fixed|\bfixed\s*;\s*background")

    def test_le_decor_suit_le_pouce_par_des_animations_du_navigateur(self) -> None:
        for regle in (".voyage-natif .fil__defile", ".voyage-natif .fil__pointe", ".voyage-natif .voyage__eclat", ".voyage-natif .voyage__lumiere"):
            corps = TELEPHONE.split(regle + " {", 1)[1].split("}", 1)[0]
            self.assertIn("animation-timeline: scroll(root block)", corps, regle)
            self.assertIn("animation-range:", corps, regle)
        # Un navigateur qui ne sait pas le faire garde le fil entier, immobile : la classe n'est posee que s'il sait, et si le
        # mouvement est accepte.
        self.assertIn("if (natif && !reduit.matches) { ecrireAnimations(); racine.classList.add('voyage-natif'); }", JS)


class Entrees(unittest.TestCase):
    def test_les_gestes_n_existent_qu_au_telephone_et_si_le_mouvement_est_accepte(self) -> None:
        bloc = TELEPHONE.split("@media (max-width: 839px) and (prefers-reduced-motion: no-preference) {", 1)[1].split("\n}\n", 1)[0]
        self.assertEqual(len(re.findall(r"\.gestes ", bloc)), len(re.findall(r"\.gestes ", CSS)), "une regle des gestes sort de son bloc")
        self.assertIn("if (gestes || large.matches || reduit.matches || !('IntersectionObserver' in window)) return;", JS)

    def test_la_duree_reste_sous_le_plafond(self) -> None:
        # Contrat du mouvement : 400 ms au plus par geste, 35 ms entre deux.
        bloc = TELEPHONE.split("/* 2. Le decor. */", 1)[0]
        for ms in re.findall(r"(\d+)ms", re.sub(r"/\*.*?\*/", "", bloc, flags=re.S)):
            self.assertLessEqual(int(ms), 400)
        self.assertIn("var(--mv-plafond)", bloc)

    def test_jamais_un_texte_cache(self) -> None:
        # Le script echoue : la page redevient celle sans script. Il ne part pas : la tete de page retire la classe elle-meme.
        self.assertRegex(JS, r"\} catch \(e\) \{[^}]*racine\.classList\.remove\('js', 'gestes'\);")
        # Ce qui est a l'ecran depuis un instant se montre de toute facon ; ce qui est au-dessus est deja a sa place.
        gestes = JS.split("function preparerGestes(retour)", 1)[1].split("function finirGeste", 1)[0]
        self.assertRegex(gestes, r"var repos = observer\('0px', function \(el\) \{ setTimeout\(function \(\) \{ ouvrir\(el, 0\); \}, 450\); \}\);")
        self.assertIn("e.boundingClientRect.bottom < 0", gestes)
        # A l'impression, tout est la.
        impression = next(l for l in CSS.splitlines() if "[data-geste]" in l and "!important" in l)
        self.assertIn("opacity: 1 !important", impression)

    def test_un_texte_qui_attend_reste_a_sa_vraie_place(self) -> None:
        # Decale de 36 px en attendant, le dernier texte d'un bloc qui rogne ses bords en sortait : le navigateur ne le voyait jamais
        # entrer. « Calcule sur 13 seances » manquait ainsi a la page Tarifs, sur une tablette tenue debout (24/12/2026).
        bloc = TELEPHONE.split("/* 2. Le decor. */", 1)[0]
        attente = bloc.split('.gestes [data-geste]:not([data-vu], [data-coupe], [data-geste="porte"]) {', 1)[1].split("}", 1)[0]
        self.assertEqual(attente.strip(), "opacity: 0;")
        # Le decalage se joue a l'entree, et la rend visible des l'instant ou elle commence.
        self.assertIn("@keyframes geste-monte { from { opacity: 0; transform: translateY(36px); } }", bloc)
        self.assertRegex(bloc, r'\[data-vu\]:not\(\[data-coupe\], \[data-geste="porte"\]\) \{ animation: geste-monte [^;{}]* backwards; \}')

    def test_une_image_est_demandee_avant_que_sa_porte_ne_s_ouvre(self) -> None:
        # Une porte fermee (clip-path) cache son image au navigateur, qui ne la demandait qu'a l'ouverture : le cadre s'ouvrait vide.
        gestes = JS.split("function preparerGestes(retour)", 1)[1].split("function finirGeste", 1)[0]
        self.assertIn("img.loading = 'eager';", gestes)
        self.assertRegex(gestes, r"observer\('0px 0px 1\d\d% 0px', preparer\)")

    def test_une_porte_ne_s_ouvre_jamais_sur_une_image_absente(self) -> None:
        # Reseau lent : l'arret du pouce ouvrait la porte au bout de 450 ms, image arrivee ou non (relecture de #1119). Le vrai code
        # du script, avec une horloge simulee : l'image arrive a 1 800 ms, ne vient pas (coupure a 300 ms), ou traine sans fin.
        gestes = JS.split("function preparerGestes(retour)", 1)[1].split("function finirGeste", 1)[0]
        code = "var pretes = " + gestes.split("var pretes = ", 1)[1].split("    // Un texte part quand", 1)[0]
        self.assertEqual(re.findall(r"[^.\w]montrer\(el, \w+\)", code.replace("return montrer(el, rang);", "", 1)), [" montrer(el, rang)"], "un seul chemin ouvre une porte")
        self.assertNotIn("montrer(el, 0)", gestes)
        essai = """
          var t = 0, file = [], ouvertes = {};
          var setTimeout = function (f, ms) { file.push([t + ms, f]); };
          var bloc = function (nom, geste, decode) { return { nom: nom, getAttribute: function () { return geste; }, querySelectorAll: function () { return decode ? [{ decode: decode }] : []; } }; };
          var montrer = function (el) { if (!(el.nom in ouvertes)) ouvertes[el.nom] = t; };
          %s
          ouvrir(bloc('titre', 'lignes'), 0);
          ouvrir(bloc('lente', 'porte', function () { return new Promise(function (ok) { setTimeout(ok, 1800); }); }), 0);
          ouvrir(bloc('coupee', 'porte', function () { return new Promise(function (ok, non) { setTimeout(non, 300); }); }), 0);
          ouvrir(bloc('sans fin', 'porte', function () { return new Promise(function () {}); }), 0);
          (async function () {
            while (file.length) { file.sort(function (a, b) { return a[0] - b[0]; }); var p = file.shift(); t = p[0]; p[1](); for (var i = 0; i < 20; i++) await null; }
            console.log(JSON.stringify(ouvertes));
          })();
        """ % code
        try:
            sortie = subprocess.run(["node", "-e", essai], capture_output=True, text=True, timeout=30, check=True).stdout
        except FileNotFoundError:
            self.skipTest("node absent")
        self.assertEqual(json.loads(sortie), {"titre": 0, "lente": 1800, "coupee": 300, "sans fin": 4000})

    def test_un_telephone_tourne_puis_redresse_garde_ses_entrees(self) -> None:
        # Couche au-dela de 840 px, la page prend les entrees de l'ordinateur ; redressee, elle reprend les siennes, sauf pour ce
        # qui est a l'ecran ou au-dessus, deja vu (relecture de #1119).
        for ecran in ("large", "reduit"):
            self.assertRegex(JS, rf"if \({ecran}\.matches\) (\{{ )?quitterGestes\(\);[^\n]* else (\{{ )?preparerGestes\(true\);")
        self.assertIn("if (retour && el.getBoundingClientRect().top < h) return;", fonction("preparerGestes", "retour"))

    def test_ce_qui_n_avait_aucune_entree_en_a_une(self) -> None:
        sans = re.search(r"var SANS_ENTREE = '([^']+)';", JS).group(1)
        for bloc in (".porte__phrase", ".porte__halqa", ".chapitre__image-mobile", ".chapitre__texte"):
            self.assertIn(bloc, sans)


class ScriptsLegers(unittest.TestCase):
    def test_les_commentaires_restent_dans_le_depot(self) -> None:
        source = "/* Un\n   deux */\nvar a = 'http://x'; // garde\n// parti\n\n  /* seul */\n  var b = a; /* garde */\n"
        self.assertEqual(B.alleger_script(source), "var a = 'http://x'; // garde\n  var b = a; /* garde */\n")
        for faux in ("/* a */ var b = 1;", "/* jamais ferme\nvar c;"):
            with self.assertRaises(ValueError):
                B.alleger_script(faux)

    def test_aucune_ligne_de_code_n_est_perdue(self) -> None:
        for script in sorted((SITE / "styles").glob("*.js")):
            if script.name in B.SCRIPTS_SOUS_LICENCE:
                continue
            with self.subTest(script=script.name):
                source = script.read_text(encoding="utf-8")
                publie = B.alleger_script(source)
                nu = re.sub(r"^\s*/\*.*?\*/[ \t]*$", "", source, flags=re.S | re.M)
                attendu = [l for l in nu.splitlines() if l.strip() and not l.strip().startswith("//")]
                self.assertEqual(publie.splitlines(), attendu)


if __name__ == "__main__":
    unittest.main()
