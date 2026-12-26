"""Output-level checks for real public-site release risks."""

from __future__ import annotations

import html.parser
import importlib.util
import json
import re
import shutil
import unittest
from datetime import date
from pathlib import Path
import os as _os

import balises

_os.environ.setdefault("RA_LANGUES", "fr")   # ces tests portent sur le site francais ; tests/test_langues.py construit les autres langues


SITE = Path(__file__).resolve().parents[1]
BUILDER = SITE / "build_site.py"
CONTENT = SITE / "content" / "pages.json"
OUTPUT = SITE / "tests" / ".qa-build"
SPEC = importlib.util.spec_from_file_location("rewayah_site_builder", BUILDER)
assert SPEC and SPEC.loader
BUILDER_MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(BUILDER_MODULE)
PUBLIC_EMAILS = {
    "contact@rewayahacademy.com",
    "support@rewayahacademy.com",
    "recrutement@rewayahacademy.com",
    "invoices@rewayahacademy.com",
}


class PageParser(html.parser.HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.headings: list[str] = []
        self.current_heading: list[str] | None = None
        self.links: list[str] = []
        self.text: list[str] = []
        self.canonicals: list[str] = []
        self.robots: list[str] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        values = dict(attrs)
        if tag == "h1":
            self.current_heading = []
        elif tag == "a" and values.get("href"):
            self.links.append(values["href"] or "")
        elif tag == "link" and values.get("rel") == "canonical":
            self.canonicals.append(values.get("href") or "")
        elif tag == "meta" and values.get("name") == "robots":
            self.robots.append(values.get("content") or "")

    def handle_endtag(self, tag: str) -> None:
        if tag == "h1" and self.current_heading is not None:
            self.headings.append("".join(self.current_heading).strip())
            self.current_heading = None

    def handle_data(self, data: str) -> None:
        self.text.append(data)
        if self.current_heading is not None:
            self.current_heading.append(data)


class GeneratedSiteQA(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.output = OUTPUT
        BUILDER_MODULE.build(cls.output, "https://rewayah-academy.vercel.app", False)
        cls.data = json.loads(CONTENT.read_text(encoding="utf-8"))
        cls.pages = cls.data["pages"]

    def page_file(self, route: str) -> Path:
        return self.output / "fr" / ("index.html" if route == "/fr/" else route[4:] + ".html")

    def parsed_pages(self) -> dict[str, PageParser]:
        parsed = {}
        for route in self.pages:
            self.assertTrue(self.page_file(route).is_file(), route)
            parser = PageParser()
            parser.feed(self.page_file(route).read_text(encoding="utf-8"))
            parsed[route] = parser
        return parsed

    def test_every_emitted_page_has_one_matching_h1_and_self_canonical(self) -> None:
        origin = "https://rewayah-academy.vercel.app"
        for route, parser in self.parsed_pages().items():
            with self.subTest(route=route):
                # Les titres portent des espaces insecables apres les petits mots, et « faut-il » ne se coupe pas (U+2060) ; le texte reste le meme.
                self.assertEqual([h.replace("\u00a0", " ").replace("\u2060", "") for h in parser.headings], [self.pages[route]["h1"]])
                self.assertEqual(parser.canonicals, [origin + route])

    def test_rendered_internal_links_resolve_to_emitted_pages_or_app_entry(self) -> None:
        pages = self.parsed_pages()
        # La verification des documents est une page autonome, hors de l'index : absente de pages.json, mais bien ecrite.
        self.assertTrue((self.output / "fr" / "verifier.html").is_file())
        for source, parser in pages.items():
            for href in parser.links:
                if href == "/fr/verifier.html":
                    continue
                if href.startswith("/fr/"):
                    self.assertIn(href.split("#", 1)[0], pages, f"{source} -> {href}")
                elif href.startswith("/"):
                    self.assertEqual(href.split("#", 1)[0], "/connexion", f"{source} -> {href}")

    def test_preview_cannot_be_indexed_or_publish_unapproved_contact_data(self) -> None:
        html_files = list(self.output.rglob("*.html"))
        # La feuille de la page, ecrite dans sa tete (feuille.py), nomme des liens sans en porter : elle n'est pas du contenu.
        rendered = "\n".join(balises.sans(path.read_text(encoding="utf-8"), "style") for path in html_files)
        self.assertTrue(html_files)
        for parser in self.parsed_pages().values():
            self.assertEqual(parser.robots, ["noindex,nofollow"])
        self.assertNotIn("https://rewayah-academy.vercel.app/", (self.output / "sitemap.xml").read_text())
        # Anti-spam : aucune adresse ni mailto lisible par un robot ; les quatre alias restent dans la page, en morceaux.
        self.assertEqual(set(re.findall(r"[\w.+-]+@[\w.-]+\.[A-Za-z]{2,}", rendered)), set())
        self.assertNotIn("mailto:", rendered)
        for adresse in PUBLIC_EMAILS:
            local, domaine = adresse.split("@")
            self.assertIn(f'data-u="{local}" data-d="{domaine}"', rendered)
            self.assertIn(f'{local}<span class="arobase"></span>', rendered)
        # Une adresse trop longue pour un telephone se coupe apres son arobase, et garde le point qui la suit.
        self.assertEqual(rendered.count('class="arobase"'), rendered.count('class="adresse"'))
        self.assertIsNone(re.search(r'class="arobase"></span>[^<]*(?:</bdi>)?</span>[.,;:]', rendered))
        self.assertNotIn("\u2014", " ".join(parser_text for parser in self.parsed_pages().values() for parser_text in parser.text))
        for marker in ("sb_secret_", "service_role", "SUPABASE_SERVICE_ROLE_KEY", "VERCEL_TOKEN"):
            self.assertNotIn(marker, rendered)

    def test_titles_never_hold_an_unbreakable_chunk_wider_than_a_small_phone(self) -> None:
        # Les espaces insécables des titres ne forment jamais un bloc de plus de 18 signes (320 px à 32 px).
        for route, parser in self.parsed_pages().items():
            for titre in parser.headings:
                for bloc in titre.split(" "):
                    with self.subTest(route=route, bloc=bloc):
                        self.assertLessEqual(len(bloc), 18)

    def test_only_approved_public_assets_are_copied(self) -> None:
        copied = {path.name for path in (self.output / "fr" / "assets").iterdir() if path.is_file()}
        # Les images approuvees sont celles du manifeste (content/images.json) : les photos des fondateurs et les captures de
        # l'application, a chaque largeur exportee ; leurs cadres sont produits dans la page et n'ont aucun fichier.
        images = json.loads((SITE / "content" / "images.json").read_text(encoding="utf-8"))
        scenes = {fichier for ident in images["images"] for fichier in BUILDER_MODULE.fichiers_photo(images, ident)
                  if "portrait-" in ident}
        scenes |= {fichier for nom in images["captures"] for langue in ("fr", "ar", "en")
                   for fichier in BUILDER_MODULE.fichiers_capture(images, nom, langue)}
        self.assertEqual(
            copied,
            {
                "site.css",
                "site.js",
                "motion.js",
                "lecteur-qr.js",
                "avis.js",
                "avis-plus.js",
                "symbole.svg",
                "symbole-white.svg",
                "symbole-contour.svg",
                "logo-horizontal.svg",
                "logo-horizontal-white.svg",
                "logo-horizontal-ink.svg",
                "logo-vertical.svg",
                "ornement-contour.svg",
                "ornement-contour-white.svg",
                # Refonte du 03/11/2026 : le symbole en contour (filigrane du pied de page, copie du fichier officiel) et la
                # carte du monde en points (generee par carte_monde.py, donnees Natural Earth du domaine public).
                "symbole-contour-white.svg",
                "carte-monde-points.svg",
                "dm-sans-latin-ext.woff2",
                "dm-sans-latin.woff2",
                "plus-jakarta-sans-latin-ext.woff2",
                "plus-jakarta-sans-latin.woff2",
                "dm-sans-OFL.txt",
                "plus-jakarta-sans-OFL.txt",
                "reem-kufi-OFL.txt",
                # Citations arabes des articles (directeur, 03/11/2026) : les polices du Complexe du Roi Fahd, copiees telles
                # quelles depuis assets/fonts du depot, avec leur licence.
                *BUILDER_MODULE.POLICES_CITATIONS,
                # COURRIELS-1 : logo et ornement des e-mails (PNG, les messageries ne rendent pas le SVG).
                "courriel-logo-violet.png",
                "courriel-logo-violet-ar.png",
                "courriel-ornement-violet.png",
                # PROSPECTION-IMAGE (27/11/2026) : l'image des lettres aux organisations, une par langue.
                "courriel-prospection-fr.png",
                "courriel-prospection-en.png",
                "courriel-prospection-ar.png",
                # La meme, sans personnage dessine (directeur, 24/12/2026 ; image_lettre.py). Les trois d'avant restent servies : des
                # lettres deja recues les affichent.
                "courriel-organisations-fr.png",
                "courriel-organisations-en.png",
                "courriel-organisations-ar.png",
                # Apercu de partage et icone d'ecran d'accueil (directeur, 06/11) : une carte de marque 1200 x 630 en JPEG par
                # langue (partage.py) ; copie de web/icons/Icon-192.png (fichier deja produit, jamais rasterise par un agent).
                # partage.jpg : la carte d'avant le 23/12, gardee pour les liens deja envoyes et pour pouvoir y revenir.
                "partage-fr.jpg", "partage-ar.jpg", "partage-en.jpg", "partage-es.jpg", "partage-pt.jpg",
                "partage.jpg",
                "apple-touch-icon.png",
                # Selecteur de langue (SITE-LANGUES) : le nom « العربية » seul, une police de 3 Ko reduite a ses 7 lettres.
                "noto-sans-arabic-langue.woff2",
                # Pages arabes : la police du texte (37 Ko), annoncee et chargee seulement par une page arabe.
                "noto-sans-arabic-site.woff2",
                "noto-sans-arabic-OFL.txt",
                # Logo des pages de droite a gauche : traces officiels deplaces (logo_rtl.py), jamais redessines.
                "logo-horizontal-rtl.svg",
                "logo-horizontal-ink-rtl.svg",
                "logo-horizontal-white-rtl.svg",
                # Les ecrans animes (directeur, 24/12/2026) : leurs regles sont dans tests/test_films.py.
                *(f.name for f in (SITE / "assets").glob("film-*")),
            } | scenes,
        )
        self.assertFalse((self.output / "fr" / "assets" / "prototype.html").exists())

    def test_logo_files_are_the_official_ones(self) -> None:
        officiels = SITE.parent / "assets" / "brand" / "logo"
        for copie, source in (
            ("symbole.svg", "violet/symbole-plein.svg"),
            ("symbole-white.svg", "blanc/symbole-plein.svg"),
            ("logo-horizontal.svg", "violet/logo-horizontal.svg"),
            ("logo-horizontal-white.svg", "blanc/logo-horizontal.svg"),
            ("logo-horizontal-ink.svg", "encre/logo-horizontal.svg"),
            ("ornement-contour.svg", "violet/ornement-contour.svg"),
            ("ornement-contour-white.svg", "blanc/ornement-contour.svg"),
            ("symbole-contour-white.svg", "blanc/symbole-contour.svg"),
        ):
            with self.subTest(copie=copie):
                self.assertEqual((SITE / "assets" / copie).read_bytes(), (officiels / source).read_bytes())

    def test_approved_brand_placement_and_public_history(self) -> None:
        home = self.page_file("/fr/").read_text(encoding="utf-8")
        # En-tete web : logo horizontal (violet sur clair, blanc sur sombre), symbole seul sur telephone
        # (assets/brand/logo/README.md, M-25). Pied de page sombre : logo horizontal blanc.
        self.assertIn('site-header__brand" href="/fr/"', home)
        direction = json.loads((SITE / "content" / "direction.json").read_text(encoding="utf-8"))
        ambiance = direction.get("ambiance", "clair")
        jour = ambiance == "violet" and direction.get("teinte", "violet") == "jour"
        self.assertIn(f'<html lang="fr" data-ambiance="{ambiance}"{" data-teinte=" + chr(34) + "jour" + chr(34) if jour else ""}>', home)
        entete = home.split('<header', 1)[1].split('</header>', 1)[0]
        pied = home.split('<footer class="site-footer"', 1)[1].split('</footer>', 1)[0]
        if jour:
            # Teinte jour (directeur, 04/11/2026) : la page est toujours claire, donc le logo violet officiel partout,
            # en-tete, symbole du telephone et pied de page (lavande) ; jamais le fichier blanc.
            self.assertIn('src="/fr/assets/logo-horizontal.svg"', entete)
            self.assertIn('srcset="/fr/assets/symbole.svg"', entete)
            # Pied de page (directeur, 06/11) : le logo en couleur sombre (variante encre), comme le texte du pied.
            self.assertIn('src="/fr/assets/logo-horizontal-ink.svg"', pied)
            self.assertNotIn("-white.svg", entete + pied.split('class="site-footer__inner"', 1)[1])
            self.assertIn('<meta name="color-scheme" content="light">', home)
        elif ambiance == "violet":
            # Sur le violet, le logo de l'en-tete est toujours le fichier blanc officiel (M-25).
            self.assertIn('src="/fr/assets/logo-horizontal-white.svg"', entete)
            self.assertIn('srcset="/fr/assets/symbole-white.svg"', entete)
            self.assertNotIn('logo-horizontal.svg"', entete)
        else:
            self.assertIn('src="/fr/assets/logo-horizontal.svg"', home)
            self.assertIn('srcset="/fr/assets/logo-horizontal-white.svg"', home)
            self.assertIn('srcset="/fr/assets/symbole.svg"', home)
        if not jour:
            # Pied de page sombre : logo horizontal blanc.
            self.assertIn('src="/fr/assets/logo-horizontal-white.svg"', pied)
        # Le nom de l'academie est dit dans le premier ecran (sur telephone, l'en-tete ne montre que le symbole) : dans la
        # phrase sous le titre ; la date et les fondateurs sont dits plus bas, dans la bande « Vous savez à qui vous confiez votre enfant ».
        intro = re.search(r'<p class="hero-intro">(.*?)</p>', home.split('class="porte"', 1)[1], re.S).group(1)
        self.assertIn("Rewayah Academy", intro.replace("\u00a0", " "))
        self.assertIn("Fondée le 1er mai 2024 par trois spécialistes", re.sub(r"<[^>]+>", "", home).replace("\u00a0", " "))
        self.assertNotIn('4 août 2025', "\n".join(path.read_text(encoding="utf-8") for path in self.output.rglob("*.html")))

    def test_every_illustration_is_described_and_declared_once(self) -> None:
        # Decision du directeur du 22/10/2026 (registre de marque, M-30) : pas de legende sous chaque image ; une seule mention,
        # dans les mentions legales ; chaque image garde un texte alternatif qui la decrit. Depuis le 24/12/2026 (M-37), le site
        # n'a plus d'illustration : la mention ne dit plus qu'il y en a.
        images = json.loads((SITE / "content" / "images.json").read_text(encoding="utf-8"))
        for route in self.pages:
            source = self.page_file(route).read_text(encoding="utf-8")
            with self.subTest(route=route):
                for figure in re.findall(r'<figure class="scene[^"]*"[^>]*>.*?</figure>', source, re.S):
                    # Un dessin se decrit sur son trace, une photo ou une capture par son texte de remplacement.
                    self.assertRegex(figure, r'(?:<svg role="img" aria-label|alt)="[^"]{15,}"')
                    for alt in re.findall(r'<img [^>]*alt="([^"]*)"', figure):
                        self.assertGreaterEqual(len(alt), 20)
                self.assertNotIn(">Illustration<", source)
        mentions = self.page_file("/fr/legal/mentions").read_text(encoding="utf-8").replace("\u00a0", " ")
        self.assertIn("Les photos de ce site sont celles des fondateurs de l’académie.", mentions)
        self.assertIn("Les écrans de l’application sont de vraies captures", mentions)
        self.assertNotIn("illustrations", mentions)
        # Les captures de l'application sont vraies, leurs donnees ne le sont pas : la page qui les montre le dit.
        for route in ("/fr/", "/fr/cours", "/fr/familles", "/fr/comment-ca-marche"):
            page = self.page_file(route).read_text(encoding="utf-8").replace("\u00a0", " ")
            self.assertRegex(page, r"L[’']application, avec des données de démonstration", route)
        for ident, image in images["images"].items():
            self.assertGreaterEqual(len(image["alt"]), 20, ident)

    def test_portraits_are_named_photos_never_captioned_illustration(self) -> None:
        # Une vraie photo (le directeur) n'est pas une illustration : ni « Illustration » ni texte alternatif vide.
        images = json.loads((SITE / "content" / "images.json").read_text(encoding="utf-8"))
        # Accueil : le visage du directeur. Academie : son mot, puis les deux autres fondateurs, chacun avec son portrait.
        for route, nombre in (("/fr/", 3), ("/fr/academie", 3)):
            source = self.page_file(route).read_text(encoding="utf-8")
            portraits = re.findall(r'<figure class="portrait[^"]*">.*?</figure>', source, re.S)
            with self.subTest(route=route):
                self.assertEqual(len(portraits), nombre)
                for figure in portraits:
                    self.assertNotIn("Illustration", figure)
                    ident = re.search(r'src="/fr/assets/scene-([a-z-]+)-\d+\.webp\?v=\w+"', figure).group(1)
                    self.assertIn("legende", images["images"][ident]["photo"])
                    self.assertIn(f'alt="{images["images"][ident]["alt"]}"', figure)
        # Chaque profil de fondateur porte le portrait de la personne qu'il nomme.
        academie = self.page_file("/fr/academie").read_text(encoding="utf-8")
        profils = re.findall(r'<li class="profil">.*?</li>\s*(?=<li class="profil">|</ul></section>)', academie, re.S)
        self.assertEqual(len(profils), 2)
        for profil in profils:
            nom = re.sub(r"<[^>]+>", "", re.search(r"<h3>(.*?)</h3>", profil).group(1)).replace("\u00a0", " ")
            with self.subTest(nom=nom):
                self.assertIn(f'alt="{nom}', profil)

    def test_director_message_and_founders_render_in_french_only(self) -> None:
        academie = self.page_file("/fr/academie").read_text(encoding="utf-8")
        sections = {s["id"]: s for s in self.pages["/fr/academie"]["sections"]}
        fondateurs = academie.split('id="fondateurs"', 1)[1].split("</section>", 1)[0]
        noms = [re.sub(r"<[^>]+>", "", h).replace("\u00a0", " ") for h in re.findall(r"<h3>(.*?)</h3>", fondateurs)]
        # Le directeur est presente par son mot (photo, signature et parcours) ; les deux autres fondateurs ont leur profil.
        directeur = sections["mot"]["signature"]["nom"]
        self.assertEqual(noms, [p["nom"] for p in sections["fondateurs"]["profils"] if p["nom"] != directeur])
        mot = academie.split('id="mot"', 1)[1].split("</section>", 1)[0].replace("\u00a0", " ")
        for ligne in next(p for p in sections["fondateurs"]["profils"] if p["nom"] == directeur)["parcours"]:
            self.assertIn(ligne.replace("\u00a0", " "), mot)
        self.assertIn('<blockquote class="mot__citation">', academie)
        # L'accueil reprend une phrase du mot, signee ; le build refuse un extrait qui n'en vient pas.
        accueil = self.page_file("/fr/").read_text(encoding="utf-8").replace(" ", " ")
        self.assertIn(sections["mot"]["extrait"].replace(" ", " "), accueil)
        # L'arabe attend le site en arabe (registre M-29) : sur les pages francaises, seules les lettres des arches de Cours
        # (et le nom arabe de l'academie dans les donnees structurees, M-27, qui ne s'affiche pas). Les textes
        # alternatifs comptent : un lecteur d'ecran les lit. Toutes les plages de l'arabe, formes de presentation comprises.
        # Exception datee (directeur, 03/11/2026 : \u00AB la on a besoin de l'arabe, donc il le faut \u00BB) : dans un article, le
        # texte original d'un verset ou d'un hadith cite, dans son bloc (lang="ar"), et nulle part ailleurs.
        arabe = re.compile(r"[\u0600-\u06FF\u0750-\u077F\u0870-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]")
        bloc_citation = r'<figure class="citation-arabe citation-arabe--(?:coran|hadith|texte)"><blockquote lang="ar" dir="rtl">.*?</blockquote>'
        for route in self.pages:
            source = re.sub(r'<span class="parcours__arabe"[^>]*>(?:<span[^>]*>[^<]*</span>|[^<])*</span>', "",
                            balises.sans(self.page_file(route).read_text(encoding="utf-8"), "script", type="application/ld+json"))
            if route.startswith("/fr/articles/"):
                source = re.sub(bloc_citation, "", source, flags=re.S)
            # Exception datee (directeur, 16/11/2026) : un avis n'est jamais retouche ; une formule arabe qu'il cite est
            # posee dans sa langue (<bdi lang="ar" dir="rtl">, bloc_avis.esc_avis), dans une carte d'avis et nulle part ailleurs.
            source = re.sub(r'<article class="avis-carte">.*?</article>',
                            lambda m: re.sub(r'<bdi lang="ar" dir="rtl">[^<]*</bdi>', "", m.group(0)), source, flags=re.S)
            with self.subTest(route=route):
                self.assertIsNone(arabe.search(source))

    def test_a_citation_needs_its_portrait_and_a_true_excerpt(self) -> None:
        mot = dict(next(s for s in self.pages["/fr/academie"]["sections"] if s.get("citation")))
        images = json.loads((SITE / "content" / "images.json").read_text(encoding="utf-8"))
        with self.assertRaisesRegex(ValueError, "portrait"):
            BUILDER_MODULE.section_mot(mot, 1, images, None)
        mot["extrait"] = "Une phrase que le directeur n'a pas dite."
        with self.assertRaisesRegex(ValueError, "extrait"):
            BUILDER_MODULE.section_mot(mot, 1, images, "portrait-directeur")

    def test_page_endings_name_their_link_by_what_they_show(self) -> None:
        # L'accueil et les pages principales se referment sur un titre qui est le lien : le texte visible est le titre,
        # et le libelle de l'action suit pour les lecteurs d'ecran quand il en differe. Les fins en bandeau centre
        # (fin.forme) portent un bouton.
        direction = json.loads((SITE / "content" / "direction.json").read_text(encoding="utf-8"))["pages"]
        accueil = {s["id"]: s for s in self.pages["/fr/"]["sections"]}["footer"]
        fins = {"/fr/": {"titre": accueil["paragraphs"][0], "label": self.pages["/fr/"]["cta"]["label"], "forme": "centre"}}
        fins.update({route: reglage["fin"] for route, reglage in direction.items() if (reglage.get("fin") or {}).get("seuil")})
        self.assertGreaterEqual(len(fins), 6)
        for route, fin in fins.items():
            source = self.page_file(route).read_text(encoding="utf-8")
            with self.subTest(route=route):
                if fin.get("forme") in ("centre", "prix", "image", "note"):
                    # Bandeau centre, fin sur les prix, sur une image ou sur une note : le titre, sa phrase, puis un bouton
                    # qui porte le libelle de l'action.
                    fin_page = re.split(rf'class="appel [^"]*appel--{fin["forme"]}[^"]*"', source, maxsplit=1)[1].split("</section>", 1)[0]
                    titre = re.search(r'<h2 id="appel-titre" class="appel__titre"[^>]*>(.*?)</h2>', fin_page, re.S).group(1)
                    self.assertEqual(re.sub(r"<[^>]+>", "", titre).replace("\u00a0", " ").replace("\u2060", "").strip(), fin["titre"])
                    self.assertIn(f'href="{fin.get("href", self.pages[route]["cta"]["href"])}"', fin_page)
                    self.assertIn(fin.get("label", self.pages[route]["cta"]["label"]), fin_page.replace("&#x27;", "'"))
                    continue
                titre = re.search(r'<h2 id="appel-titre" class="appel__titre"[^>]*><a class="appel__titre-lien" '
                                  r'href="([^"]+)">(.*?)</a></h2>', source, re.S)
                self.assertIsNotNone(titre)
                self.assertEqual(titre.group(1), fin.get("href", self.pages[route]["cta"]["href"]))
                visible = re.sub(r'<span class="sr-only">.*?</span>', "", titre.group(2))
                self.assertEqual(re.sub(r"<[^>]+>", "", visible).replace("\u00a0", " ").replace("\u2060", "").strip(), fin["titre"])
                label = fin.get("label", self.pages[route]["cta"]["label"])
                if label.rstrip(".").casefold() != fin["titre"].rstrip(".").casefold():
                    self.assertIn(f'<span class="sr-only"> ({label})</span>', titre.group(2))

    def test_font_names_are_written_once_in_the_stylesheet(self) -> None:
        # Changer une police du site, c'est changer une ligne : hors des @font-face, la feuille ne nomme jamais une
        # police, elle lit --police-titre, --police-corps ou --police-arabe-ornement (:root).
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        sans_faces = re.sub(r"@font-face\s*\{[^}]*\}", "", css)
        declarations = re.findall(r"font-family:\s*([^;}]+)", sans_faces)
        self.assertTrue(declarations)
        for valeur in declarations:
            with self.subTest(valeur=valeur):
                self.assertRegex(valeur.strip(), r"^(var\(--police-[a-z-]+\)|inherit)$")
        racine = re.search(r":root\s*\{(.*?)\n\}", css, re.S).group(1)
        for nom in ("--police-titre", "--police-corps", "--police-arabe-ornement"):
            self.assertIn(nom + ":", racine)

    def test_teinte_jour_n_emploie_que_les_couleurs_de_l_application(self) -> None:
        # Teinte jour (directeur, 04/11/2026) : seules les couleurs passent au mode clair de l'app, et toutes viennent de
        # lib/core/theme/app_palette.dart (M-16) ; aucune grande surface violette (le violet plein reste aux boutons).
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        bloc = css.split("/* === Teinte « jour »", 1)[1]
        palette = (SITE.parent / "lib" / "core" / "theme" / "app_palette.dart").read_text(encoding="utf-8").upper()
        couleurs = {c.upper() for c in re.findall(r"#[0-9A-Fa-f]{6}\b", bloc)}
        self.assertTrue(couleurs)
        for couleur in couleurs:
            with self.subTest(couleur=couleur):
                self.assertIn(f"0XFF{couleur[1:]}", palette)
        for r, g, b in re.findall(r"rgb\((\d+) (\d+) (\d+)", bloc):
            with self.subTest(rgb=(r, g, b)):
                self.assertIn(f"0XFF{int(r):02X}{int(g):02X}{int(b):02X}", palette)
        # Le violet plein n'est jamais le fond d'une bande, d'une carte ou d'une marche : seulement d'un bouton, ou d'un
        # filigrane presque transparent (arche du fond, carte et symbole du pied, moins de 20 % d'opacite), ou une barre de
        # mesure de 16 px (Cours, la duree prevue des bases, 23/12/2026) : un trait qui dit une valeur, pas une surface ; ou la
        # pointe du fil, un point de 8 px (au telephone, elle n'est plus dans le dessin du fil, 24/12/2026).
        for selecteurs, corps in re.findall(r"([^{}]+)\{([^{}]*background: #8652E6[^{}]*)\}", bloc):
            selecteur = selecteurs.strip().split("\n")[-1]
            opacite = re.search(r"opacity: ([.\d]+)", corps)
            with self.subTest(selecteur=selecteur):
                if opacite:
                    self.assertLess(float(opacite.group(1)), .2)
                else:
                    self.assertRegex(selecteur, r"(cta|inscription|appel__bouton|duree__barre span|fil__pointe)")
        self.assertIn(':root[data-teinte="jour"] {\n  color-scheme: light;', bloc)

    def test_apercu_de_partage_est_une_carte_de_marque_lue_par_les_messageries(self) -> None:
        for langue in ("fr", "ar", "en", "es", "pt"):
            with self.subTest(langue=langue):
                carte = SITE / "assets" / f"partage-{langue}.jpg"
                octets = carte.read_bytes()
                self.assertEqual(octets[:3], b"\xff\xd8\xff")  # JPEG ; tout se lit dans l'en-tete, sans bibliotheque d'images
                i, commentaire = 2, b""
                while octets[i + 1] not in (0xC0, 0xC1, 0xC2):
                    longueur = int.from_bytes(octets[i + 2:i + 4], "big")
                    if octets[i + 1] == 0xFE:
                        commentaire = octets[i + 4:i + 2 + longueur]
                    i += 2 + longueur
                hauteur, largeur = int.from_bytes(octets[i + 5:i + 7], "big"), int.from_bytes(octets[i + 7:i + 9], "big")
                self.assertEqual((largeur, hauteur), (1200, 630))
                self.assertLess(carte.stat().st_size, 300 * 1024)  # WhatsApp refuse au-dela
                # L'image dit le titre de l'accueil : s'il change, refaire les images (python3 site-public/partage.py).
                self.assertEqual(commentaire.decode("utf-8"), BUILDER_MODULE.partage_mod.titre(langue))
        # Sous le titre, la vraie salle de classe de l'application, et rien d'autre (cadres.relire).
        for langue in ("fr", "ar", "en", "es", "pt"):
            cadre = BUILDER_MODULE.partage_mod.cadre(langue)
            self.assertEqual(BUILDER_MODULE.cadres_mod.relire(cadre), [])
            self.assertEqual([c["nom"] for c in cadre.captures], ["salle"])
        self.assertEqual((SITE / "assets" / "apple-touch-icon.png").read_bytes(), (SITE.parent / "web" / "icons" / "Icon-192.png").read_bytes())
        for route in ("/fr/", "/fr/tarifs", "/fr/articles/apprendre-le-coran-a-son-enfant"):
            html = (self.output / "fr" / ("index.html" if route == "/fr/" else route[4:] + ".html")).read_text(encoding="utf-8")
            for balise in ('property="og:image" content="https://rewayah-academy.vercel.app/fr/assets/partage-fr.jpg"', 'property="og:image:width" content="1200"',
                           'property="og:image:height" content="630"', 'property="og:image:type" content="image/jpeg"', 'name="twitter:card" content="summary_large_image"',
                           'name="twitter:image" content="https://rewayah-academy.vercel.app/fr/assets/partage-fr.jpg"', 'name="twitter:title"',
                           'rel="apple-touch-icon" href="/fr/assets/apple-touch-icon.png"'):
                self.assertIn(balise, html, route)

    def test_typographie_finale_dans_le_texte_visible_seulement(self) -> None:
        # Derniere passe (05/11/2026) : espace insecable avant : ; ? ! » et apres «, dans le texte visible seulement.
        f = BUILDER_MODULE.typographie_finale
        self.assertEqual(f("<p>Le mot « Lis » : la suite ?</p>"), "<p>Le mot « Lis » : la suite ?</p>")
        self.assertEqual(f('<a title="a : b" href="/x?y=1">c</a>'), '<a title="a : b" href="/x?y=1">c</a>')
        self.assertEqual(f('<script>var a = b ? c : d;</script>'), '<script>var a = b ? c : d;</script>')
        self.assertEqual(f('<div lang="ar" dir="rtl"><p>نص : نص</p></div><p>a :</p>'), '<div lang="ar" dir="rtl"><p>نص : نص</p></div><p>a :</p>')
        # Dans le site construit, plus aucune espace ordinaire avant les deux-points d'un paragraphe.
        accueil = (self.output / "fr" / "index.html").read_text(encoding="utf-8")
        self.assertNotRegex(balises.texte(accueil, "\n"), r"\S [:;?!»]")

    def test_chemin_de_lumiere_reserve_au_script_et_immobile_en_mouvement_reduit(self) -> None:
        # Le chemin de lumiere (directeur, 04/11/2026) : fond continu, fil, lumiere de sa pointe, arches. Sans script, la page
        # d'avant, telle quelle ; en mouvement reduit, un etat fixe ; le texte courant ne s'attenue jamais.
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        bloc = css.split("/* === Le chemin de lumiere", 1)[1].split("/* === Choix de la langue", 1)[0]
        self.assertIn(".voyage, .chemin-fil { display: none; }", bloc)
        for selecteurs, corps in re.findall(r"([^{}]+)\{([^{}]*)\}", bloc.split("*/", 1)[1]):
            selecteur = selecteurs.strip().split("\n")[-1].strip()
            if selecteur.startswith("@") or "voyage-actif" in selecteur:
                continue
            with self.subTest(selecteur=selecteur):
                # Hors de .voyage-actif : seulement la teinte de chaque section (une variable), le dessin des calques que seul
                # le script cree, et leur masquage.
                self.assertTrue("--teinte-voyage" in corps or re.search(r"\.(voyage__|chemin-fil__|panneau__lueur)", selecteur)
                                or corps.strip() in ("display: none;", "display: none !important;"), corps)
        motion = (SITE / "styles" / "motion.js").read_text(encoding="utf-8")
        self.assertIn("if (racine.getAttribute('data-teinte') !== 'jour' || !contenu) return;", motion)
        reduit = motion.split("if (reduit.matches) {\n      if (v.l !== v.longueur) {", 1)[1].split("return;", 1)[0]
        for etat in ("strokeDashoffset = '0'", "setAttribute('r', '0')", "--eclat-fil', '0'", "'--courbe', '0px'", "removeProperty('--eclat')"):
            self.assertIn(etat, reduit)
        # Ce qui s'attenue : les titres de section seulement ; les illustrations restent entieres (SITE-CORRECTIFS 5, 22/11/2026).
        self.assertIn("contenu.querySelectorAll('h2').forEach", motion)
        self.assertIn("if (el.tagName.toLowerCase() !== 'h2' && el.textContent.trim()) return;", motion)
        # « Mais lisible » (directeur, 04/11/2026) : un titre loin de la lumiere garde un contraste de 7 pour 1 et les quatre
        # cinquiemes de son encre ; a 3 pour 1 il semblait desactive (directeur, 23/12/2026).
        self.assertIn("var seuil = 7;", motion)
        self.assertIn("plancher = 0.8;", motion)

    def test_les_grandes_lignes_arabes_sont_en_naskh_et_l_espace_entre_les_mots_se_voit(self) -> None:
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        titres = re.search(r"@font-face \{ font-family: 'Titres arabes';[^}]*\}", css).group(0)
        self.assertIn("UthmanTahaNaskh-Regular.otf", titres)   # le fichier du Complexe du Roi Fahd, tel quel
        self.assertIn("--police-titre-arabe: 'Titres arabes'", css)
        self.assertNotIn("Reem Kufi Titres", css)              # la koufi reste aux arches de Cours (M-31)
        # Elle arrive en dernier : Noto, un peu plus petite, tient sa place, et la page ne saute pas d'une ligne (25/12/2026).
        attente = re.search(r"@font-face \{ font-family: 'Titres arabes en attendant';[^}]*\}", css).group(0)
        self.assertIn("noto-sans-arabic-site.woff2", attente)
        self.assertIn("size-adjust: 95%", attente)
        self.assertIn("--police-titre-arabe: 'Titres arabes', 'Titres arabes en attendant'", css)
        corps = css.split("\nbody {", 1)[1].split("}", 1)[0]
        self.assertIn("word-spacing: .07em;", corps)
        self.assertIn('html[lang="ar"] body { line-height: 1.85; word-spacing: 0; }', css)

    def test_bundle_gate_covers_every_local_font_requested_by_css(self) -> None:
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        fonts = set(re.findall(r"\.\./assets/([A-Za-z0-9.-]+\.(?:woff2|ttf|otf))", css))
        workflow = (SITE.parent / ".github" / "workflows" / "flutter-deploy.yml").read_text(encoding="utf-8")
        # Les polices des citations arabes (03/11/2026) ne servent que les articles ; leur presence dans la sortie est
        # verifiee par tests/test_articles.py (octet pour octet). Leur ajout a la garde du workflow (zone du pilote) est
        # demande dans docs/current/SITE-REFONTE-2026-11-03.md ; d'ici la, elles ne sont pas dans la liste du workflow.
        citations = {nom for nom in BUILDER_MODULE.POLICES_CITATIONS if not nom.endswith(".txt")}
        # Le nom « العربية » du selecteur de langue (SITE-LANGUES, 06/11/2026) : une police de 3 Ko, comme les polices des citations, hors de
        # la liste du workflow (zone du pilote, demande ecrite dans docs/current/SITE-LANGUES-2026-11-05.md) ; le test d'assets la verifie.
        citations = citations | {"noto-sans-arabic-langue.woff2", "noto-sans-arabic-site.woff2"}
        self.assertEqual(fonts & citations, citations)
        self.assertEqual(len(fonts - citations), 4)
        for font in fonts - citations:
            self.assertIn(f"fr/assets/{font}", workflow)

    def test_vercel_rewrites_cover_emitted_routes_and_leave_unknown_fr_to_404(self) -> None:
        config = json.loads((self.output / "vercel.json").read_text(encoding="utf-8"))
        rewrites = config["rewrites"]
        by_source = {rule["source"]: rule["destination"] for rule in rewrites}
        for route in self.pages:
            source = route.rstrip("/") or "/"
            destination = by_source[source].lstrip("/")
            self.assertTrue((self.output / destination).is_file(), f"{source} -> {destination}")
        self.assertIn("(?!fr", rewrites[-1]["source"])
        self.assertTrue((self.output / "404.html").is_file())

    def test_unknown_public_paths_get_a_non_indexable_404_artifact(self) -> None:
        not_found = self.output / "404.html"
        self.assertTrue(not_found.is_file())
        source = not_found.read_text(encoding="utf-8")
        parser = PageParser()
        parser.feed(source)
        self.assertEqual(parser.headings, ["Cette page est introuvable."])
        self.assertEqual(parser.robots, ["noindex,nofollow"])
        self.assertIn("/fr/", parser.links)
        self.assertIn("/fr/aide", parser.links)

    def test_404_la_porte_du_logo_sans_dessin_ni_capture(self) -> None:
        source = (self.output / "404.html").read_text(encoding="utf-8")
        self.assertEqual(re.findall(r'<img [^>]*src="([^"]+)"', source), ["/fr/assets/logo-horizontal.svg", "/fr/assets/ornement-contour.svg"])
        self.assertNotIn("<figure", source)
        self.assertNotIn("<svg", source)
        # Rien ne bouge en mouvement reduit (la regle generale de la feuille).
        css = (SITE / "styles" / "site.css").read_text(encoding="utf-8")
        self.assertRegex(css, r"@media \(prefers-reduced-motion: reduce\) \{\s*html \{ scroll-behavior: auto; \}\s*\*, \*::before, \*::after \{ animation: none !important")

    def test_desinscription_hors_index_hors_plan_et_sans_action_au_simple_get(self) -> None:
        fichier = self.output / "fr" / "courriels" / "desinscription.html"
        source = fichier.read_text(encoding="utf-8")
        parser = PageParser()
        parser.feed(source)
        self.assertEqual(parser.robots, ["noindex,nofollow"])
        self.assertEqual(parser.canonicals, [])
        self.assertNotIn("/fr/courriels/desinscription", self.pages)
        plan = (self.output / "sitemap.xml").read_text(encoding="utf-8")
        self.assertNotIn("desinscription", plan)
        for route in self.pages:
            self.assertNotIn("/fr/courriels/desinscription", self.page_file(route).read_text(encoding="utf-8"))
        self.assertIn('method="post" action="' + BUILDER_MODULE.FONCTION_DESINSCRIPTION + '"', source)
        self.assertIn('name="jeton"', source)
        for etat in ("confirmer", "ok", "invalide", "neutre"):
            self.assertIn(f'data-etat="{etat}"', source)
        self.assertIn("/fr/contact", parser.links)
        self.assertIn("textContent", source)
        self.assertIn("Les messages liés à votre compte, vos classes et vos factures continuent d’arriver.", source)
        config = json.loads((self.output / "vercel.json").read_text(encoding="utf-8"))
        regles = {r["source"]: r["destination"] for r in config["rewrites"]}
        self.assertEqual(regles["/fr/courriels/desinscription"], "/fr/courriels/desinscription.html")

    def test_preview_robots_txt_closes_everything(self) -> None:
        self.assertEqual((self.output / "robots.txt").read_text(encoding="utf-8"), "User-agent: *\nDisallow: /\n")


class ProductionSiteQA(unittest.TestCase):
    """La construction de `main` (directeur, 23/10/2026) : indexee sur rewayahacademy.com."""

    @classmethod
    def setUpClass(cls) -> None:
        cls.output = SITE / "tests" / ".qa-build-production"
        cls.origine = BUILDER_MODULE.ORIGINE_SITE
        # Comme en CI : flutter build web a deja copie la configuration de web/ dans la sortie.
        shutil.rmtree(cls.output, ignore_errors=True)
        cls.output.mkdir(parents=True)
        shutil.copy(SITE.parent / "web" / "vercel.json", cls.output / "vercel.json")
        cls.pages = json.loads(CONTENT.read_text(encoding="utf-8"))["pages"]
        # Apres la derniere parution programmee : tous les articles sont parus (la parution a sa date : test_articles.py).
        parution = max(date.fromisoformat(p["date"]) for r, p in cls.pages.items() if r.startswith("/fr/articles/"))
        BUILDER_MODULE.build(cls.output, cls.origine, True, env={}, parution=parution)
        cls.config = json.loads((cls.output / "vercel.json").read_text(encoding="utf-8"))

    @classmethod
    def tearDownClass(cls) -> None:
        shutil.rmtree(cls.output, ignore_errors=True)

    def lire(self, route: str) -> str:
        return (self.output / "fr" / ("index.html" if route == "/fr/" else route[4:] + ".html")).read_text(encoding="utf-8")

    def test_le_domaine_est_rewayahacademy_com(self) -> None:
        self.assertEqual(self.origine, "https://rewayahacademy.com")

    def test_pages_pretes_indexees_pages_vides_non(self) -> None:
        attendues = {r for r, p in self.pages.items() if p["status"] == "ready" and p.get("indexable", True)} - {"/fr/avis"}
        self.assertIn("/fr/tarifs", attendues)
        # /fr/articles etait hors de l'index tant qu'il annoncait « Aucun article » ; il y entre avec ses deux premiers articles.
        self.assertIn("/fr/articles", attendues)
        for article in ("apprendre-le-coran-a-son-enfant", "enfant-fatigue-assiduite", "apprendre-le-coran-seul-sans-enseignant",
                        "apprendre-le-coran-en-groupe"):
            self.assertIn(f"/fr/articles/{article}", attendues)
        for route in self.pages:
            with self.subTest(route=route):
                parser = PageParser()
                parser.feed(self.lire(route))
                self.assertEqual(parser.robots, ["index,follow,max-image-preview:large" if route in attendues else "noindex,follow"])
                self.assertEqual(parser.canonicals, [self.origine + route])
        plan = (self.output / "sitemap.xml").read_text(encoding="utf-8")
        self.assertEqual(set(re.findall(r"<loc>([^<]+)</loc>", plan)), {self.origine + r for r in attendues})

    def test_robots_txt_ouvre_et_donne_le_plan(self) -> None:
        self.assertEqual((self.output / "robots.txt").read_text(encoding="utf-8"),
                         "User-agent: *\nAllow: /\nSitemap: https://rewayahacademy.com/sitemap.xml\n")

    def test_donnees_structurees_sans_adresse_e_mail(self) -> None:
        brut = balises.contenus(self.lire("/fr/"), "script", type="application/ld+json")[0]
        donnees = json.loads(brut)
        self.assertEqual({n["@type"] for n in donnees["@graph"]}, {"EducationalOrganization", "WebSite"})
        self.assertNotIn("email", brut)
        self.assertNotIn("@rewayahacademy", brut)

    def test_aiguillage_ne_joue_que_sur_les_trois_noms_du_domaine(self) -> None:
        # Un apercu et l'alias vercel.app servent tout comme avant : le workflow y controle racine, SPA et wasm.
        noms = {"rewayahacademy.com", "app.rewayahacademy.com", "www.rewayahacademy.com"}
        for regle in self.config["redirects"]:
            self.assertEqual(len(regle["has"]), 1, regle)
            self.assertIn(regle["has"][0]["value"], noms, regle)
        par_source = {(r["has"][0]["value"], r["source"]): r for r in self.config["redirects"]}
        self.assertEqual(par_source[("rewayahacademy.com", "/")]["destination"], "/fr/")
        self.assertTrue(par_source[("www.rewayahacademy.com", "/:path(.*)")]["permanent"])
        # Vercel compile en mode strict : `:path*` ne prendrait pas « / » ni « /fr/ » (revue du 23/10).
        self.assertFalse([r["source"] for r in self.config["redirects"] if ":path*" in r["source"]])
        self.assertIn(r"\.well-known/", self.config["rewrites"][-1]["source"])
        vers_app = next(r for r in self.config["redirects"]
                        if r["has"][0]["value"] == "rewayahacademy.com" and r["destination"].startswith("https://app."))
        motif = re.fullmatch(r"/:path\((.*)\)", vers_app["source"]).group(1)
        for chemin in ("connexion", "tuteur/accueil", "main.dart.js", "francais"):
            self.assertRegex(chemin, rf"^(?:{motif})$")
        for chemin in ("fr", "fr/", "fr/tarifs", "fr/assets/site.css", "robots.txt", "sitemap.xml", ".well-known/x"):
            self.assertNotRegex(chemin, rf"^(?:{motif})$")
        self.assertIn("(?!fr", self.config["rewrites"][-1]["source"])

    def test_application_et_ancien_alias_jamais_indexes(self) -> None:
        noindex = {r["has"][0]["value"] for r in self.config["headers"]
                   if r.get("has") and {"key": "X-Robots-Tag", "value": "noindex"} in r["headers"]}
        self.assertEqual(noindex, {"app.rewayahacademy.com", "rewayah-academy.vercel.app"})
        # Les en-tetes de web/vercel.json (cache de index.html, du service worker) restent.
        self.assertTrue(any(r["source"] == "/index.html" for r in self.config["headers"]))

    def test_polices_et_images_gardees_un_jour_feuilles_et_scripts_toujours_verifies(self) -> None:
        regles = [r for r in self.config["headers"] if r["source"].startswith("/fr/assets/") and any(h["key"] == "Cache-Control" for h in r["headers"])]
        self.assertEqual(len(regles), 1)
        self.assertEqual(regles[0]["headers"][0]["value"], "public, max-age=86400, stale-while-revalidate=604800")
        for nom in ("dm-sans-latin.woff2", "UthmanTahaNaskh-Regular.otf", "partage-ar.jpg", "app-accueil-fr-720.webp", "logo-horizontal.svg"):
            self.assertRegex("/fr/assets/" + nom, rf"^{regles[0]['source']}$")
        for chemin in ("/fr/assets/site.css", "/fr/assets/motion.js", "/fr/assets/site.js", "/fr/tarifs", "/fr/"):
            self.assertNotRegex(chemin, rf"^{regles[0]['source']}$")

    def test_production_reconnue_comme_dans_le_workflow(self) -> None:
        prod = BUILDER_MODULE.production_github
        self.assertTrue(prod({"GITHUB_EVENT_NAME": "push", "GITHUB_REF": "refs/heads/main"}))
        self.assertTrue(prod({"GITHUB_EVENT_NAME": "workflow_dispatch", "GITHUB_REF": "refs/heads/main"}))
        self.assertFalse(prod({"GITHUB_EVENT_NAME": "pull_request", "GITHUB_REF": "refs/heads/main"}))
        self.assertFalse(prod({"GITHUB_EVENT_NAME": "push", "GITHUB_REF": "refs/heads/claude/x"}))
        self.assertFalse(prod({}))


if __name__ == "__main__":
    unittest.main()
