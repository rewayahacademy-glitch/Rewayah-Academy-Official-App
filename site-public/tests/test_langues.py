"""SITE-LANGUES : la base technique du site en plusieurs langues (adresses, hreflang, selecteur, redirections)."""
import copy
import functools
import html
import importlib.util
import json
import os
import re
import sys
import tempfile
import unittest
import unittest.mock
from datetime import date
from pathlib import Path

import balises

SITE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SITE))
SPEC = importlib.util.spec_from_file_location("langues", SITE / "langues.py")
L = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(L)
SPEC_B = importlib.util.spec_from_file_location("build_site_langues", SITE / "build_site.py")
B = importlib.util.module_from_spec(SPEC_B)
SPEC_B.loader.exec_module(B)

ORIGINE = "https://rewayahacademy.com"


def autres_langues(sauf: tuple[str, ...] = ("fr",)) -> list[str]:
    """Les langues du site hors francais. Les autres fichiers de tests posent RA_LANGUES=fr pour tout le processus : sans
    l'effacer ici, les boucles de ce fichier ne parcouraient aucune langue et passaient sans rien verifier (23/12/2026)."""
    with unittest.mock.patch.dict(os.environ, {"RA_LANGUES": ""}):
        langues = [l for l in L.langues_construites(False) if l not in sauf]
    if not langues:
        raise AssertionError("aucune autre langue construite : ces tests ne verifieraient rien")
    return langues


def comme_en_ligne():
    """Ce que la base donne le jour d'une mise en ligne : des avis de familles, dans leur langue, et un prix annonce pour plus
    tard. Les tests d'avant ne voyaient ni l'un ni l'autre : deux phrases des pages Tarifs sont restees en francais dans quatre
    langues, en ligne (23/12/2026). Aucun reseau ici : un test qui lirait la base changerait de reponse avec elle."""
    tarifs, _ = B.tarifs_mod.charger_tarifs({}, journal=lambda *_: None)
    tarifs = {"courante": tarifs["courante"],
              "suivante": {**copy.deepcopy(tarifs["courante"]), "dateEffet": "2099-01-01", "tarifEnfantMineur": 6100}}
    # Le titre du premier avis est aussi un mot du site (« Accueil ») : celui de la famille ne se traduit pas.
    avis = {"nombre": 5, "moyenne_dixiemes": 46, "avis": [
        {"nom": f"Famille {chr(64 + i)}.", "qualite": "parent" if i % 2 else "eleve_adulte", "pays": "FR", "depuis": f"2026-0{i}-01", "note": 4 + i % 2,
         "titre": "Accueil" if i == 1 else None, "texte": f"Un avis d’essai, numéro {i}, écrit en français.\nIl reste tel quel.",
         "publie_le": f"2026-12-{10 + i}"} for i in range(1, 6)]}
    return tarifs, B.avis_mod.valider_avis(avis)


@functools.lru_cache(maxsize=1)
def site_entier() -> tuple[dict[str, set[str]], dict[str, dict[str, str]]]:
    """Le site construit une seule fois dans ses cinq langues, avec ce que la base donne en ligne : les phrases restees sans
    traduction, et chaque page."""
    tarifs, avis = comme_en_ligne()
    with (tempfile.TemporaryDirectory() as dossier, unittest.mock.patch.dict(os.environ, {"RA_LANGUES": ""}),
          unittest.mock.patch.object(B.tarifs_mod, "charger_tarifs", return_value=(tarifs, "essai")),
          unittest.mock.patch.object(B.avis_mod, "charger_avis", return_value=(avis, "essai"))):
        B._MANQUES.clear()
        B.build(Path(dossier), ORIGINE, False)
        pages = {l: {str(f.relative_to(dossier)): f.read_text(encoding="utf-8") for f in sorted((Path(dossier) / l).rglob("*.html"))}
                 for l in ("fr", *autres_langues())}
        return {l: set(v) for l, v in B._MANQUES.items()}, pages


def textes_lus(langue: str) -> dict[str, str]:
    """Ce qu'une personne lit sur chaque page : ni balise, ni script, ni style. Sans les articles, signes du directeur : on ne
    corrige pas ces textes d'ici (pilote, 23/12/2026). Sans les avis : une famille ecrit comme elle veut, on n'y touche jamais."""
    pages = {c: p for c, p in site_entier()[1][langue].items() if "/articles/" not in c}
    return {c: balises.texte(re.sub(r'<article class="avis-carte.*?</article>', " ", p, flags=re.S)) for c, p in pages.items()}


class Base(unittest.TestCase):
    def test_une_adresse_par_langue_et_chaque_langue_dans_son_ecriture(self) -> None:
        self.assertEqual(L.route_langue("/fr/tarifs", "ar"), "/ar/tarifs")
        self.assertEqual(L.route_langue("/fr/", "pt"), "/pt/")
        self.assertEqual(L.route_langue("/fr/legal/cookies", "fr"), "/fr/legal/cookies")
        self.assertEqual(L.NOMS, {"fr": "Français", "ar": "العربية", "en": "English", "es": "Español", "pt": "Português"})
        self.assertEqual(L.DIRECTION["ar"], "rtl")
        self.assertTrue(all(L.DIRECTION[l] == "ltr" for l in ("fr", "en", "es", "pt")))

    def test_le_nombre_d_eleves_d_une_classe_vient_du_reglage_dans_toutes_les_langues(self) -> None:
        """Directeur, 23/12/2026 : le reglage disait 4, le site trois. Aucune phrase n'ecrit le nombre a la main."""
        contenu = SITE / "content"
        for fichier in [contenu / "direction.json", *contenu.glob("pages*.json"), *contenu.glob("ui.*.json")]:
            texte = fichier.read_text(encoding="utf-8")
            self.assertIsNone(re.search(r"\b[2-6] (?:à|to|a|إلى) [456] (?:élèves|enfants|adultes|personnes|students|people|alumnos|alunos|pessoas|personas|طلاب|أشخاص)", texte), fichier.name)
            self.assertNotRegex(texte, r"dès (?:deux|trois|quatre|\d) inscrits")
        avant = dict(B.langues_mod.VALEURS)
        try:
            B.langues_mod.poser_valeurs(2, 5, 6)
            for langue, attendu in (("en", "a class of 2 to 5 students"), ("es", "una clase de 2 a 5 alumnos"), ("pt", "numa turma de 2 a 5 alunos"), ("ar", "من 2 إلى 5 طلاب")):
                pages = B.charger_pages_langue(langue, B.load_content()[0])
                self.assertIn(attendu, pages["/fr/familles"]["description"])
                self.assertIn("De 6 à 17 ans. Trois séances de 1 h par semaine, dont 5 min de pause, dans une classe de 2 à 5 élèves.", B.langues_mod.textes_code(langue))
            self.assertIn("dans une classe de 2 à 5 élèves", B.load_content()[0]["/fr/familles"]["description"])
        finally:
            B.langues_mod.VALEURS.clear()
            B.langues_mod.VALEURS.update(avant)
            B.langues_mod._CONNUS.clear()

    def test_le_selecteur_est_absent_tant_qu_une_seule_langue_est_en_ligne(self) -> None:
        self.assertEqual(L.selecteur("fr", "/fr/", ["fr"]), "")
        self.assertEqual(L.selecteur("fr", "/fr/", ["fr"], en_pied=True), "")
        self.assertEqual(L.alternates("/fr/", ["fr"], ORIGINE), "")

    def test_le_selecteur_est_fait_de_liens_sans_script(self) -> None:
        html = L.selecteur("fr", "/fr/tarifs", ["fr", "ar"])
        self.assertNotIn("<script", html)
        self.assertIn('href="/fr/tarifs" hreflang="fr" lang="fr" dir="ltr" aria-current="true"', html)
        self.assertIn('href="/ar/tarifs" hreflang="ar" lang="ar" dir="rtl"', html)
        self.assertIn(">العربية<", html)
        # Le nom lu contient ce qui se voit (« FR ») : une commande vocale trouve le bouton (WCAG 2.5.3).
        self.assertIn('aria-label="Choisir la langue, FR"', html)
        self.assertIn('<span class="langue__code">FR</span>', html)
        pied = L.selecteur("ar", "/fr/tarifs", ["fr", "ar"], en_pied=True)
        self.assertIn('<a href="/ar/tarifs" hreflang="ar" lang="ar" aria-current="true">العربية</a>', pied)
        self.assertIn('<a href="/fr/tarifs" hreflang="fr" lang="fr">Français</a>', pied)

    def test_hreflang_reciproques_avec_x_default(self) -> None:
        dispo = ["fr", "ar", "en"]
        for langue in dispo:
            page = L.localiser('<html lang="fr"><head><title>t</title><meta property="og:locale" content="fr_FR"><meta property="og:title" content="t"></head><body></body></html>',
                               langue, "/fr/tarifs", ORIGINE, dispo)
            liens = dict(re.findall(r'<link rel="alternate" hreflang="([\w-]+)" href="([^"]+)">', page))
            self.assertEqual(liens, {"fr": ORIGINE + "/fr/tarifs", "ar": ORIGINE + "/ar/tarifs", "en": ORIGINE + "/en/tarifs", "x-default": ORIGINE + "/fr/tarifs"}, langue)
        plan = L.alternates_plan("/fr/", dispo, ORIGINE)
        self.assertIn('<xhtml:link rel="alternate" hreflang="ar" href="https://rewayahacademy.com/ar/"/>', plan)
        self.assertIn('hreflang="x-default" href="https://rewayahacademy.com/langue"', plan)   # l'accueil : la page de choix de langue

    def test_une_page_arabe_porte_lang_dir_et_ses_propres_adresses(self) -> None:
        francais = ('<html lang="fr" data-x><head><link rel="canonical" href="https://rewayahacademy.com/fr/tarifs"><title>t</title>'
                    '<meta property="og:locale" content="fr_FR"><meta property="og:title" content="t"><link rel="stylesheet" href="/fr/assets/site.css"></head>'
                    '<body><a href="/fr/cours">c</a><a href="/connexion">x</a><img src="/fr/assets/a.webp"></body></html>')
        ar = L.localiser(francais, "ar", "/fr/tarifs", ORIGINE, ["fr", "ar"])
        self.assertIn('<html lang="ar" dir="rtl" data-x>', ar)
        self.assertIn('href="https://rewayahacademy.com/ar/tarifs"', ar.split("<title>")[0])
        self.assertIn('<a href="/ar/cours">', ar)
        self.assertIn('<a href="/connexion">', ar)                 # l'application n'a pas de langue dans l'adresse
        self.assertIn('href="/fr/assets/site.css"', ar)             # les fichiers du site sont communs a toutes les langues
        self.assertIn('src="/fr/assets/a.webp"', ar)
        self.assertIn('property="og:locale" content="ar_AR"', ar)

    def test_une_langue_n_existe_que_complete(self) -> None:
        pages_fr = {"/fr/": {"sections": [{"id": "a"}, {"id": "b"}]}, "/fr/aide": {"sections": [{"id": "c"}]}}
        import tempfile
        with tempfile.TemporaryDirectory() as dossier:
            ancien = B.langues_mod.ROOT
            B.langues_mod.ROOT = Path(dossier)
            (Path(dossier) / "content").mkdir()
            try:
                def ecrire(pages):
                    (Path(dossier) / "content" / "pages.ar.json").write_text(json.dumps({"pages": pages}), encoding="utf-8")
                ecrire({"/fr/": {"sections": [{"id": "a"}, {"id": "b"}]}})
                with self.assertRaisesRegex(ValueError, "pages non traduites"):
                    B.charger_pages_langue("ar", pages_fr)
                ecrire({"/fr/": {"sections": [{"id": "a"}]}, "/fr/aide": {"sections": [{"id": "c"}]}})
                with self.assertRaisesRegex(ValueError, "sections"):
                    B.charger_pages_langue("ar", pages_fr)
                ecrire({"/fr/": {"sections": [{"id": "a"}, {"id": "b"}]}, "/fr/aide": {"sections": [{"id": "c"}]}, "/fr/inconnue": {"sections": []}})
                with self.assertRaisesRegex(ValueError, "routes inconnues"):
                    B.charger_pages_langue("ar", pages_fr)
                ecrire({"/fr/": {"sections": [{"id": "a"}, {"id": "b"}]}, "/fr/aide": {"sections": [{"id": "c"}]}})
                self.assertEqual(list(B.charger_pages_langue("ar", pages_fr)), ["/fr/", "/fr/aide"])
            finally:
                B.langues_mod.ROOT = ancien

    def test_langue_pas_en_ligne_mene_au_francais_langue_en_ligne_est_servie_par_le_site(self) -> None:
        sans = B.aiguillage_domaine(("fr",))
        sources = {r["source"]: r["destination"] for r in sans}
        for l in ("ar", "en", "es", "pt"):
            self.assertEqual(sources[f"/{l}"], "/fr/")
            self.assertEqual(sources[f"/{l}/:path(.*)"], "/fr/:path")
        avec = B.aiguillage_domaine(("fr", "ar"))
        sources = {r["source"]: r["destination"] for r in avec}
        self.assertNotIn("/ar", sources)
        self.assertIn("/en", sources)
        # La racine du domaine : l'accueil francais tant qu'une seule langue est en ligne ; ensuite, l'accueil dans la langue du
        # navigateur, et la page de choix pour les autres. Une redirection, car sur Vercel le index.html de l'application passe
        # avant toute reecriture de la racine.
        self.assertEqual([r["destination"] for r in sans if r["source"] == "/"], ["/fr/"])
        self.assertEqual([r["destination"] for r in avec if r["source"] == "/"], ["/fr/", "/ar/", "/langue"])
        self.assertTrue(all(r.get("has") for r in avec if r["source"] == "/"))   # jamais sur app. ni sur un apercu
        route_app = next(r for r in avec if r["destination"].startswith("https://app."))
        self.assertIn("(?:fr|ar)", route_app["source"])
        self.assertNotIn("/connexion", route_app["source"])
        self.assertIn("langue(?:\\.html)?$", route_app["source"])   # la page de choix ne part jamais vers l'application

    def test_le_site_en_francais_seul_ne_change_pas(self) -> None:
        # Une seule langue : aucune balise de langue, aucun selecteur, la meme page qu'avant.
        self.assertEqual(L.localiser("<html lang=\"fr\"><head></head></html>", "fr", "/fr/", ORIGINE, ["fr"]), "<html lang=\"fr\"><head></head></html>")


    def test_chaque_langue_presente_est_complete_aucun_texte_francais_ne_reste(self) -> None:
        # Une langue n'est mise en ligne que complete : dans ses pages, aucune phrase francaise ne subsiste (ni dans le contenu,
        # ni dans les textes ecrits dans le code). Ce test refuse la construction tant qu'il en reste.
        manques, pages = site_entier()
        for langue in autres_langues():
            with self.subTest(langue=langue):
                restes = sorted(t for t in manques.get(langue, set()) if t not in L.AUTORISES and not re.search(r"[\u0600-\u06FF]", t) and not re.fullmatch(r"[a-z0-9.:/_()-]+", t))
                self.assertEqual(restes, [], f"{langue} : phrases pas traduites")
                page = pages[langue][f"{langue}/index.html"]
                self.assertRegex(page, rf'<html lang="{langue}" dir="(rtl|ltr)"')
                self.assertIn('hreflang="x-default"', page)
                # Les mots des familles, eux, ne changent pas d'une lettre, meme quand le site emploie les memes.
                self.assertIn(">Accueil</h3>", page)
                for a in comme_en_ligne()[1]["avis"][:3]:
                    self.assertIn(a["texte"].replace("\n", "<br>"), page.replace("\u00a0", " "))
                prix = pages[langue][f"{langue}/tarifs.html"].replace("\u00a0", " ")
                self.assertEqual(len(re.findall(r'<p class="(?:price-note|entete-prix__note)">[^<]*2099', prix)), 2)
                self.assertNotRegex(prix, r"Ces (?:tarifs|dates)|Jusqu['’]à cette date")

    def test_une_politique_qui_ne_change_rien_pour_les_familles_ne_s_annonce_pas(self) -> None:
        """Celle du 1er janvier 2027 change la paie des enseignants : la page disait que les prix valent a partir du 1er janvier,
        puis redonnait les memes jusqu'a cette date (en ligne, 23/12/2026)."""
        T, jour = B.tarifs_mod, date(2026, 12, 23)
        courante = {**T.charger_tarifs({}, journal=lambda *_: None)[0]["courante"], "dateEffet": "2026-12-01", "version": "v1"}
        meme = {**courante, "dateEffet": "2027-01-01", "version": "v2"}
        autre = {**meme, "tarifAdulteMineur": courante["tarifAdulteMineur"] + 500}
        self.assertEqual(T.note_date_effet({"courante": courante, "suivante": meme}, jour), "")
        self.assertNotIn("price-note", T.rendre_tarifs_section("echeances", {"courante": courante, "suivante": meme}, jour))
        self.assertIn("1er janvier 2027", T.note_date_effet({"courante": courante, "suivante": autre}, jour))
        echeances = T.rendre_tarifs_section("echeances", {"courante": courante, "suivante": autre}, jour).replace("\u00a0", " ")
        self.assertIn("1er janvier 2027", echeances)
        # Une premiere politique pas encore en vigueur, elle, se dit toujours.
        self.assertIn("1er janvier 2027", T.note_date_effet({"courante": meme, "suivante": None}, jour))

    def test_les_phrases_datees_existent_dans_chaque_langue(self) -> None:
        phrases = B.tarifs_mod.PHRASES_DATE
        self.assertEqual(set(phrases), {"fr", "ar", "en", "es", "pt"})
        for langue, textes in phrases.items():
            self.assertEqual({nom: sorted(re.findall(r"\{(\w+)\}", t)) for nom, t in textes.items()},
                             {"tarifs": ["date"], "dates": ["date"], "jusque_la": ["adulte", "enfant"]}, langue)
        dates = {}
        for langue in phrases:
            with unittest.mock.patch.object(B.tarifs_mod, "LANGUE", langue):
                dates[langue] = B.tarifs_mod.fmt_date("2027-01-01").replace("\u00a0", " ")
        self.assertEqual(dates, {"fr": "1er janvier 2027", "ar": "1 يناير 2027", "en": "1 January 2027",
                                 "es": "1 de enero de 2027", "pt": "1 de janeiro de 2027"})


    def test_les_textes_du_simulateur_sont_tous_traduits_avec_leurs_marqueurs(self) -> None:
        source = (SITE / "styles" / "site.js").read_text(encoding="utf-8")
        modeles = {m.replace("\\u00a0", "\u00a0").replace("\\'", "'") for m in re.findall(r"\bt\('((?:[^'\\]|\\.)*)'", source)}
        self.assertGreater(len(modeles), 30)
        for langue in autres_langues():
            traduits = L.textes_js(langue)
            self.assertEqual(sorted(modeles - set(traduits)), [], f"{langue} : modeles du simulateur sans traduction")
            for modele in modeles:
                self.assertEqual(sorted(re.findall(r"\{(\w+)\}", modele)), sorted(re.findall(r"\{(\w+)\}", traduits[modele])), modele)

    def test_chaque_langue_traduit_toutes_les_phrases_du_code(self) -> None:
        # Le dictionnaire arabe, complet, sert de liste : chaque autre langue traduit les memes phrases, ni plus ni moins.
        reference = set(L.textes_code("ar"))
        for langue in autres_langues(("fr", "ar")):
            self.assertEqual(sorted(reference ^ set(L.textes_code(langue))), [], f"{langue} : ui.{langue}.json")

    def test_une_phrase_francaise_oubliee_est_reconnue_dans_une_langue_en_lettres_latines(self) -> None:
        for langue in autres_langues(("fr", "ar")):
            self.assertFalse(L.deja_traduit("Commencer mon inscription", langue), langue)
            self.assertTrue(L.deja_traduit(L.textes_code(langue)["Commencer mon inscription"], langue), langue)


if __name__ == "__main__":
    unittest.main()


class ChaqueLangueSuitSesRegles(unittest.TestCase):
    """Directeur, 23/12/2026 : une page s'ecrit dans sa langue. Ce qui se verifie par une machine l'est ici, sur toutes les
    pages : les montants, les nombres, les espaces de la ponctuation, et les mots que le lot des langues a ecartes."""

    def _nulle_part(self, langue: str, motif: str, pourquoi: str) -> None:
        for chemin, texte in textes_lus(langue).items():
            trouve = re.search(motif, texte)
            self.assertIsNone(trouve, f"{chemin} : {pourquoi} : « {texte[max(0, trouve.start() - 40):trouve.end() + 40] if trouve else ''} »")

    def test_un_montant_anglais_commence_par_son_signe(self) -> None:
        self._nulle_part("en", r"\d[\s\u00a0\u202f]?\$", "l'anglais ecrit $55")
        for page in ("cours", "familles", "tarifs"):
            self.assertRegex(textes_lus("en")[f"en/{page}.html"], r"\$\d")

    def test_l_arabe_a_ses_nombres_et_sa_ponctuation(self) -> None:
        self._nulle_part("ar", r"\d,\d", "l'arabe ecrit 4.23")
        self._nulle_part("ar", r"«[ \u00a0]|[ \u00a0]»|[\u0600-\u06FF][ \u00a0]+[:؛؟!،]", "une espace a la francaise")
        self._nulle_part("ar", r"[\u0600-\u06FF],", "une virgule latine")

    def test_l_anglais_l_espagnol_et_le_portugais_n_ont_pas_l_espace_francaise(self) -> None:
        for langue in ("en", "es", "pt"):
            self._nulle_part(langue, r"[^\W\d_][ \u00a0]+[:;?!](?=\s)", "une espace avant la ponctuation")
            self._nulle_part(langue, r"«[ \u00a0]|[ \u00a0]»", "une espace dans les guillemets")

    def test_une_fourchette_reste_entiere_dans_chaque_langue(self) -> None:
        for langue, mot in (("fr", "à"), ("en", "to"), ("ar", "إلى"), ("es", "a"), ("pt", "a")):
            self._nulle_part(langue, r"\d (?:à|to|a|aos|إلى) \d", "une fourchette qui peut se couper en fin de ligne")
            self.assertRegex(textes_lus(langue)[f"{langue}/cours.html"], rf"\d\u00a0{mot}\u00a0\d")

    def test_les_mots_ecartes_ne_reviennent_pas(self) -> None:
        # Rewayah est une institution ; un adulte se dit « من الكبار » ; l'espagnol vouvoie ; le portugais est celui du Portugal.
        for langue, motif in (("ar", r"شركة أكاديمية|(?<![\u0600-\u06FF])(?:لل|ال)?بالغ(?:ين|ون)?(?![\u0600-\u06FF])"),
                              ("es", r"\b(?:tú|tu|tus|vosotros|vuestr[ao]s?)\b|\bElige un"), ("pt", r"\b(?:você|vocês|celular)\b"),
                              ("en", r"\benroll?(?:ment)?s?\b(?<=ll)|\bmemoriz|\bprogram\b|\be-?\u2060?mails?\b(?<=e-mail)")):
            self._nulle_part(langue, motif, "un mot ecarte")


    def test_une_version_ou_une_adresse_ne_s_affiche_pas_a_l_envers_en_arabe(self) -> None:
        # Sans ces deux signes, « 2026-12-v1 » se lit « v1-12-2026 » et « 71-75 » passe apres « Shelton Street ».
        trouves = 0
        for chemin, texte in textes_lus("ar").items():
            for m in re.finditer(r"\d{4}-\d{2}-v\d+|71[-–]75[ \u00a0]Shelton Street", texte):
                trouves += 1
                self.assertEqual(texte[m.start() - 1], "\u2066", f"{chemin} : {m[0]}")
        self.assertGreaterEqual(trouves, 7)

    def test_l_aide_dit_aux_parents_qu_une_photo_est_demandee_pourquoi_et_qui_la_voit(self) -> None:
        # Pilote, 25/12/2026. La regle est celle du serveur : exigee d'un enfant seulement (`placement.photo_enfant_obligatoire`), vue par
        # son enseignant, les eleves de sa classe, son foyer et la direction (`private.photo_visible_par`).
        dits = {"fr": ("Faut-il une photo de mon enfant ?", "reconnaît ainsi chaque élève", "votre foyer et la direction la voient", "Pour un adulte, elle est facultative."),
                "en": ("Do I need to send a photo of my child?", "recognise each student", "your household and the academy can see it", "For an adult, it is optional."),
                "ar": ("هل تُطلب صورة لطفلي؟", "يعرف المعلّم كل طالب", "وأسرتكم وإدارة الأكاديمية", "أمّا للكبار فهي اختيارية."),
                "es": ("¿Hace falta una foto de mi hijo?", "reconoce a cada alumno", "su familia y la dirección", "Para un adulto es opcional."),
                "pt": ("É precisa uma fotografia do meu filho?", "reconhece cada aluno", "pela sua família e pela direção", "Para um adulto, é facultativa.")}
        for langue, phrases in dits.items():
            texte = re.sub(r"[\s\u00a0]+", " ", textes_lus(langue)[f"{langue}/aide.html"].replace("\u2060", ""))
            for phrase in phrases:
                with self.subTest(langue=langue, phrase=phrase):
                    self.assertIn(phrase, texte)

    def test_donner_une_raison_reste_facultatif(self) -> None:
        # « Vous arretez quand vous voulez, sans raison » : la page qui explique comment arreter ne peut pas l'exiger.
        for langue, facultatif in (("fr", "si vous le souhaitez"), ("en", "if you wish"), ("ar", "إن شئتم"), ("es", "si lo desea"), ("pt", "se quiser")):
            self.assertIn(facultatif, textes_lus(langue)[f"{langue}/legal/annulation-remboursement.html"].replace("\u00a0", " "))

    def test_les_quatorze_jours_et_les_taxes_suivent_le_contrat_des_familles(self) -> None:
        """Contrat des familles, version 2026-12-24 : les 14 jours partent du premier paiement (article 7, et la decision des
        tarifs du 23/11/2026) ; aucune taxe n'est ajoutee aujourd'hui (article 5). Le site ne dit plus autre chose."""
        sans = {"fr": r"hors taxes|qui suivent le paiement|compter du paiement", "en": r"before tax|days of paying", "ar": r"غير شامل|من تاريخ الدفع",
                "es": r"impuestos no incluidos|siguientes al pago", "pt": r"sem impostos|seguintes ao pagamento"}
        avec = {"fr": ("votre premier paiement", "aucune taxe n’est ajoutée"), "en": ("your first payment", "No tax is currently added"),
                "ar": ("أول دفعة", "ولا تُضاف إليها أي ضريبة"), "es": ("su primer pago", "no se añade ningún impuesto"),
                "pt": ("primeiro pagamento", "não é acrescentado nenhum imposto")}
        for langue, motif in sans.items():
            self._nulle_part(langue, motif, "le contrat dit autre chose")
            for page in ("tarifs", "legal/conditions"):
                texte = textes_lus(langue)[f"{langue}/{page}.html"].replace("\u00a0", " ").replace("'", "’")
                for dite in avec[langue]:
                    self.assertIn(dite, texte, f"{langue}/{page}")


    def test_un_titre_de_page_tient_sur_la_ligne_d_un_telephone(self) -> None:
        """24/12/2026 : « Annulation et remboursement » sortait de l'ecran, coupe, comme le titre d'Accessibilite dans quatre langues."""
        vus = 0
        for pages in site_entier()[1].values():
            for chemin, page in pages.items():
                m = re.search(r'entete-page--sobre"><div class="entete-page__texte([^"]*)" data-lignes><h1>(.*?)</h1>', page)
                if m:
                    vus += 1
                    largeur = B.largeur_du_titre(html.unescape(re.sub(r"<[^>]+>", "", m[2])))
                    self.assertLessEqual(largeur, 10.3 if "tres-long" in m[1] else B.TITRE_LARGEUR_MAX, f"{chemin} : {m[2]}")
        self.assertGreaterEqual(vus, 24)   # quatre langues en lettres latines, six pages sans image

    def test_la_seance_annulee_suit_l_article_10_du_contrat(self) -> None:
        """Contrat des familles, article 10, et page Annulation de l'application (#1108) : la séance annulée est reportée ; passé le délai
        de rétractation, elle n'est pas remboursée ; si la famille arrête d'elle-même avant la nouvelle date, ni l'un ni l'autre."""
        dits = {"fr": ("passé le délai de rétractation, elle n’est pas remboursée", "ni reportée ni remboursée"),
                "en": ("once the cancellation period is over, it is not refunded", "neither moved nor refunded"),
                "ar": ("ولا يُردّ ثمنها بعد انقضاء مهلة العدول", "فلا تُنقل الحصة ولا يُردّ ثمنها"),
                "es": ("pasado el plazo de desistimiento, no se reembolsa", "ni se aplaza ni se reembolsa"),
                "pt": ("passado o prazo de livre resolução, não é reembolsada", "não é remarcada nem reembolsada")}
        for langue, faits in dits.items():
            texte = textes_lus(langue)[f"{langue}/legal/annulation-remboursement.html"].replace("\u00a0", " ").replace("'", "’")
            for fait in faits:
                self.assertIn(fait, texte, langue)

    def test_le_site_ne_promet_pas_un_son_que_l_application_n_a_pas(self) -> None:
        """Pilote, 24/12/2026 : aucune lecture enregistrée n'existe dans l'application. L'élève rattrape avec la Bibliothèque."""
        for langue, motif in (("fr", r"(?:lecture|récitation)s? enregistrée"), ("en", r"recorded (?:reading|recitation)"),
                              ("ar", r"(?:التلاوة|القراءة|تلاوة|قراءة) (?:ال)?مسجّلة"), ("es", r"(?:recitación|lectura) grabada"),
                              ("pt", r"(?:recitação|leitura) gravada")):
            self._nulle_part(langue, motif, "l'application n'a aucun son")


class LogoDroiteAGauche(unittest.TestCase):
    """Le logo des pages arabes reprend les traces officiels mot pour mot : seuls deux groupes sont deplaces."""

    def test_traces_identiques(self) -> None:
        import re
        assets = Path(__file__).resolve().parents[1] / "assets"
        for nom in ("logo-horizontal", "logo-horizontal-ink", "logo-horizontal-white"):
            officiel = re.findall(r"<path\b[^>]*/>", (assets / f"{nom}.svg").read_text(encoding="utf-8"))
            rtl = re.findall(r"<path\b[^>]*/>", (assets / f"{nom}-rtl.svg").read_text(encoding="utf-8"))
            self.assertEqual(sorted(officiel), sorted(rtl))
            self.assertEqual(len(officiel), 34)


def test_lien_francais_du_selecteur_garde_son_adresse():
    """Directeur, 22/11/2026 : depuis la page arabe, « Français » ramenait a la page arabe."""
    import langues as L
    h = ('<a class="langue__lien" href="/fr/tarifs" hreflang="fr" lang="fr">Français</a>'
         '<a href="/fr/" hreflang="fr" lang="fr">Français</a><a href="/fr/tarifs">Tarifs</a>')
    for langue in ("ar", "en", "es", "pt"):
        o = L.localiser(h, langue, "/fr/tarifs", "https://exemple.org", ["fr"])
        assert 'href="/fr/tarifs" hreflang="fr"' in o
        assert 'href="/fr/" hreflang="fr"' in o
        assert f'<a href="/{langue}/tarifs">' in o
