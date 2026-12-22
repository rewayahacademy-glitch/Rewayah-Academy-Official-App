"""REF-SUIVI (22/11/2026) : le script du site garde ?ref= et le porte sur les liens vers la connexion de l'application."""

from __future__ import annotations

import importlib.util
import json
import shutil
import subprocess
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path

SITE = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("rewayah_site_builder_ref", SITE / "build_site.py")
assert SPEC and SPEC.loader
MOD = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MOD)

HARNAIS = """
const script = process.argv[1], search = process.argv[2], stock = JSON.parse(process.argv[3]), casse = process.argv[4] === '1';
const liens = ['/connexion', '/connexion?mode=creer', 'https://app.rewayahacademy.com/x', '/fr/tarifs', 'https://example.org/'].map((h) => ({ h, getAttribute() { return this.h; }, set href(v) { this.h = v; } }));
const mem = Object.assign({}, stock);
global.window = { localStorage: casse ? { getItem() { throw new Error('x'); }, setItem() { throw new Error('x'); } } : { getItem: (k) => (k in mem ? mem[k] : null), setItem: (k, v) => { mem[k] = v; } } };
global.location = new URL('https://rewayahacademy.com/en/familles' + search);
global.document = { addEventListener(_, f) { f(); }, querySelectorAll() { return { forEach: (f) => liens.forEach(f) }; } };
eval(script);
console.log(JSON.stringify({ liens: liens.map((l) => l.h), mem }));
"""


def jouer(search: str, stock: dict | None = None, casse: bool = False) -> dict:
    sortie = subprocess.run(["node", "-e", HARNAIS, MOD.SCRIPT_REF, search, json.dumps(stock or {}), "1" if casse else "0"],
                            check=True, capture_output=True, text=True).stdout
    return json.loads(sortie)


@unittest.skipUnless(shutil.which("node"), "node absent")
class RefSuivi(unittest.TestCase):
    def test_ref_garde_et_porte(self) -> None:
        r = jouer("?ref=chingford-londres")
        self.assertTrue(r["mem"]["rw_ref"].startswith("chingford-londres|"))
        self.assertEqual(r["liens"][0], "https://rewayahacademy.com/connexion?ref=chingford-londres")
        self.assertIn("mode=creer", r["liens"][1])
        self.assertIn("ref=chingford-londres", r["liens"][1])
        self.assertEqual(r["liens"][2], "https://app.rewayahacademy.com/x?ref=chingford-londres")
        self.assertEqual(r["liens"][3], "/fr/tarifs")
        self.assertEqual(r["liens"][4], "https://example.org/")

    def test_ref_invalide_ignore(self) -> None:
        for mauvais in ("?ref=Chingford", "?ref=a_b", "?ref=" + "a" * 49, "?ref="):
            r = jouer(mauvais)
            self.assertEqual(r["mem"], {})
            self.assertEqual(r["liens"][0], "/connexion")

    def test_valeur_gardee_sur_une_autre_page_et_premiere_gagne(self) -> None:
        # Une date ecrite en dur finit par depasser les 30 jours du script, et le test tombe sans que rien ait change.
        hier = (datetime.now(timezone.utc) - timedelta(days=1)).strftime("%Y-%m-%dT%H:%M:%S.000Z")
        r = jouer("", {"rw_ref": f"mosquee-a|{hier}"})
        self.assertIn("ref=mosquee-a", r["liens"][0])
        r = jouer("?ref=mosquee-b", {"rw_ref": "mosquee-a|2999-01-01T00:00:00.000Z"})
        self.assertIn("ref=mosquee-a", r["liens"][0])

    def test_valeur_trop_vieille_remplacee(self) -> None:
        r = jouer("?ref=mosquee-b", {"rw_ref": "mosquee-a|2020-01-01T00:00:00.000Z"})
        self.assertIn("ref=mosquee-b", r["liens"][0])

    def test_stockage_refuse_ne_casse_rien(self) -> None:
        r = jouer("?ref=mosquee-b", casse=True)
        self.assertIn("ref=mosquee-b", r["liens"][0])

    def test_script_dans_chaque_page(self) -> None:
        self.assertIn("{SCRIPT_REF}", (SITE / "build_site.py").read_text(encoding="utf-8"))


HARNAIS_PASSAGE = """
const script = process.argv[1], etapes = JSON.parse(process.argv[2]);
const mem = {}, envois = [];
global.localStorage = { getItem: (k) => (k in mem ? mem[k] : null), setItem: (k, v) => { mem[k] = v; } };
global.fetch = (url, o) => { envois.push({ url, cle: o.headers.apikey, corps: JSON.parse(o.body) }); return Promise.resolve(); };
for (const e of etapes) {
  let clic = null;
  global.location = new URL('https://rewayahacademy.com/fr/' + e.search);
  global.document = { addEventListener(_, f) { clic = f; } };
  eval(script);
  for (const href of e.clics || []) clic({ target: { closest: () => ({ href }) } });
}
console.log(JSON.stringify(envois));
"""


@unittest.skipUnless(shutil.which("node"), "node absent")
class PassagePromotion(unittest.TestCase):
    """LIENS-PROMOTION : une visite et un clic par jour et par lien ; la fin du lien part seule."""

    def jouer(self, *etapes: dict) -> list[dict]:
        script = MOD.SCRIPT_PASSAGE % '{"url":"https://x.invalid/rpc/lien_promotion_passage","cle":"publique"}'
        sortie = subprocess.run(["node", "-e", HARNAIS_PASSAGE, script, json.dumps(etapes)],
                                check=True, capture_output=True, text=True).stdout
        return json.loads(sortie)

    def test_visite_puis_clic_une_fois_par_jour(self) -> None:
        inscription = "https://rewayahacademy.com/connexion?ref=facebook"
        envois = self.jouer({"search": "?ref=facebook", "clics": ["https://rewayahacademy.com/fr/tarifs", inscription, inscription]},
                            {"search": "?ref=facebook"}, {"search": ""})
        self.assertEqual([e["corps"] for e in envois], [{"p_ref": "facebook", "p_geste": "visite"},
                                                        {"p_ref": "facebook", "p_geste": "inscription"}])
        self.assertEqual({e["cle"] for e in envois}, {"publique"})

    def test_sans_lien_ou_lien_mal_forme_rien_ne_part(self) -> None:
        self.assertEqual(self.jouer({"search": ""}, {"search": "?ref=A_B"}, {"search": "?ref=" + "a" * 49}), [])

    def test_sans_adresse_publique_aucun_script(self) -> None:
        ancien = MOD._AVIS_SOURCE["v"]
        try:
            MOD._AVIS_SOURCE["v"] = None
            self.assertEqual(MOD.script_passage(), "")
            MOD._AVIS_SOURCE["v"] = {"url": "https://x.invalid/rest/v1/rpc/avis", "cle": "publique"}
            self.assertIn('"url":"https://x.invalid/rest/v1/rpc/lien_promotion_passage"', MOD.script_passage())
        finally:
            MOD._AVIS_SOURCE["v"] = ancien

    def test_adresse_courte_reste_sur_le_site_et_porte_sa_source(self) -> None:
        regles = {r["source"]: r["destination"] for r in MOD.aiguillage_domaine(("fr", "ar")) if r["source"].startswith("/l/")}
        self.assertEqual(regles["/l/:ref([a-z0-9-]+)"], "/fr/?ref=:ref")
        self.assertEqual(regles["/l/:ref([a-z0-9-]+)/ar"], "/ar/?ref=:ref")
        self.assertEqual(regles["/l/:ref([a-z0-9-]+)/ar/:page([a-z0-9-]+)"], "/ar/:page?ref=:ref")
        self.assertTrue(all(d.startswith("/") and not d.startswith("//") for d in regles.values()))
        sources = [r["source"] for r in MOD.aiguillage_domaine(("fr", "ar"))]
        vers_app = next(i for i, s in enumerate(sources) if s.startswith("/:path((?!"))
        self.assertLess(sources.index("/l/:ref([a-z0-9-]+)"), vers_app)


if __name__ == "__main__":
    unittest.main()
