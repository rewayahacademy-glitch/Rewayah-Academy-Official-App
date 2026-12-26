"""SITE-CORRECTIFS (22/11/2026) : arabe de droite a gauche, referencement arabe, racine, avis repliables."""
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
SPEC = importlib.util.spec_from_file_location("langues", SITE / "langues.py")
L = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(L)
SPEC_B = importlib.util.spec_from_file_location("build_site_correctifs", SITE / "build_site.py")
B = importlib.util.module_from_spec(SPEC_B)
SPEC_B.loader.exec_module(B)
ORIGINE = "https://rewayahacademy.com"

_SORTIE: dict[str, Path] = {}


def sortie() -> Path:
    """Une seule construction complete (production, cinq langues) pour tous les tests de ce fichier."""
    if "dossier" not in _SORTIE:
        dossier = Path(tempfile.mkdtemp(prefix="site-correctifs-"))
        with unittest.mock.patch.dict(os.environ, {"RA_LANGUES": ""}):
            B.build(dossier, ORIGINE, True)
        _SORTIE["dossier"] = dossier
    return _SORTIE["dossier"]


def lire(chemin: str) -> str:
    return (sortie() / chemin).read_text(encoding="utf-8")


class RapportApresChaqueSeance(unittest.TestCase):
    def test_aucune_langue_ne_promet_un_rapport_de_fin_de_semaine(self) -> None:
        interdits = ("fin de semaine", "end of each week", "weekly report", "fin de semana", "informe semanal",
                     "fim de cada semana", "relatório semanal", "نهاية كل أسبوع", "آخر كلّ أسبوع")
        for fichier in sorted((SITE / "content").glob("*.json")) + [SITE / "build_site.py"]:
            texte = fichier.read_text(encoding="utf-8")
            for mot in interdits:
                self.assertNotIn(mot, texte, f"{fichier.name} : « {mot} »")


class ArabeDeDroiteAGauche(unittest.TestCase):
    def test_titres_descriptions_signature_et_cartes_des_articles_arabes_sont_rtl(self) -> None:
        liste = lire("ar/articles.html")
        for classe in ("article-carte__texte", "article-carte__meta", "articles__tete"):
            self.assertRegex(liste, rf'<(?:div|p) lang="ar" dir="rtl" class="{classe}"', classe)
        article = lire("ar/articles/enfant-fatigue-assiduite.html")
        for classe in ("entete-page__texte", "article-signature"):
            self.assertRegex(article, rf'<(?:div|p) lang="ar" dir="rtl" class="{classe}', classe)

    def test_les_langues_de_gauche_a_droite_ne_changent_pas(self) -> None:
        for page in ("fr/articles.html", "en/articles.html", "es/articles.html", "pt/articles.html"):
            self.assertNotRegex(lire(page), r'dir="rtl" class="(article|entete|articles)', page)

    def test_la_feuille_de_style_pose_rtl_sur_l_entete_et_les_cartes(self) -> None:
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        self.assertIn('[dir="rtl"] :is(.articles__tete, .article-carte__texte', css)
        # Lot « images » du 23/12/2026 : la page arabe se retourne en entier. Le sens gauche-droite ne reste que sur des
        # montants ; aucune composition (haut de page, chapitres, etapes, sections) n'est plus forcee dans ce sens.
        for regle in re.findall(r"([^{}]+)\{[^{}]*direction: ltr", css):
            selecteur = re.sub(r"/\*.*?\*/", "", regle, flags=re.S).strip()
            self.assertRegex(selecteur, r"montant|valeur|prix|cell", selecteur)


class RienNeSeCacheNiNeSeCoupeMal(unittest.TestCase):
    """Defauts vus en relisant les cinq langues, 23/12/2026."""

    def test_le_choix_enfants_adultes_est_a_l_oppose_du_titre_dans_les_deux_sens(self) -> None:
        # Pose a droite dans toutes les langues, il cachait en arabe le titre « الأطفال واليافعون ».
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        regle = re.search(r"\.fiches-bloc \.fiches__choix \{ position: absolute;[^}]*\}", css).group(0)
        self.assertIn("inset-inline-end: 0", regle)
        self.assertNotRegex(regle, r"[ ;{](left|right):")

    def test_deux_avis_cote_a_cote_sur_tablette(self) -> None:
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        self.assertRegex(css, r"@media \(min-width: 600px\) and \(max-width: 1099px\) \{\s*\.avis-grille \{ grid-template-columns: repeat\(2,")

    def test_une_duree_et_un_mot_court_a_trait_d_union_ne_se_coupent_pas(self) -> None:
        self.assertEqual(B.typographie_finale("<p>de 1 h 30 par semaine</p>"), "<p>de 1\u00a0h\u00a030 par semaine</p>")
        self.assertEqual(B.typographie_finale("<p>Mon enfant peut-il venir</p>"), "<p>Mon enfant peut-\u2060il venir</p>")
        # Jamais une balise : dans un bouton en flex, elle avalait l'espace qui suit (« Inscreva-sejá »).
        self.assertEqual(B.typographie_finale("<a>Inscreva-se já</a>"), "<a>Inscreva-\u2060se já</a>")
        # Ni dans le titre de l'onglet, ni dans une adresse, ni un mot long.
        for intact in ("<title>Puis-je venir</title>", "<p>voir rewayah-academy.com/mon-compte</p>", "<p>institut-assahaba-lyon</p>"):
            self.assertEqual(B.typographie_finale(intact), intact)
        for langue in ("fr", "en", "es", "pt"):
            page = lire(f"{langue}/index.html")
            self.assertNotRegex(re.sub(r"<[^>]+>", " ", page), r"\d[ \u00a0]h \d\d")


class ReferencementArabe(unittest.TestCase):
    NOM = "أكاديمية الرواية"

    def test_chaque_page_arabe_porte_le_nom_arabe_dans_son_titre_et_sa_description(self) -> None:
        pages = sorted((sortie() / "ar").rglob("*.html"))
        self.assertGreaterEqual(len(pages), 20)
        for page in pages:
            h = page.read_text(encoding="utf-8")
            titre = re.search(r"<title>([^<]*)</title>", h).group(1)
            description = re.search(r'<meta name="description" content="([^"]*)"', h).group(1)
            self.assertIn(self.NOM, titre, page.name)
            self.assertIn(self.NOM, description, page.name)

    def test_le_partage_arabe_est_localise(self) -> None:
        h = lire("ar/index.html")
        self.assertIn(f'property="og:site_name" content="{self.NOM}"', h)
        self.assertIn('property="og:locale" content="ar_AR"', h)
        self.assertRegex(h, r'property="og:title" content="[^"]*' + self.NOM)
        self.assertIn('property="og:site_name" content="Rewayah Academy"', lire("fr/index.html"))

    def test_hreflang_des_cinq_langues_et_x_default_sur_chaque_page(self) -> None:
        for dossier in ("fr", "ar", "en", "es", "pt"):
            for page in sorted((sortie() / dossier).rglob("*.html")):
                h = page.read_text(encoding="utf-8")
                if "noindex" in h:   # pages utilitaires (désinscription) : hors des langues, jamais indexées
                    continue
                langues = set(re.findall(r'<link rel="alternate" hreflang="([\w-]+)"', h))
                self.assertEqual(langues, {"fr", "ar", "en", "es", "pt", "x-default"}, str(page))

    def test_le_plan_du_site_liste_toutes_les_langues(self) -> None:
        plan = lire("sitemap.xml")
        for langue in ("fr", "ar", "en", "es", "pt"):
            self.assertIn(f"<loc>{ORIGINE}/{langue}/</loc>", plan)
            self.assertIn(f"<loc>{ORIGINE}/{langue}/tarifs</loc>", plan)
            self.assertIn(f'hreflang="{langue}"', plan)
        self.assertIn('hreflang="x-default"', plan)

    def test_donnees_structurees_de_l_organisation(self) -> None:
        for dossier in ("fr", "ar"):
            blocs = balises.contenus(lire(f"{dossier}/index.html"), "script", type="application/ld+json")
            graphe = [n for b in blocs for n in json.loads(b).get("@graph", [])]
            org = next(n for n in graphe if n["@type"] == "EducationalOrganization")
            self.assertEqual(org["name"], "Rewayah Academy")
            self.assertEqual(org["alternateName"], ["أكاديمية الرواية", "Académie Rewayah"])
            self.assertTrue(org["url"].startswith(ORIGINE))
            self.assertTrue(org["logo"].startswith(ORIGINE))
            site = next(n for n in graphe if n["@type"] == "WebSite")
            self.assertEqual(site["inLanguage"], dossier)

    @staticmethod
    def donnees(fichier: str) -> list[dict]:
        return json.loads(balises.contenus(lire(fichier), "script", type="application/ld+json")[0])["@graph"]

    def test_la_racine_du_site_donne_son_nom_a_google(self) -> None:
        site = next(n for n in self.donnees("langue.html") if n["@type"] == "WebSite")
        self.assertEqual((site["name"], site["url"]), ("Rewayah Academy", ORIGINE + "/"))
        self.assertEqual(site["inLanguage"], ["fr", "ar", "en", "es", "pt"])

    def test_les_deux_cours_disent_le_prix_l_age_et_le_rythme_de_la_politique(self) -> None:
        # La meme source que la construction de ce fichier : la base a la mise en ligne, la decision ailleurs.
        tarifs, _ = B.tarifs_mod.charger_tarifs(journal=lambda *_: None)
        p = B.tarifs_mod.politique_affichee(tarifs)
        for langue in ("fr", "ar", "en", "es", "pt"):
            cours = [n for n in self.donnees(f"{langue}/cours.html") if n["@type"] == "Course"]
            with self.subTest(langue=langue):
                self.assertEqual([c["offers"]["price"] for c in cours],
                                 [f"{p[cle] / 100:.2f}" for cle in ("tarifEnfantMineur", "tarifAdulteMineur")])
                self.assertEqual({c["offers"]["priceCurrency"] for c in cours}, {p["devise"]})
                self.assertEqual([c["typicalAgeRange"] for c in cours], [f"6-{p['ageAdulte'] - 1}", f"{p['ageAdulte']}-"])
                self.assertEqual([c["hasCourseInstance"]["courseSchedule"]["duration"] for c in cours], ["PT3H", "PT4H30M"])
                self.assertEqual(len({c["name"] for c in cours}), 2)
                self.assertTrue(all(c["url"] == f"{ORIGINE}/{langue}/cours" for c in cours))
                self.assertNotRegex(json.dumps(cours), r"(?i)rating|review")   # jamais d'avis dans ces donnees

    def test_un_article_traduit_dit_sa_langue(self) -> None:
        for langue in ("fr", "ar", "en", "es", "pt"):
            article = next(n for n in self.donnees(f"{langue}/articles/apprendre-le-coran-a-son-enfant.html") if n["@type"] == "Article")
            self.assertEqual(article["inLanguage"], langue)


class RacineChoisitLaLangue(unittest.TestCase):
    def test_la_page_de_la_racine_redirige_d_apres_navigator_languages(self) -> None:
        h = lire("langue.html")
        script = next(contenu for attributs, contenu in balises.elements(h, "script") if not attributs)
        self.assertIn("navigator.languages", script)
        self.assertIn("location.replace('/'+c+'/'+location.search)", script)
        self.assertIn("c='fr'", script)   # toute autre langue : le francais
        self.assertIn('["fr", "ar", "en", "es", "pt"]', script)
        self.assertLess(h.index("<script>"), h.index("<body"))   # la redirection part avant le premier affichage
        # Le robot de Google affiche en anglais et n'annonce aucune langue au serveur : la page ne l'envoie plus vers l'anglais.
        self.assertIn("if(L.indexOf(k)>-1){if(!i)return;c=k;break}", script)
        self.assertLess(script.index("return;"), script.index("classList.add('auto')"))   # les cinq liens restent alors visibles

    def test_les_cinq_liens_sont_dans_le_html_sans_script(self) -> None:
        h = lire("langue.html")
        for langue in ("fr", "ar", "en", "es", "pt"):
            self.assertRegex(h, rf'<a class="choix-langue__lien" href="/{langue}/" hreflang="{langue}" lang="{langue}"')
        self.assertIn('hreflang="x-default" href="https://rewayahacademy.com/langue"', h)
        self.assertIn('<link rel="canonical" href="https://rewayahacademy.com/langue">', h)
        self.assertIn("html.auto .choix-langue { visibility: hidden; }", (SITE / "styles" / "site.css").read_text(encoding="utf-8"))

    def test_whatsapp_et_facebook_lisent_un_apercu_quand_on_envoie_le_nom_du_site(self) -> None:
        # Ils n'annoncent aucune langue : rewayahacademy.com les mene a cette page, qui n'avait aucune image avant le 23/12/2026.
        h = lire("langue.html")
        titre = re.search(r"<title>(.*?)</title>", lire("fr/index.html")).group(1)
        for balise in (f'property="og:title" content="{titre}"', f'property="og:url" content="{ORIGINE}/langue"',
                       f'property="og:image" content="{ORIGINE}/fr/assets/partage-fr.jpg"', 'name="twitter:card" content="summary_large_image"'):
            self.assertIn(balise, h)

    def test_chaque_langue_partage_son_image_et_dit_ce_qu_elle_montre(self) -> None:
        vues = set()
        for langue in ("fr", "ar", "en", "es", "pt"):
            for page in ("index", "tarifs", "articles/apprendre-le-coran-a-son-enfant"):
                h = lire(f"{langue}/{page}.html")
                image = re.search(r'property="og:image" content="([^"]*)"', h).group(1)
                self.assertEqual(image, f"{ORIGINE}/fr/assets/partage-{langue}.jpg")
                self.assertTrue((SITE / "assets" / image.rsplit("/", 1)[1]).is_file())
                vues.add(re.search(r'property="og:image:alt" content="([^"]*)"', h).group(1))
        self.assertEqual(len(vues), 5)   # une phrase par langue, ecrite dans cette langue
        self.assertIn('property="og:locale" content="en_GB"', lire("en/index.html"))

    def test_la_page_suivante_se_charge_au_survol_dans_la_meme_langue_seulement(self) -> None:
        for langue in ("fr", "ar", "en", "es", "pt"):
            regles = json.loads(balises.contenus(lire(f"{langue}/tarifs.html"), "script", type="speculationrules")[0])
            self.assertEqual(list(regles), ["prefetch"])   # charger, jamais ouvrir d'avance : aucun compteur ne compte une page non vue
            ou = regles["prefetch"][0]["where"]["and"]
            self.assertEqual(ou, [{"href_matches": f"/{langue}/*"}, {"not": {"href_matches": "/fr/assets/*"}}])

    def test_la_page_introuvable_parle_la_langue_de_l_adresse(self) -> None:
        h = lire("404.html")
        textes = json.loads(re.search(r"split\('/'\)\[1\],x=(\{.*?\})\[l\];", h, re.S).group(1))
        self.assertEqual(set(textes), {"ar", "en", "es", "pt"})
        self.assertEqual(textes["ar"]["s"], "rtl")
        for langue, t in textes.items():
            self.assertTrue(all(t["t"]) and len(t["t"]) == 5, langue)   # titre, grand titre, phrase, les deux gestes
        # Sa langue change une fois ouverte : elle garde la feuille entiere, polices arabes comprises.
        self.assertIn('<link rel="stylesheet" href="/fr/assets/site.css">', h)

    def test_l_apercu_reste_noindex_et_la_production_comme_avant(self) -> None:
        self.assertIn('content="index,follow,max-image-preview:large"', lire("langue.html"))
        with tempfile.TemporaryDirectory() as dossier, unittest.mock.patch.dict(os.environ, {"RA_LANGUES": ""}):
            B.build(Path(dossier), ORIGINE, False)
            self.assertIn('content="noindex,nofollow"', (Path(dossier) / "langue.html").read_text(encoding="utf-8"))

    def test_une_adresse_qui_finit_par_une_barre_mene_a_la_page(self) -> None:
        # rewayahacademy.com/fr/cours/ repondait « page introuvable » (25/12/2026) ; un annuaire ou un message l'ecrit souvent ainsi.
        regle = next(r for r in B.aiguillage_domaine(("fr", "ar", "en", "es", "pt")) if r["source"].startswith("/:langue("))
        self.assertEqual((regle["destination"], regle["permanent"]), ("/:langue/:page", True))
        self.assertEqual([h["value"] for h in regle["has"]], [B.DOMAINE_SITE])   # ni l'application, ni un apercu
        motif = re.compile(re.sub(r":(\w+)\(", r"(?P<\1>", regle["source"]) + "$")
        pages = [f"/{f.relative_to(sortie()).as_posix()[:-5]}" for l in ("fr", "ar", "en", "es", "pt")
                 for f in (sortie() / l).rglob("*.html") if f.name != "index.html"]
        self.assertGreater(len(pages), 100)
        for page in pages:
            self.assertEqual(motif.match(page + "/").expand(r"/\g<langue>/\g<page>"), page)
            self.assertIsNone(motif.match(page), "l'adresse exacte ne se redirige pas")
        for autre in ("/fr", "/fr/", "/ar/", "/connexion/", "/langue"):
            self.assertIsNone(motif.match(autre), autre)

    def test_une_page_demandee_sans_sa_langue_mene_a_la_page(self) -> None:
        # rewayahacademy.com/tarifs, dit a voix haute, partait vers l'application, qui repondait « page introuvable » (25/12/2026).
        regles = [r for r in B.aiguillage_domaine(("fr", "ar", "en", "es", "pt")) if r["has"][0]["value"] == B.DOMAINE_SITE]

        def arrivee(chemin: str, langues: str | None = None) -> str:
            """La premiere regle qui convient, puis la suivante sur la nouvelle adresse, comme sur Vercel."""
            for _ in range(4):
                for regle in regles:
                    trouve = re.fullmatch(re.sub(r":(\w+)\(", r"(?P<\1>", regle["source"]), chemin)
                    entete = next((h["value"] for h in regle["has"] if h["type"] == "header"), None)
                    if trouve and (entete is None or (langues and re.fullmatch(entete, langues))):
                        break
                else:
                    return chemin
                chemin = re.sub(r":(\w+)", lambda m: trouve.groupdict().get(m.group(1)) or m.group(0), regle["destination"])
                if chemin.startswith("https"):
                    return chemin
            raise AssertionError(f"une boucle : {chemin}")

        for page in B.PAGES_SANS_LANGUE:
            for langue in ("fr", "ar", "en", "es", "pt"):
                self.assertTrue((sortie() / langue / f"{page}.html").is_file(), f"{langue}/{page}")
                self.assertEqual(arrivee(f"/{page}", f"{langue}-XX,{langue};q=0.9,en;q=0.8"), f"/{langue}/{page}")
            self.assertEqual(arrivee(f"/{page}/", "ar"), f"/ar/{page}")
        for langues, attendue in (("de-DE,de;q=0.9,en-US;q=0.8,en;q=0.7", "en"),   # une langue que le site n'a pas : la suivante
                                  ("nl-BE,nl;q=0.9,fr;q=0.8,en;q=0.7", "fr"), ("wo,fr;q=0.8", "fr"), ("ca-ES,ca;q=0.9,es;q=0.8,en;q=0.7", "es"),
                                  ("arn,es;q=0.8", "es"), ("tr-TR", "fr"), ("*", "fr"), (None, "fr")):
            self.assertEqual(arrivee("/tarifs", langues), f"/{attendue}/tarifs", langues)
        # Une liste exacte : les adresses de l'application (relevees dans son routeur le 25/12/2026) et tout le reste partent chez elle.
        for chemin in ("/connexion", "/avis", "/inscription", "/inscription/", "/eleve", "/enseignant", "/tuteur", "/salle", "/tc", "/admin", "/compte", "/lire",
                       "/juridique", "/bienvenue", "/commencer", "/installer", "/recherche", "/ville", "/attente", "/tarifs2", "/tarifs/autre", "/contacts"):
            self.assertEqual(arrivee(chemin, "fr"), B.ORIGINE_APP + chemin)
        self.assertNotIn("avis", B.PAGES_SANS_LANGUE)
        # Jamais pour de bon : un appareil peut changer de langue.
        self.assertFalse(any(r["permanent"] for r in regles if "|".join(B.PAGES_SANS_LANGUE) in r["source"]))

    def test_la_racine_mene_a_la_page_de_choix_dans_la_configuration_generee(self) -> None:
        config = json.loads(lire("vercel.json"))
        racine = [r for r in config["redirects"] if r["source"] == "/" and any(h["value"] == B.DOMAINE_SITE for h in r["has"])]
        self.assertEqual([r["destination"] for r in racine], ["/fr/", "/ar/", "/en/", "/es/", "/pt/", "/langue"])
        self.assertTrue(all(r["permanent"] is False for r in racine))   # une redirection durable resterait dans les navigateurs

        def arrivee(accept_language: str | None) -> str:
            """La premiere regle qui convient, comme sur Vercel (une valeur s'y lit comme une expression entiere)."""
            for regle in racine:
                langue = next((h["value"] for h in regle["has"] if h["type"] == "header"), None)
                if langue is None or (accept_language is not None and re.fullmatch(langue, accept_language)):
                    return regle["destination"]
            raise AssertionError("aucune regle")
        for demande, attendue in (
            ("fr-FR,fr;q=0.9,en-US;q=0.8,en;q=0.7", "/fr/"), ("fr-CA", "/fr/"), ("fr", "/fr/"), ("ar-SA,ar;q=0.9,en;q=0.8", "/ar/"),
            ("en-GB,en;q=0.9,fr;q=0.8", "/en/"), ("es-419,es;q=0.9", "/es/"), ("pt-BR,pt;q=0.9,en-US;q=0.8", "/pt/"),
            ("de-DE,de;q=0.9,fr;q=0.8", "/langue"),   # langue non servie : le script de la page prend la suivante
            ("arn,es;q=0.8", "/langue"),              # le mapudungun n'est pas de l'arabe
            ("*", "/langue"), (None, "/langue"),      # un robot : la page des cinq langues, sans redirection
        ):
            with self.subTest(demande=demande):
                self.assertEqual(arrivee(demande), attendue)


class DefilementLegerDeLAccueil(unittest.TestCase):
    JS = (SITE / "styles" / "motion.js").read_text(encoding="utf-8")

    def test_les_illustrations_ne_s_attenuent_plus_seuls_les_titres_le_font(self) -> None:
        self.assertIn("contenu.querySelectorAll('h2').forEach", self.JS)
        self.assertNotIn("'h2, figure, .bande-image'", self.JS)

    def test_une_seule_boucle_par_image_et_les_elements_hors_ecran_ne_sont_pas_mesures(self) -> None:
        self.assertEqual(self.JS.count("window.addEventListener('scroll'"), 1)
        self.assertIn("{ passive: true }", self.JS)
        self.assertIn("new IntersectionObserver", self.JS)
        self.assertIn("function dansEcran", self.JS)
        self.assertIn("requestAnimationFrame(image)", self.JS)

    def test_aucune_lecture_de_position_dans_une_boucle_d_ecriture(self) -> None:
        # sceneParallaxes : toutes les ecritures sont rassemblees puis appliquees apres les lectures.
        corps = self.JS[self.JS.index("function sceneParallaxes"):self.JS.index("function enteteSuit")]
        derniere_lecture = corps.rindex("getBoundingClientRect")
        premiere_ecriture = corps.index("style.setProperty")
        self.assertLess(derniere_lecture, premiere_ecriture)

    def test_le_mouvement_reduit_arrete_les_scenes_et_les_images_sont_paresseuses(self) -> None:
        self.assertIn("if (reduit.matches) return;\n    scenePorte(h);", self.JS)
        h = lire("fr/index.html")
        images = re.findall(r"<img [^>]*>", h)
        for img in images:
            if "logo-horizontal" in img or "fetchpriority" in img or "scene-chemin" in img:
                continue
            self.assertIn('loading="lazy"', img)
            self.assertIn('width="', img)
            self.assertIn("srcset=", img)

    def test_le_premier_ecran_reste_lisible_pour_un_lecteur_d_ecran_et_au_clavier(self) -> None:
        # Sur un ordinateur, une fois passe, son texte etait cache pour de bon : plus de titre principal ni de bouton d'inscription pour un
        # lecteur d'ecran, et le clavier les sautait (25/12/2026). Il ne se voit plus, mais il est la, et la page remonte le montrer.
        css = re.sub(r"/\*.*?\*/", "", (SITE / "styles" / "site.css").read_text(encoding="utf-8"), flags=re.S)
        regles = [r for r in re.findall(r"[^{}]*\{[^{}]*\}", css) if ".porte__texte" in r.split("{")[0]]
        self.assertTrue(any("[data-passee]" in r and "pointer-events: none" in r for r in regles))
        for regle in regles:
            self.assertNotRegex(regle, r"visibility:\s*hidden|display:\s*none")
        retour = self.JS[self.JS.index("porte.addEventListener('focusin'"):][:260]
        self.assertIn("e.target.closest('.porte__texte')", retour)
        self.assertIn("window.scrollTo(0, 0)", retour)

    def test_pas_de_filtre_sur_les_illustrations_qui_s_attenuent(self) -> None:
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        self.assertIn(".voyage-actif [data-attenue] { filter: opacity(var(--eclat, 1)); }", css)   # titres seulement, sans image
        accueil = lire("fr/index.html")
        for balise in re.findall(r"<(figure|div)[^>]*data-attenue[^>]*>", accueil):
            self.assertNotEqual(balise, "figure")
        self.assertEqual(re.findall(r"<figure[^>]*data-attenue", accueil), [])


class AucuneLevre(unittest.TestCase):
    def test_aucune_barre_de_couleur_sur_un_seul_cote(self) -> None:
        """Directeur, 03/12/2026 (DECISION-ANTI-GENERIQUE) : jamais une bordure de couleur sur un seul cote d'une carte, d'une
        citation ou d'un bandeau. Les chevrons dessines par deux bords (::before, ::after) n'en sont pas. Un trait epais en haut ou en bas
        n'est permis que dans l'encre du texte (pilote, 25/12/2026 : le total du tableau des semaines avait le sien en violet)."""
        un_cote = re.compile(r"(?<![\w-])border-(?:inline-(?:start|end)|left|right)\s*:\s*(?:[2-9]|\d{2,}|1\.\d)[\d.]*px"
                             r"|(?<![\w-])border-(?:block-(?:start|end)|top|bottom)\s*:\s*(?:[2-9]|\d{2,}|1\.\d)[\d.]*px\s+\w+\s+(?!currentColor|color-mix\(in srgb, currentColor)"
                             r"|inset\s+-?(?:[2-9]|\d{2,})px\s+0(?:px)?\s+0")
        for feuille in sorted((SITE / "styles").glob("*.css")):
            css = re.sub(r"/\*.*?\*/", "", feuille.read_text(encoding="utf-8"), flags=re.S)
            for selecteur, corps in re.findall(r"([^{}]+)\{([^{}]*)\}", css):
                if "::before" not in selecteur and "::after" not in selecteur:
                    self.assertIsNone(un_cote.search(corps), f"{feuille.name} : {selecteur.strip()}")


class AvisRepliablesEtParPaquets(unittest.TestCase):
    JS = (SITE / "styles" / "avis-plus.js").read_text(encoding="utf-8")
    ATTENDUS = {
        "fr": ("Lire la suite", "Réduire", "Voir plus d’avis"),
        "ar": ("اقرأ المزيد", "عرض أقل", "عرض المزيد من الآراء"),
        "en": ("Read more", "Show less", "Show more reviews"),
        "es": ("Leer más", "Leer menos", "Ver más opiniones"),
        "pt": ("Ler mais", "Ler menos", "Ver mais opiniões"),
    }

    def test_les_boutons_sont_ecrits_dans_chaque_langue_de_la_page(self) -> None:
        for langue, (lire, reduire, plus) in self.ATTENDUS.items():
            h = lire_fichier(langue)
            scripts = [attributs for attributs, _ in balises.elements(h, "script", src="/fr/assets/avis-plus.js")]
            self.assertEqual(len(scripts), 1, langue)
            self.assertIn("defer", scripts[0], langue)
            self.assertEqual([scripts[0].get(f"data-{cle}") for cle in ("lire", "reduire", "plus")], [lire, reduire, plus], langue)
            self.assertLess(h.index("avis-plus.js"), h.index("<body"), langue)

    def test_le_script_est_accessible_et_agit_au_clavier(self) -> None:
        for marque in ("document.createElement('button')", "bouton.type = 'button'", "aria-expanded", "aria-controls",
                       "PAR_PAQUET = 6", "premier.focus(", "window.ameliorerAvis = ameliorer"):
            self.assertIn(marque, self.JS)
        self.assertNotIn("innerHTML", self.JS)   # aucun texte d'avis n'est jamais reecrit

    def test_le_repli_est_en_css_sur_l_attribut_pose_par_le_script_seulement(self) -> None:
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        self.assertIn(".avis-texte[data-court] p { display: -webkit-box;", css)
        self.assertIn("-webkit-line-clamp: 4", css)
        self.assertIn(".avis-lire:focus-visible", css)
        contenu = balises.sans(lire("fr/avis.html"), "style")   # la feuille de la page n'est pas du contenu
        self.assertNotIn("data-court", contenu)   # sans JavaScript, tout est entier

    def test_les_avis_remis_a_jour_en_direct_repassent_par_le_script(self) -> None:
        self.assertIn("window.ameliorerAvis()", (SITE / "styles" / "avis.js").read_text(encoding="utf-8"))

    def test_les_cinq_langues_ont_leurs_textes(self) -> None:
        sys.path.insert(0, str(SITE))
        spec = importlib.util.spec_from_file_location("bloc_avis_correctifs", SITE / "bloc_avis.py")
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        self.assertEqual(set(mod.TEXTES_REPLI), {"fr", "ar", "en", "es", "pt"})
        for langue, (lire, reduire, plus) in self.ATTENDUS.items():
            self.assertEqual((mod.TEXTES_REPLI[langue]["lire"], mod.TEXTES_REPLI[langue]["reduire"], mod.TEXTES_REPLI[langue]["plus"]), (lire, reduire, plus))

    def test_avec_quatorze_avis_la_page_en_porte_quatorze_et_le_script_en_montre_six(self) -> None:
        # Le comportement dans un navigateur a ete verifie dans Chrome (6 visibles, puis 12, puis 14 ; avis longs repliés) ;
        # ici, la construction avec quatorze avis garde les quatorze dans le HTML (moteurs de recherche, sans script).
        avis = {"nombre": 14, "moyenne_dixiemes": 50, "avis": [
            {"nom": f"Famille {i}", "qualite": "parent", "pays": "FR", "depuis": "2026-09-01", "note": 5, "titre": f"Avis {i}",
             "texte": "Très bon cours, merci. " * (30 if i % 3 == 0 else 1), "publie_le": f"2026-11-{20 - i:02d}"} for i in range(14)]}
        spec = importlib.util.spec_from_file_location("bloc_avis_quatorze", SITE / "bloc_avis.py")
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)
        html = mod.rendre_avis_section("liste", mod.valider_avis(avis))
        self.assertEqual(html.count('<article class="avis-carte">'), 14)
        self.assertNotRegex(html, r"\shidden[\s>]")


def lire_fichier(langue: str) -> str:
    return lire(f"{langue}/avis.html")


if __name__ == "__main__":
    unittest.main()
