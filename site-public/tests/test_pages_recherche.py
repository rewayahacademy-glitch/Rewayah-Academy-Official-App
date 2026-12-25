"""Les trois pages ecrites pour ce que les gens cherchent (pilote, 25/12/2026) : apprendre a l'age adulte, combien de temps pour lire le Coran,
et des cours expliques en poular. Elles donnent des durees, des ages et des heures : tout vient des reglages, ou s'y compare ici.

Un nombre ecrit en toutes lettres (« une heure et demie ») ne suit pas les reglages tout seul : ces essais tombent le jour ou il devient faux."""
from __future__ import annotations

import importlib.util
import json
import os
import re
import sys
import tempfile
import unittest
import unittest.mock
from pathlib import Path

import balises

SITE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SITE))
_spec = importlib.util.spec_from_file_location("build_site_recherche", SITE / "build_site.py")
B = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(B)

REGLAGES = (SITE.parent / "docs" / "current" / "pedagogie" / "REGLAGES.md").read_text(encoding="utf-8")
LANGUES = ("fr", "ar", "en", "es", "pt")
ADULTES, COMBIEN, POULAR = "/fr/adultes", "/fr/articles/combien-de-temps-pour-lire-le-coran", "/fr/poular"
PAGES = {l: json.loads((SITE / "content" / ("pages.json" if l == "fr" else f"pages.{l}.json")).read_text(encoding="utf-8"))["pages"] for l in LANGUES}


def textes(page: dict) -> list[str]:
    morceaux = [page["title"], page["description"], page["h1"], page["intro"]]
    for s in page["sections"]:
        morceaux += [s["title"], *s.get("paragraphs", []), *s.get("points", []), *(l["label"] for l in s.get("links", []))]
    return morceaux


class Nombres(unittest.TestCase):
    def test_les_semaines_de_chaque_etape_sont_celles_du_tableau_decide(self) -> None:
        partie = REGLAGES.split("### 1 bis.", 1)[1].split("\n## ", 1)[0]
        lignes = re.findall(r"^\| \d\. ([^|]+) \|((?: \d+ \(\d+\) \|){4})", partie, re.M)
        self.assertEqual([(e["nom"], e["prevues"]) for e in B.programme_mod.etapes()],
                         [(nom, [int(n) for n in re.findall(r"(\d+) \(", cases)]) for nom, cases in lignes])
        self.assertEqual(B.programme_mod.semaines_par_etape(18), [3, 6, 3, 3])
        # Une page nomme les etapes dans leur ordre : en francais, avec les mots du tableau.
        chemin = next(s for s in PAGES["fr"][ADULTES]["sections"] if s["id"] == "chemin")
        self.assertEqual(chemin["points"], [e["nom"] for e in B.programme_mod.etapes()])

    def test_une_repartition_fausse_est_refusee(self) -> None:
        with tempfile.TemporaryDirectory() as dossier:
            fichier = Path(dossier) / "programme.json"
            donnees = json.loads((SITE / "content" / "programme.json").read_text(encoding="utf-8"))
            donnees["etapes"][1]["prevues"][3] += 1
            fichier.write_text(json.dumps(donnees), encoding="utf-8")
            with self.assertRaises(B.programme_mod.ProgrammeInvalide):
                B.programme_mod.etapes(fichier)

    def test_ce_qui_est_ecrit_en_toutes_lettres_suit_les_reglages(self) -> None:
        en_lettres = {60: "une heure", 90: "une heure et demie", 120: "deux heures"}
        formules = B.tarifs_mod.formules_editoriales()
        enfant, adulte = (en_lettres[formules[cle]["duree_minutes"]] for cle in ("enfant", "adulte"))
        combien, adultes = ("\n".join(textes(PAGES["fr"][r])) for r in (COMBIEN, ADULTES))
        self.assertIn(f"{enfant} avant 18 ans, {adulte} ensuite", combien)
        self.assertIn(f"Une séance dure {adulte}, pause comprise.", adultes)
        # La révision à la maison (REGLAGES.md, partie 1).
        ligne = next(l for l in REGLAGES.splitlines() if l.startswith("| Révision à la maison par semaine"))
        self.assertIn("6-9 ans : 1 h ; 10-13 : 1 h 30 ; 14-17 : 2 h ; adultes : 2 h, en séances courtes (15 à 20 minutes par jour", ligne)
        self.assertIn("Comptez une heure par semaine de 6 à 9 ans, une heure et demie de 10 à 13 ans, deux heures ensuite.", combien)
        self.assertIn("quinze à vingt minutes par jour", adultes)
        par_semaine = B.programme_mod.seances_par_semaine() * formules["adulte"]["duree_minutes"] / 60 + 2
        self.assertEqual(par_semaine, 6.5)
        self.assertIn("environ six heures et demie par semaine", adultes)
        # Une seance par semaine au lieu de trois : le nombre de seances devient un nombre de semaines.
        self.assertGreater(int(B.programme_mod.valeurs()["seances_18"]) * 7 / 30.44, 10)

    def test_le_calcul_par_coeur_est_juste(self) -> None:
        pages, lignes, an = 604, 15, 365.25
        self.assertEqual(round(pages / an * 12), 20)                      # un an et huit mois
        self.assertAlmostEqual(pages * lignes / 10 / an, 2.5, delta=.05)  # deux ans et demi
        self.assertAlmostEqual(pages * lignes / 5 / an, 5, delta=.05)     # cinq ans
        self.assertIn("un an et huit mois. Dix lignes par jour : deux ans et demi. Cinq lignes : cinq ans.", "\n".join(textes(PAGES["fr"][COMBIEN])))

    def test_les_heures_de_cours_se_lisent_dans_chaque_langue(self) -> None:
        self.assertEqual([B.programme_mod.heures(15, 90, l) for l in LANGUES], ["67 h 30", "67.5", "67.5", "67,5", "67,5"])
        self.assertEqual([B.programme_mod.heures(24, 60, l) for l in LANGUES], ["72 h", "72", "72", "72", "72"])

    def test_les_memes_nombres_dans_les_cinq_langues(self) -> None:
        for route in (ADULTES, COMBIEN, POULAR):
            francais = PAGES["fr"][route]
            permis = set(re.findall(r"\d+", re.sub(r"\{\w+\}", "", " ".join(textes(francais)))))
            for l in LANGUES[1:]:
                page = PAGES[l][route]
                with self.subTest(langue=l, page=route):
                    self.assertEqual([s["id"] for s in page["sections"]], [s["id"] for s in francais["sections"]])
                    # Un reglage dit dans une section en francais l'est dans la meme section ailleurs.
                    for a, b in zip(francais["sections"], page["sections"]):
                        jetons = [set(re.findall(r"\{\w+\}", " ".join(s.get("paragraphs", []) + s.get("points", [])))) for s in (a, b)]
                        self.assertEqual(jetons[0], jetons[1], a["id"])
                    self.assertLessEqual(set(re.findall(r"\d+", re.sub(r"\{\w+\}", "", " ".join(textes(page))))), permis)


class PagesDuSite(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.dossier = tempfile.TemporaryDirectory()
        cls.sortie = Path(cls.dossier.name)
        cls.tarifs, _ = B.tarifs_mod.charger_tarifs(env={})
        avis, _ = B.avis_mod.charger_avis(env={})
        with unittest.mock.patch.dict(os.environ, {"RA_LANGUES": ""}):   # d'autres essais restreignent la construction au francais
            B.build(cls.sortie, "https://rewayahacademy.com", True, tarifs=cls.tarifs, avis=avis, env={})

    @classmethod
    def tearDownClass(cls) -> None:
        cls.dossier.cleanup()

    def page(self, langue: str, route: str) -> str:
        return (self.sortie / langue / f"{route[4:]}.html").read_text(encoding="utf-8")

    def texte(self, langue: str, route: str) -> str:
        corps = self.page(langue, route).split("<main", 1)[1].split("</main>", 1)[0]
        return re.sub(r"\s+", " ", balises.texte("<main" + corps).replace("\u2060", ""))

    def test_on_arrive_sur_les_trois_pages_par_un_lien_dans_chaque_langue(self) -> None:
        liens = {ADULTES: ("index", "cours", "poular"), COMBIEN: ("cours", "adultes", "articles"), POULAR: ("cours",)}
        plan = (self.sortie / "sitemap.xml").read_text(encoding="utf-8")
        for l in LANGUES:
            for route, depuis in liens.items():
                adresse = f"/{l}{route[3:]}"
                self.assertIn(f"<loc>https://rewayahacademy.com{adresse}</loc>", plan)
                for page in depuis:
                    with self.subTest(langue=l, depuis=page, vers=route):
                        corps = (self.sortie / l / f"{page}.html").read_text(encoding="utf-8").split("<main", 1)[1]
                        self.assertIn(f'href="{adresse}"', corps)

    def test_l_academie_signe_l_article_sans_se_donner_de_role(self) -> None:
        nom = {"ar": "أكاديمية الرواية"}
        for l in LANGUES:
            with self.subTest(langue=l):
                h = self.page(l, COMBIEN)
                signature = re.search(r'<p class="article-signature"[^>]*><span>(.*?)</span>|<p lang="ar" dir="rtl" class="article-signature"[^>]*><span>(.*?)</span>', h, re.S)
                contenu = next(g for g in signature.groups() if g)
                self.assertRegex(contenu, rf'^[^<]{{2,20}} <a href="/{l}/academie">{nom.get(l, "Rewayah.Academy")}</a>$')
                article = next(x for bloc in balises.contenus(h, "script", type="application/ld+json")
                               for x in json.loads(bloc).get("@graph", []) if x.get("@type") == "Article")
                self.assertEqual(article["author"]["@type"], "Organization")

    def test_un_article_signe_sans_role_est_celui_de_l_academie_et_de_personne_d_autre(self) -> None:
        for auteur in ({"nom": "Une personne", "href": "/fr/academie"}, {"nom": "Rewayah Academy", "role": "directeur", "href": "/fr/academie"}):
            pages = json.loads((SITE / "content" / "pages.json").read_text(encoding="utf-8"))
            pages["pages"][COMBIEN]["auteur"] = auteur
            with self.subTest(auteur=auteur), tempfile.TemporaryDirectory() as dossier:
                fichier = Path(dossier) / "pages.json"
                fichier.write_text(json.dumps(pages, ensure_ascii=False), encoding="utf-8")
                with unittest.mock.patch.object(B, "CONTENT", fichier), self.assertRaisesRegex(ValueError, "Article without its author"):
                    B.load_content()

    def test_la_page_des_adultes_ne_montre_que_le_prix_des_adultes(self) -> None:
        p = B.tarifs_mod.politique_affichee(self.tarifs)
        prix = {cle: B.tarifs_mod.fmt_montant(p[cle], p["devise"]).replace("\u00a0", " ") for cle in ("tarifEnfantMineur", "tarifAdulteMineur")}
        texte = self.texte("fr", ADULTES)
        self.assertIn(prix["tarifAdulteMineur"], texte)
        self.assertNotIn(prix["tarifEnfantMineur"], texte)
        self.assertIn(f"dans une classe de {p['classes']['ouvertureMinimum']} à {p['classes']['tailleAdulte']} personnes", texte)
        self.assertNotRegex(texte, r"[Ee]nfants et adolescents")

    def test_un_adulte_sait_avant_de_s_inscrire_que_sa_classe_peut_etre_mixte(self) -> None:
        # Pilote, 25/12/2026 : une femme doit le savoir avant de payer. L'application le dit avant l'envoi de la demande (« Classe mixte » pour une
        # classe ouverte, « peut être mixte » pour un horaire dont la classe n'est pas ouverte) ; le site aussi, avec le même mot.
        mots = {"fr": "peut être mixte, hommes et femmes : l’application vous le dit avant", "ar": "مختلطًا، رجالًا ونساءً",
                "en": "may be mixed, with men and women: the app tells you before", "es": "puede ser mixta, de hombres y mujeres: la aplicación se lo indica antes",
                "pt": "pode ser mista, com homens e mulheres: a aplicação indica-lho antes"}
        for l, phrase in mots.items():
            with self.subTest(langue=l):
                self.assertIn(phrase, self.texte(l, ADULTES))

    def test_la_photo_d_un_adulte_est_facultative_et_l_on_sait_qui_la_voit(self) -> None:
        # Le serveur ne l'exige que d'un enfant (private.moteur_prerequis), et la montre aussi au foyer (private.photo_visible_par).
        mots = {"fr": ("Vous pouvez en ajouter une, si vous le souhaitez.", "votre foyer et la direction la voient."),
                "ar": ("لكم أن تضيفوا صورة إن شئتم", "وأسرتكم وإدارة الأكاديمية."), "en": ("You can add one if you like.", "your household and the academy can see it."),
                "es": ("Puede añadir una si lo desea.", "su familia y la dirección."), "pt": ("Pode acrescentar uma, se quiser.", "pela sua família e pela direção.")}
        for l, phrases in mots.items():
            for phrase in phrases:
                with self.subTest(langue=l, phrase=phrase):
                    self.assertIn(phrase, self.texte(l, ADULTES))

    def test_la_photo_d_un_enfant_n_est_pas_facultative_et_la_page_confidentialite_le_dit(self) -> None:
        # Réglage `placement.photo_enfant_obligatoire`, allumé : l'application la demande avant l'envoi. La page la rangeait dans le facultatif.
        mots = {"fr": ("Pour un enfant : sa photo, demandée avant l'envoi de la demande de classe.", "et la photo d'un adulte."),
                "ar": ("عن الطفل: صورته، ويطلبها التطبيق قبل أن ترسلوا طلب الالتحاق بالفصل.", "وصورة الطالب إن كان من الكبار."),
                "en": ("For a child: a photo, which the app asks for before you send the class request.", "and, for an adult, a photo."),
                "es": ("De un menor: una foto, que la aplicación pide antes de enviar la solicitud de clase.", "en el caso de un adulto, la foto."),
                "pt": ("De um menor: uma fotografia, que a aplicação pede antes do envio do pedido de turma.", "no caso de um adulto, a fotografia.")}
        for l, phrases in mots.items():
            texte = self.texte(l, "/fr/legal/confidentialite").replace("’", "'")
            for phrase in phrases:
                with self.subTest(langue=l, phrase=phrase):
                    self.assertIn(phrase, texte)

    def test_un_prix_dit_toujours_en_quelle_monnaie_et_ce_qu_il_en_est_des_taxes(self) -> None:
        # « 55 $ » se lit en dollars canadiens au Canada : toute page qui montre un prix porte la phrase de la page Tarifs.
        phrase = B.tarifs_mod.phrase_monnaie(B.tarifs_mod.politique_affichee(self.tarifs))
        for l in LANGUES:
            attendue = phrase if l == "fr" else json.loads((SITE / "content" / f"ui.{l}.json").read_text(encoding="utf-8"))[phrase]
            avec_prix = set()
            for fichier in sorted((self.sortie / l).rglob("*.html")):
                route = "/fr/" + fichier.relative_to(self.sortie / l).as_posix().removesuffix(".html")
                texte = self.texte(l, route)
                if re.search(r"\d ?\$|\$ ?\d", texte):
                    avec_prix.add(route[4:])
                    with self.subTest(langue=l, page=route[4:]):
                        self.assertIn(attendue, texte)
            self.assertLessEqual({"index", "tarifs", "cours", "familles", "adultes"}, avec_prix)

    def test_la_page_en_poular_dit_des_cours_et_jamais_une_traduction(self) -> None:
        # Pilote, 25/12/2026 : « en disant clairement que ce sont des cours expliques en poular, pas une traduction du Coran ».
        mots = {"fr": "Des cours, pas une traduction du Coran.", "ar": "دروس، لا ترجمة للقرآن.", "en": "Classes, not a translation of the Quran.",
                "es": "Clases, no una traducción del Corán.", "pt": "Aulas, não uma tradução do Alcorão."}
        # Le mot a toucher est celui de l'application (`onboarding.langues.poular`, assets/i18n), recopie ici : un nom change la-bas n'arrete pas la
        # mise en ligne. En espagnol et en portugais l'application s'ouvre en francais, et l'image montre l'anglais : la page dit les deux.
        choix = {"fr": ("Poular (peul)",), "ar": ("البولار (الفولانية)",), "en": ("Pulaar (Fula)",), "es": ("Pulaar (Fula)", "Poular (peul)"), "pt": ("Pulaar (Fula)", "Poular (peul)")}
        for l in LANGUES:
            texte = self.texte(l, POULAR)
            with self.subTest(langue=l):
                self.assertIn(mots[l], texte)
                for mot in choix[l]:
                    self.assertGreaterEqual(texte.count(mot), 2, mot)   # dans la page, et sous le bouton de la fin

    def test_les_etapes_portent_leurs_semaines_dans_chaque_langue(self) -> None:
        unites = {"fr": "semaines", "ar": "أسابيع", "en": "weeks", "es": "semanas", "pt": "semanas"}
        for l in LANGUES:
            with self.subTest(langue=l):
                self.assertEqual(re.findall(r'<span class="parcours__semaines"><span>(\d+)</span>([^<]+)</span>', self.page(l, ADULTES)),
                                 [(str(n), " " + unites[l]) for n in (3, 6, 3, 3)])
                tableau = re.search(r'<table class="etapes-table".*?</table>', self.page(l, COMBIEN), re.S).group(0)
                lignes = [re.findall(r"<td[^>]*>([^<]+)</td>", r) for r in re.findall(r"<tr.*?</tr>", tableau, re.S)[1:]]
                self.assertEqual([x for x in lignes[:6]], [["8", "6", "5", "3"], ["14", "11", "9", "6"], ["8", "6", "5", "3"], ["7", "5", "5", "3"],
                                                           ["37", "28", "24", "15"], ["48", "36", "31", "20"]])

    def test_aucune_promesse(self) -> None:
        for route in (ADULTES, COMBIEN, POULAR):
            texte = self.texte("fr", route).lower()
            for mot in ("gratuit", "garanti", "certifié", "meilleur", "100 %", "devoirs", "palier", "—"):
                with self.subTest(page=route, mot=mot):
                    self.assertNotIn(mot, texte)
        self.assertIn("jamais une promesse", self.texte("fr", COMBIEN))
        self.assertIn("n’est pas une promesse", self.texte("fr", ADULTES))


if __name__ == "__main__":
    unittest.main()
