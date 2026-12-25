"""La page publique « Verifier un document » : une page legere par langue, un seul cadre pour les six reponses du serveur et les
quatre empechements, chacun avec sa phrase et quoi faire ; rien de personnel ne passe par du HTML, aucune image ne quitte
l'appareil ; le lien est au pied de page du site."""
import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest
import unittest.mock
import zlib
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
            for cle, valeur in modele["scan"].items():
                if isinstance(valeur, list):
                    self.assertEqual(len(t["scan"][cle]), len(valeur), f"{langue} {cle}")
            # Les memes faits dans chaque langue : qui, quand, jusqu'a quand.
            for etat, (_, phrase) in modele["etats"].items():
                self.assertEqual(re.findall(r"\[[^\[\]]*\{(\w+)\}[^\[\]]*\]", t["etats"][etat][1]), re.findall(r"\{(\w+)\}", phrase), f"{langue} {etat}")
            self.assertLessEqual(set(modele["roles"]), set(t["roles"]), langue)

    def test_les_six_reponses_et_les_quatre_empechements_disent_quoi_faire(self):
        for langue, t in verifier.TEXTES.items():
            self.assertEqual(set(t["etats"]), ETATS_SERVEUR | {"trop", "panne", "hors", "ailleurs"}, langue)
            self.assertEqual(set(verifier.TONS), set(t["etats"]))
            titres = [titre for titre, _ in t["etats"].values()]
            self.assertEqual(len(set(titres)), len(titres), f"{langue} : deux reponses ont le meme titre")
            for etat, (titre, phrase) in t["etats"].items():
                self.assertGreater(len(phrase), 40, f"{langue} {etat}")
                self.assertNotIn("\u2014", titre + phrase)
        # Une panne ne met jamais le document en cause.
        self.assertIn("ne dit rien du document", verifier.TEXTES["fr"]["etats"]["panne"][1])
        for empechement in ("panne", "hors", "trop"):
            self.assertNotEqual(verifier.TONS[empechement], "non")
        self.assertIn("ne dit rien du papier", verifier.TEXTES["fr"]["etats"]["hors"][1])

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
            # Le lecteur de code carre (40 Ko) n'arrive qu'a l'appui sur « Scanner ». Ce qui voyage, c'est la page compressee : elle tient
            # dans le premier envoi du serveur (14 Ko), donc un seul aller-retour. Le premier affichage n'a pas bouge le 24/12/2026
            # quand elle est passee de 8,7 a 13 Ko (256 ms, telephone quatre fois plus lent, reseau lent).
            self.assertLess(len(zlib.compress(page.encode(), 6)), 14_000, langue)
            # La police arabe entiere (37 Ko) ne se charge pas pour le seul mot « العربية » du pied de page.
            self.assertIn("footer a[lang=ar]:not([aria-current]){font-family:'RA Langue'", page)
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


class GesteTest(unittest.TestCase):
    """Un seul geste (directeur, 24/12/2026 : « tu ne revois pas tout comme une seule entite ») : un cadre, et tout s'y passe."""

    def setUp(self):
        self.pages = {l: verifier.page(l, list(verifier.TEXTES), None, "/fr/assets") for l in verifier.TEXTES}

    def _node(self, programme: str):
        try:
            return json.loads(subprocess.run(["node", "-e", programme], capture_output=True, text=True, timeout=30, check=True).stdout)
        except FileNotFoundError:
            self.skipTest("node absent")

    def test_un_seul_cadre_et_la_reponse_avant_le_reste(self):
        for langue, page in self.pages.items():
            self.assertEqual(page.count('class="cadre"'), 1, langue)
            cadre = page.split('<section class="cadre"', 1)[1].split("</section>", 1)[0]
            for panneau in ("arche invite", "arche visee", "arche attente", "arche message", "reponse"):
                self.assertEqual(cadre.count(f'class="{panneau}" hidden'), 1, f"{langue} {panneau}")
            # « Verifier un autre document » et le code tape viennent sous la reponse, jamais entre le titre et elle.
            ordre = [page.index(m) for m in ("<h1>", 'class="reponse"', 'class="autre"', "<form")]
            self.assertEqual(ordre, sorted(ordre), langue)

    def test_seul_le_code_lu_part_au_serveur(self):
        s = verifier.SCRIPT
        self.assertEqual(s.count("fetch("), 1)
        self.assertIn("body:JSON.stringify({p_code:c})", s)
        for porte in ("FormData", "toDataURL", "toBlob", "sendBeacon", "XMLHttpRequest", "MediaRecorder", "WebSocket", "localStorage"):
            self.assertNotIn(porte, s)
        self.assertIn("audio:false", s)
        for langue, page in self.pages.items():
            self.assertIn(f'<p class="discret" hidden>{verifier.html.escape(verifier.TEXTES[langue]["scan"]["discret"])}</p>', page)

    def test_la_camera_s_arrete_des_qu_elle_ne_sert_plus(self):
        s = verifier.SCRIPT
        self.assertIn("flux.getTracks().forEach(function(p){p.stop()});flux=null", re.search(r"function eteindre\(\)\{.*\}\n", s).group(0))
        self.assertIn("function trouve(x){eteindre();", s)                                          # la reponse arrive
        self.assertIn("addEventListener('visibilitychange',function(){if(d.hidden&&flux){eteindre();", s)   # la page n'est plus vue
        self.assertIn("if(d.hidden){eteindre();return}", s)                                         # ni si elle s'ouvre trop tard
        self.assertIn("F.onsubmit=function(e){e.preventDefault();eteindre();", s)
        self.assertIn("function fermer(){eteindre();", s)                                           # la croix, et Echap
        self.assertIn("$('.visee .fermer').onclick=fermer;", s)
        self.assertIn("d.addEventListener('keydown',function(e){if(e.key==='Escape'&&flux)fermer()});", s)

    def test_au_clavier_le_foyer_suit_ce_qui_se_passe(self):
        s = verifier.SCRIPT
        self.assertIn("montrer('visee');C.scrollIntoView({block:'nearest'});$('.visee .fermer').focus(", s)   # la camera ouverte : la croix
        self.assertIn("function fermer(){eteindre();accueil(1)}", s)                                # fermee : « Scanner »
        self.assertIn("Z.querySelector('h2').focus({preventScroll:true})", s)                       # la reponse : son titre
        self.assertIn('<h2 tabindex="-1">', self.pages["fr"])
        self.assertIn("then(function(l){if(!l.some(function(x){return x.kind==='videoinput'})){depart='sans';if(vue.classList.contains('invite'))avis('sans')}", s,
                      "a l'arrivee, rien ne prend le foyer")

    def test_la_lampe_et_la_croix(self):
        self.assertIn("L.hidden=!(piste.getCapabilities&&piste.getCapabilities().torch)", verifier.SCRIPT)
        cote = [int(x) for x in re.search(r"\.rond\{width:(\d+)px;height:(\d+)px", verifier.STYLE).groups()]
        self.assertGreaterEqual(min(cote), 48)
        for langue, page in self.pages.items():
            x = verifier.TEXTES[langue]["scan"]
            boutons = {a.get("id") or a["class"]: a for a, _ in balises.elements(page, "button") if "rond" in a.get("class", "")}
            self.assertEqual(boutons["lampe"]["aria-label"], x["lampe"], langue)
            self.assertIn("hidden", boutons["lampe"], "la lampe attend de savoir si l'appareil en a une")
            self.assertEqual(boutons["clair rond fermer"]["aria-label"], x["fermer"], langue)

    def test_jamais_plus_d_une_seconde_sans_signe(self):
        delais = [int(x) for x in re.search(r"minuteurs=\[([\d,]+)\]", verifier.SCRIPT).group(1).split(",")]
        self.assertEqual(delais[0], 0)
        self.assertLessEqual(delais[1], 1000)
        for langue, t in verifier.TEXTES.items():
            self.assertEqual(len(set(t["scan"]["attente"])), len(delais), langue)

    def test_sans_acces_a_la_camera_on_ne_propose_pas_de_scanner(self):
        # Le navigateur d'une messagerie, ouvert par le QR code du papier : « Scanner » y levait une erreur, sans message, et le bouton
        # tournait sans fin (relecture de #1122). La camera se cherche donc a chaque arrivee, meme avec un code, et un appel qui leve
        # tout de suite mene au meme message qu'un appel refuse.
        s = verifier.SCRIPT
        self.assertIn("if(q.length!==12)montrer('invite');\n", s)
        self.assertIn("\nvar m=navigator.mediaDevices;(m&&m.getUserMedia?m.enumerateDevices():Promise.resolve([]))", s)
        self.assertIn("Promise.resolve().then(function(){return navigator.mediaDevices.getUserMedia(", s)
        self.assertEqual(s.count("getUserMedia("), 1)
        # Vrai aussi pour un telephone qui a une camera, dans un navigateur qui ne l'ouvre pas.
        self.assertEqual(verifier.TEXTES["fr"]["scan"]["sans"][0], "La caméra n’est pas disponible ici")

    def test_ce_qui_manque_se_retente_seul(self):
        s = verifier.SCRIPT
        self.assertIn("addEventListener('online',function(){if(vue===Z&&/^(hors|panne)$/.test(H.dataset.etat)&&dernier)verifier(dernier)})", s)
        self.assertIn("Z.querySelector('.encore').hidden=!/^(hors|panne)$/.test(etat);", s)

    def test_comparer_avant_d_accepter(self):
        for langue, page in self.pages.items():
            x, reponse = verifier.TEXTES[langue]["scan"], page.split('<article class="reponse"', 1)[1].split("</article>", 1)[0]
            for cle in ("comparer", "difference", "initiale"):
                self.assertIn(verifier.html.escape(x[cle]), reponse, f"{langue} {cle}")
        # Du nom, la page ne lit que le prenom et l'initiale.
        self.assertEqual(sorted(set(re.findall(r"\br\.(\w*nom\w*|initiale)\b", verifier.SCRIPT))), ["initiale", "prenom"])

    def test_la_phrase_ne_dit_que_ce_que_le_serveur_donne(self):
        corps = re.search(r"modele=modele\.replace\(.*?\}\);", verifier.SCRIPT).group(0)
        etats = verifier.TEXTES["fr"]["etats"]
        def dire(etat, valeurs):
            return self._node("function f(modele,v){%sreturn modele}console.log(JSON.stringify(f(%s,%s)))" % (corps, json.dumps(etats[etat][1]), json.dumps(valeurs)))
        self.assertEqual(dire("authentique", {"nom": "A", "emis": "B"}), "Rewayah Academy a délivré ce document à {nom} le {emis}.")
        self.assertEqual(dire("authentique", {"nom": "", "emis": "B"}), "Rewayah Academy a délivré ce document le {emis}.")
        self.assertEqual(dire("expire", {"nom": "", "emis": None, "fin": None}), "Rewayah Academy a délivré ce document. Demandez à la personne son document à jour.")
        self.assertEqual(dire("annule", {}), "Rewayah Academy a annulé ce document. Ne l’acceptez pas.")

    def test_l_heure_s_ecrit_comme_dans_la_langue(self):
        corps = "".join(re.search(rf"function {nom}\(\w\)\{{.*?\n(?: .*\n)*", verifier.SCRIPT).group(0) for nom in ("date", "moment"))
        dits = self._node("var T,o={},M=%s;%sfor(var l in M){T=M[l];o[l]=[moment(new Date(2026,11,24,17,58)),moment(new Date(2027,0,1,8,5))]}console.log(JSON.stringify(o))" % (
            json.dumps({l: {"dates": t["dates"], "moment": t["moment"]} for l, t in verifier.TEXTES.items()}), corps))
        dits = {l: [x.replace("\u00a0", " ") for x in v] for l, v in dits.items()}
        self.assertEqual(dits["fr"], ["24 décembre 2026 à 17 h 58", "1er janvier 2027 à 8 h 05"])
        self.assertEqual(dits["en"], ["24 December 2026 at 17:58", "1 January 2027 at 08:05"])
        self.assertEqual(dits["es"], ["24 de diciembre de 2026 a las 17:58", "1 de enero de 2027 a las 8:05"])
        self.assertEqual(dits["pt"], ["24 de dezembro de 2026 às 17:58", "1 de janeiro de 2027 às 8:05"])
        self.assertEqual(dits["ar"], ["24 ديسمبر 2026، الساعة 17:58", "1 يناير 2027، الساعة 8:05"])

    def test_le_premier_du_mois(self):
        corps = re.search(r"function date\(s\)\{.*?\n.*?\n", verifier.SCRIPT).group(0)
        dits = self._node("var T={dates:'fr'};%svar a=[date('2026-12-01'),date('2026-12-11'),date('bientot')];T.dates='en-GB';a.push(date('2026-12-01'));console.log(JSON.stringify(a))" % corps)
        self.assertEqual(dits, ["1er\u00a0décembre\u00a02026", "11\u00a0décembre\u00a02026", None, "1\u00a0December\u00a02026"])

    def test_le_code_carre_montre_mene_a_cette_page(self):
        # Dessine en modules, puis lu par le lecteur meme de la page.
        lecteur = json.dumps(str(SITE / "styles" / "lecteur-qr.js"))
        lus = self._node("""var window=globalThis;(0,eval)(require('fs').readFileSync(%s,'utf8'));
          var traces=%s,dits={};for(var l in traces){var n=29,m=8,c=(n+8)*m,px=new Uint8ClampedArray(c*c*4).fill(255),x=0,y=0;
          traces[l].replace(/([Mmh])([-\\d. ]+)/g,function(_,o,v){v=v.trim().split(/\\s+/).map(Number);if(o==='M'){x=v[0];y=v[1]}else if(o==='m'){x+=v[0];y+=v[1]}
           else{for(var i=0;i<v[0]*m;i++)for(var j=0;j<m;j++){var k=((Math.floor(y)+4)*m+j)*c+(x+4)*m+i;px[k*4]=px[k*4+1]=px[k*4+2]=0}x+=v[0]}});
          dits[l]=window.lireQr({data:px,width:c,height:c})}console.log(JSON.stringify(dits))""" % (lecteur, json.dumps(verifier.CODES_CARRES)))
        self.assertEqual(lus, {l: f"https://rewayahacademy.com/{l}/verifier" for l in verifier.TEXTES})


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
